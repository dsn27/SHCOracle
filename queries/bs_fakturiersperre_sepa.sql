-- Zweck   : Fakturiersperre für alle Kunden mit SEPA-Lastschrift setzen: Kundenstamm (T056AD.FAKTSP = 1) UND offene Aufträge
--           (T081AUK.KZPORTO / T082AULI.KZPORTO = 1). Vorlage und Wirkung: kbs_fakturiersperre_sepa.sql, NOTES.md „Fakturiersperre“.
-- Mandant : BS, Betrieb 30 (BSM) und 70 (MHC). Eigene Kunden je Betrieb -> immer MANR UND ADRN/KDNR.
-- Status  : Sperre gesetzt und bestätigt (commit) am 2026-12-31, Kontrolle in Ordnung. Offen: Aufheben (Termin offen).
-- Hinweis : Jede geänderte T056AD-Zeile wird für DATEV vorgemerkt. Bestehende Werte (FAKTSP <> 0) nicht überschreiben und sichern,
--           damit das spätere Aufheben sie nicht anfasst.

-- 1) Ist-Zustand (nur lesend): Woran erkennt man SEPA-Kunden, wie viele Kunden und offene Belege sind betroffen?
--    KZBK: 0 kein Bankeinzug, 1 Abbuchungsauftrag, 2 Einzugsermächtigung, 7 SEPA-Firmenlastschrift, 8 SEPA-Basislastschrift, 9 Sonder/Faktoring
with kd as (
  select a.manr, a.adrn, nvl(trim(a.kzbk), 'leer') kzbk, nvl(a.faktsp, 0) faktsp, nvl(a.fr3, 0) inaktiv
        ,case when exists (select 1 from t313kblz b
                            where b.betrieb = a.manr and b.konto = a.adrn and b.satzart = 'K'
                              and trim(b.mandat) is not null) then 1 else 0 end mandat
    from t056ad a
   where a.manr in (30, 70) and a.sart = 'K'
), offen as (
  select b.manr, b.kdnr, count(*) lieferungen
        ,sum(case when l.stat = '4' then 1 else 0 end) freigegeben
        ,sum(case when nvl(l.kzporto, 0) <> 0 then 1 else 0 end) schon_gesperrt
    from t081auk b
    join t082auli l on l.manr = b.manr and l.ainr = b.ainr
   where b.manr in (30, 70)
     and l.stat in ('1', '2', '3', '4')
     and l.renr <> 99999999
     and nvl(b.stat, ' ') <> '9'
   group by b.manr, b.kdnr
)
select k.manr betrieb, k.kzbk bankeinzug, k.mandat mandat_vorhanden
      ,count(*) kunden
      ,sum(case when k.inaktiv = 1 then 1 else 0 end) inaktiv
      ,sum(case when k.faktsp = 1 then 1 else 0 end) faktsp_1
      ,sum(case when k.faktsp not in (0, 1) then 1 else 0 end) faktsp_andere
      ,count(o.kdnr) kunden_mit_offenen
      ,nvl(sum(o.lieferungen), 0) offene_lieferungen
      ,nvl(sum(o.freigegeben), 0) davon_freigegeben
      ,nvl(sum(o.schon_gesperrt), 0) schon_gesperrt
  from kd k
  left join offen o on o.manr = k.manr and o.kdnr = k.adrn
 group by k.manr, k.kzbk, k.mandat
 order by k.manr, k.kzbk, k.mandat;

--    Ergebnis 2026-12-31: KZBK 7/8 = 56 Kunden: Betrieb 30: 53 (52 x 7, 1 x 8; 32 mit Mandat, 2 inaktiv), Betrieb 70: 3 (1 mit Mandat).
--    Niemand hat bisher eine Sperre. Offene Lieferungen: 30: 6 Kunden / 34, keine freigegeben; 70: keine.
--    Grenzfälle, nicht dabei: 30: 1 Kunde mit Mandat, aber KZBK 0 (2 offene Lieferungen); 4 x KZBK 2 ohne Mandat (1 inaktiv);
--    261 x KZBK 1 (Abbuchungsauftrag, altes Verfahren) ohne Mandat und ohne offene Lieferungen.

-- 2) Hilfstabelle mit den SEPA-Kunden (KZBK 7/8), ändert keine Echtdaten. Erwartet: 56 Zeilen
create table tmp_kd_faktsp_20261231 as
select a.manr, a.adrn
  from t056ad a
 where a.manr in (30, 70) and a.sart = 'K'
   and trim(a.kzbk) in ('7', '8');

--    Vorschau (optional, Benutzer 2026-12-31: Sperre sofort setzen): alle Kunden der Hilfstabelle plus die Grenzfälle (KZBK 2 oder Mandat ohne KZBK 7/8). Erwartet: 61 Zeilen
with kd as (
  select a.manr, a.adrn, a.name, trim(a.kzbk) kzbk, a.fr3
        ,case when exists (select 1 from tmp_kd_faktsp_20261231 t
                            where t.manr = a.manr and t.adrn = a.adrn) then 'ja' else 'nein' end sperren
        ,case when exists (select 1 from t313kblz b
                            where b.betrieb = a.manr and b.konto = a.adrn and b.satzart = 'K'
                              and trim(b.mandat) is not null) then 'ja' else 'nein' end mandat
    from t056ad a
   where a.manr in (30, 70) and a.sart = 'K'
), auswahl as (
  select k.* from kd k where k.sperren = 'ja' or k.kzbk = '2' or k.mandat = 'ja'
), lief as (
  select b.manr, b.kdnr, b.aart, count(*) n
    from t081auk b
    join t082auli l on l.manr = b.manr and l.ainr = b.ainr
    join auswahl k on k.manr = b.manr and k.adrn = b.kdnr
   where l.stat in ('1', '2', '3', '4') and l.renr <> 99999999 and nvl(b.stat, ' ') <> '9'
   group by b.manr, b.kdnr, b.aart
), lief_kd as (
  select f.manr, f.kdnr, sum(f.n) lieferungen, listagg(f.aart || ' ' || f.n, ', ') within group (order by f.aart) arten
    from lief f
   group by f.manr, f.kdnr
), rueck as (
  select b.manr, b.kdnr, count(distinct b.ainr) auftraege
    from t081auk b
    join t088rue r on r.manr = b.manr and r.ainr = b.ainr
    join auswahl k on k.manr = b.manr and k.adrn = b.kdnr
   where nvl(b.stat, ' ') <> '9'
     and not exists (select 1 from t082auli l
                      where l.manr = b.manr and l.ainr = b.ainr
                        and l.stat in ('1', '2', '3', '4') and l.renr <> 99999999)
   group by b.manr, b.kdnr
)
select k.sperren, k.manr betrieb, k.adrn kunde, k.name, k.kzbk bankeinzug, k.mandat
      ,case when k.fr3 = 1 then 'inaktiv' end inaktiv
      ,nvl(l.lieferungen, 0) offene_lieferungen, l.arten auftragsarten
      ,nvl(r.auftraege, 0) nur_rueckstand
  from auswahl k
  left join lief_kd l on l.manr = k.manr and l.kdnr = k.adrn
  left join rueck r on r.manr = k.manr and r.kdnr = k.adrn
 order by k.sperren, k.manr, offene_lieferungen desc, k.adrn;

-- 3) Sicherungen = gleichzeitig die Listen für das spätere Aufheben. Alle CREATE TABLE VOR den UPDATEs (DDL bestätigt implizit).
--    Erwartet: Stamm 56, Lieferungen 34 (Stand Schritt 1, neue Aufträge möglich), Aufträge = mit offener Lieferung oder Rückstand
create table t056ad_bak_20261231_fs as
select a.*
  from t056ad a
 where a.sart = 'K'
   and nvl(a.faktsp, 0) = 0
   and (a.manr, a.adrn) in (select t.manr, t.adrn from tmp_kd_faktsp_20261231 t);

create table t082auli_bak_20261231_fs as
select l.*
  from t082auli l
 where l.stat in ('1', '2', '3', '4')
   and l.renr <> 99999999
   and nvl(l.kzporto, 0) = 0
   and exists (select 1 from t081auk b
                 join tmp_kd_faktsp_20261231 t on t.manr = b.manr and t.adrn = b.kdnr
                where b.manr = l.manr and b.ainr = l.ainr and nvl(b.stat, ' ') <> '9');

create table t081auk_bak_20261231_fs as
select b.*
  from t081auk b
 where nvl(b.kzporto, 0) = 0
   and nvl(b.stat, ' ') <> '9'
   and (b.manr, b.kdnr) in (select t.manr, t.adrn from tmp_kd_faktsp_20261231 t)
   and (   exists (select 1 from t082auli l
                    where l.manr = b.manr and l.ainr = b.ainr
                      and l.stat in ('1', '2', '3', '4') and l.renr <> 99999999)
        or exists (select 1 from t088rue r where r.manr = b.manr and r.ainr = b.ainr));

-- 4) Sperre setzen (ohne AutoCommit, dieselbe Sitzung bis zum commit). Zeilen jeweils = Sicherung
update t056ad a
   set a.faktsp = 1
 where a.sart = 'K'
   and nvl(a.faktsp, 0) = 0
   and (a.manr, a.adrn) in (select s.manr, s.adrn from t056ad_bak_20261231_fs s);

update t082auli l
   set l.kzporto = 1
 where l.stat in ('1', '2', '3', '4')
   and nvl(l.kzporto, 0) = 0
   and (l.manr, l.ainr, l.lauf) in (select s.manr, s.ainr, s.lauf from t082auli_bak_20261231_fs s);

update t081auk b
   set b.kzporto = 1
 where nvl(b.kzporto, 0) = 0
   and (b.manr, b.ainr) in (select s.manr, s.ainr from t081auk_bak_20261231_fs s);

-- 5) Kontrolle. Erwartet: SICHERUNG = GESPERRT in allen drei Zeilen, NOCH_OFFEN = 0 -> commit; sonst rollback;
select '1 Kundenstamm' bereich
      ,(select count(*) from t056ad_bak_20261231_fs) sicherung
      ,(select count(*) from t056ad a
          join t056ad_bak_20261231_fs s on s.manr = a.manr and s.sart = a.sart and s.adrn = a.adrn
         where a.faktsp = 1) gesperrt
      ,(select count(*) from t056ad a
         where a.manr in (30, 70) and a.sart = 'K' and trim(a.kzbk) in ('7', '8') and nvl(a.faktsp, 0) = 0) noch_offen
  from dual
union all
select '2 Offene Lieferungen'
      ,(select count(*) from t082auli_bak_20261231_fs)
      ,(select count(*) from t082auli l
          join t082auli_bak_20261231_fs s on s.manr = l.manr and s.ainr = l.ainr and s.lauf = l.lauf
         where l.kzporto = 1)
      ,(select count(*) from t081auk b
          join t082auli l on l.manr = b.manr and l.ainr = b.ainr
          join tmp_kd_faktsp_20261231 t on t.manr = b.manr and t.adrn = b.kdnr
         where l.stat in ('1', '2', '3', '4') and l.renr <> 99999999
           and nvl(b.stat, ' ') <> '9' and nvl(l.kzporto, 0) = 0)
  from dual
union all
select '3 Auftragskoepfe'
      ,(select count(*) from t081auk_bak_20261231_fs)
      ,(select count(*) from t081auk b
          join t081auk_bak_20261231_fs s on s.manr = b.manr and s.ainr = b.ainr
         where b.kzporto = 1)
      ,(select count(*) from t081auk b
          join tmp_kd_faktsp_20261231 t on t.manr = b.manr and t.adrn = b.kdnr
         where nvl(b.stat, ' ') <> '9' and nvl(b.kzporto, 0) = 0
           and (   exists (select 1 from t082auli l
                            where l.manr = b.manr and l.ainr = b.ainr
                              and l.stat in ('1', '2', '3', '4') and l.renr <> 99999999)
                or exists (select 1 from t088rue r where r.manr = b.manr and r.ainr = b.ainr)))
  from dual
 order by 1;

--    Ergebnis 2026-12-31: laut Benutzer in Ordnung (SICHERUNG = GESPERRT, NOCH_OFFEN = 0), committet.

-- commit;
-- rollback;

-- Neue SEPA-Kunden bekommen die Sperre nicht automatisch. TMP_KD_FAKTSP_20261231 und die drei *_FS-Tabellen bis zum Aufheben behalten.
-- Aufheben (später): Kunden aus T056AD_BAK_20261231_FS, Belege aus T082AULI_BAK_/T081AUK_BAK_20261231_FS UND alle seither neu
-- angelegten Aufträge/Lieferungen dieser Kunden. Skript dafür folgt, wenn der Termin feststeht.

-- Grenzfall geklärt (Benutzer 2026-12-31): KZBK 0 = zahlt nicht per Lastschrift, auch wenn ein Mandat hinterlegt ist -> keine Sperre.

-- 6) Werden die alten Lastschriftverfahren (KZBK 1 Abbuchungsauftrag, 2 Einzugsermächtigung) noch verwendet? (nur lesend)
--    Vergleich mit KZBK 7/8: Rechnungen 2025/2026, Aufträge mit Kennzeichen Bankeinzug (BKEZ), Lastschriftläufe in SHCWare (T770ZAVW)
with kd as (
  select a.manr, a.adrn, trim(a.kzbk) kzbk, nvl(a.fr3, 0) inaktiv, a.angelegt
    from t056ad a
   where a.manr in (30, 70) and a.sart = 'K'
     and trim(a.kzbk) in ('1', '2', '7', '8')
), re as (
  select r.manr, r.kdnr, max(r.reda) letzte_rechnung
        ,sum(case when r.reda >= date '2025-01-01' and r.reda < date '2026-01-01' then 1 else 0 end) re_2025
        ,sum(case when r.reda >= date '2026-01-01' then 1 else 0 end) re_2026
        ,sum(case when r.reda >= date '2026-01-01' then r.rebe else 0 end) betrag_2026
    from t084resu r
   where r.manr in (30, 70)
   group by r.manr, r.kdnr
), au as (
  select b.manr, b.kdnr, count(*) auftraege_bankeinzug
    from t081auk b
   where b.manr in (30, 70) and b.bkez = 'J' and b.adat >= date '2026-01-01'
   group by b.manr, b.kdnr
)
select '1 Kunden' bereich, k.manr betrieb
      ,'Bankeinzug ' || k.kzbk || case k.kzbk when '1' then ' Abbuchungsauftrag (alt)' when '2' then ' Einzugsermaechtigung (alt)'
                                              when '7' then ' SEPA-Firma' else ' SEPA-Basis' end info
      ,count(*) kunden
      ,sum(case when k.inaktiv = 1 then 1 else 0 end) inaktiv
      ,sum(case when r.re_2025 > 0 then 1 else 0 end) kunden_mit_re_2025
      ,sum(case when r.re_2026 > 0 then 1 else 0 end) kunden_mit_re_2026
      ,nvl(sum(r.re_2026), 0) rechnungen_2026
      ,nvl(sum(r.betrag_2026), 0) betrag_2026
      ,max(r.letzte_rechnung) letzte_rechnung
      ,max(k.angelegt) letzter_kunde_angelegt
      ,nvl(sum(u.auftraege_bankeinzug), 0) auftraege_bkez_2026
  from kd k
  left join re r on r.manr = k.manr and r.kdnr = k.adrn
  left join au u on u.manr = k.manr and u.kdnr = k.adrn
 group by k.manr, k.kzbk
union all
select '2 Lastschriftlaeufe', z.betrieb
      ,case when z.sepakz = 1 then 'SEPA' else 'altes Verfahren' end
      ,count(*), null, null, null, null, null, max(z.datum), null, null
  from t770zavw z
 where z.betrieb in (30, 70) and z.zahlung = 0
 group by z.betrieb, case when z.sepakz = 1 then 'SEPA' else 'altes Verfahren' end
 order by 1, 2, 3;

--    Ergebnis 2026-12-31: alte Verfahren werden nicht mehr verwendet. KZBK 1: 261 Kunden, letzte Rechnung 12.04.2024, keine 2025/2026;
--    KZBK 2: 4 Kunden, letzte Rechnung 15.05.2013. SEPA aktiv: 30: 35 Kunden / 388 Rechnungen 2026, 70: 1 Kunde / 8 Rechnungen.
--    T770ZAVW ohne Lastschriftläufe, BKEZ = 'J' kommt 2026 nicht vor -> Lastschriften laufen offenbar außerhalb von SHCWare. Sperre bleibt bei KZBK 7/8.
