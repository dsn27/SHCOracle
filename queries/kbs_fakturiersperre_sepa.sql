-- Zweck   : Fakturiersperre (T056AD.FAKTSP = 1) für die SEPA-Kunden der KBS setzen und später wieder aufheben
--           (Kundenwunsch vom 30.12.2026: SEPA-Mandate werden in der eRechnung bis zum nächsten Update nicht sauber
--           verarbeitet). Muss vor Montag, 04.01.2027 im Kundenstamm stehen.
-- Mandant : KBS (Schema SHC, MANR = 46)
-- Status  : Kundenstamm (114 Kunden) und offene Aufträge (307 Lieferungen, 307 Köpfe) gesperrt, dazu 449 Köpfe von
--           Aufträgen nur mit Rückstand. Alles committet 2026-12-31. Offen: Aufheben nach dem SHC-Update.
-- Hinweis : FAKTSP wirkt nur auf NEUE Aufträge (Kopie nach T081AUK.KZPORTO / T082AULI.KZPORTO bei der Neuanlage).
--           Die Faktura prüft nur T082AULI.KZPORTO (Quelltext 2026-12-31, siehe NOTES.md), nicht FAKTSP.
--           Offene Aufträge/Lieferungen bleiben frei. Beim Aufheben genauso: Stamm UND inzwischen angelegte Aufträge.
--           Jede geänderte T056AD-Zeile wird für DATEV vorgemerkt.
--           Entscheidung 2026-12-31 (Benutzer): offene Aufträge sollen AUCH gesperrt werden (zuerst nur der Stamm) -> ab Schritt 5.
-- Offen   : - Wer hebt die Sperre nach dem Update auf?

-- 1) Stand 2026-12-31: 114 Kunden (Excel SEPA46.xlsx, Spalte B), alle vorhanden, alle FAKTSP = 0.
--    Offene Lieferungen (STAT 1-3, nicht storniert): 307, alle KZPORTO = 0; Status 4 (freigegeben) kommt nicht vor.
--    Status 3 (gedruckt): 128, davon RR 91, LE 24, LG 7, LT 2, LW 2, LK 1, LR 1.

-- 2) Hilfstabelle (Kundenliste aus der Excel, hier nicht abgelegt) und Sicherung. Ergebnis 2026-12-31: 114 / 114
-- create table tmp_kd_faktsp_20261231 as
-- select cast(column_value as varchar2(8)) as adrn from table(sys.odcivarchar2list( <114 Kundennummern> ));
create table t056ad_bak_20261231_fs as
select a.* from t056ad a
 where a.manr = 46 and a.sart = 'K'
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);

-- 3) Sperre setzen (ohne AutoCommit), erwartet: 114 Zeilen
update t056ad a
   set a.faktsp = 1
 where a.manr = 46 and a.sart = 'K'
   and nvl(a.faktsp, 0) = 0
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);

-- 4) Kontrolle, erwartet: 114 / 114 -> commit, sonst rollback. Ergebnis 2026-12-31: 114 / 114
--    Im ganzen Betrieb 125 Kunden mit FAKTSP = 1, also 11 außerhalb der Liste -> beim Aufheben nicht anfassen.
select count(*) as kunden, sum(case when a.faktsp = 1 then 1 else 0 end) as gesperrt
  from t056ad a
 where a.manr = 46 and a.sart = 'K'
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);

-- 5) Offene Lieferungen/Aufträge: Umfang je Auftragsart, heutige Sperren, Aufträge nur mit Rückstand, Code der betroffenen
--    Stellen (nur lesend). Danach folgen Sicherung und Änderung.
with offen as (
  select l.manr, l.ainr, l.lauf, l.stat, l.kzporto kz_lief, b.kzporto kz_kopf, b.aart, b.kdnr
    from t081auk b
    join t082auli l on l.manr = b.manr and l.ainr = b.ainr
   where b.manr = 46
     and b.kdnr in (select t.adrn from tmp_kd_faktsp_20261231 t)
     and l.stat in ('1', '2', '3', '4')
     and l.renr <> 99999999
     and nvl(b.stat, ' ') <> '9'
), nur_rueckstand as (
  select distinct b.ainr, b.kzporto kz_kopf
    from t081auk b
    join t088rue r on r.manr = b.manr and r.ainr = b.ainr
   where b.manr = 46
     and b.kdnr in (select t.adrn from tmp_kd_faktsp_20261231 t)
     and nvl(b.stat, ' ') <> '9'
     and not exists (select 1 from offen o where o.ainr = b.ainr)
)
select '1 Auftragsart ' || o.aart as bereich
      ,count(*) as anzahl
      ,max(a.text06) || ' / Auftraege ' || count(distinct o.ainr)
       || ' / gedruckt ' || sum(case when o.stat = '3' then 1 else 0 end)
       || ' / freigegeben ' || sum(case when o.stat = '4' then 1 else 0 end) as info
  from offen o
  left join t012aart a on a.manr = o.manr and a.aart06 = o.aart
 group by o.aart
union all
select '2 Sperre heute: Lieferung ' || nvl(to_char(o.kz_lief), 'leer') || ', Auftrag ' || nvl(to_char(o.kz_kopf), 'leer')
      ,count(*)
      ,'Auftraege ' || count(distinct o.ainr) || ' / Kunden ' || count(distinct o.kdnr)
  from offen o
 group by o.kz_lief, o.kz_kopf
union all
select '3 Nur Rueckstand, Sperre Auftrag ' || nvl(to_char(n.kz_kopf), 'leer')
      ,count(*)
      ,'Auftraege ohne offene Lieferung, aber mit Rueckstand'
  from nur_rueckstand n
 group by n.kz_kopf
union all
select '4 Code ' || s.name, s.line, rtrim(s.text, chr(10) || chr(13) || ' ')
  from user_source s
 where (s.name = 'T082AULI_TRG_AFTER_IUD' and s.type = 'TRIGGER')
    or (s.name = 'SHC_KIB_ABFRAGEN' and s.type = 'PACKAGE BODY' and s.line between 900 and 1035)
 order by 1, 2;

--    Ergebnis 2026-12-31: 307 Lieferungen = 307 Aufträge bei 54 Kunden, alle KZPORTO = 0, keine freigegeben:
--    AL Lieferangebot 78, GA Rücksendung 35, GD 1, LC 1, LD 3, LE 74, LG 9, LK 3, LR 3, LT 3, LW 2, RR Reparatur 95.
--    Nur Rückstand ohne offene Lieferung: 449 Aufträge ohne Sperre, 1 mit Sperre.
--    SHC_KIB_ABFRAGEN.doClearing setzt/löscht die Sperre im Standard selbst mit UPDATE T082AULI SET KZPORTO = 1/0 (Trigger laufen mit).

-- 6) Sicherung = gleichzeitig die Liste der gesperrten Belege (für das spätere Aufheben), alle Auftragsarten. Erwartet: 307 / 307 / 0
create table t082auli_bak_20261231_fs as
select l.*
  from t082auli l
 where l.manr = 46
   and l.stat in ('1', '2', '3', '4')
   and l.renr <> 99999999
   and nvl(l.kzporto, 0) = 0
   and exists (select 1 from t081auk b
                where b.manr = l.manr and b.ainr = l.ainr
                  and nvl(b.stat, ' ') <> '9'
                  and b.kdnr in (select t.adrn from tmp_kd_faktsp_20261231 t));

create table t081auk_bak_20261231_fs as
select b.*
  from t081auk b
 where b.manr = 46
   and b.ainr in (select s.ainr from t082auli_bak_20261231_fs s);

select (select count(*) from t082auli_bak_20261231_fs) as lieferungen
      ,(select count(*) from t081auk_bak_20261231_fs) as auftraege
      ,(select count(*) from t081auk_bak_20261231_fs s where nvl(s.kzporto, 0) <> 0) as auftrag_schon_gesperrt
  from dual;

-- 7) Sperre in Lieferung und Auftragskopf (ohne AutoCommit), erwartet: je 307 Zeilen
--    Ergebnis 2026-12-31: Kontrolle 307 / 307 / 0 (Lieferungen gesperrt / Köpfe gesperrt / Status geändert), committet.
update t082auli l
   set l.kzporto = 1
 where l.manr = 46
   and l.stat in ('1', '2', '3', '4')
   and nvl(l.kzporto, 0) = 0
   and (l.ainr, l.lauf) in (select s.ainr, s.lauf from t082auli_bak_20261231_fs s);

update t081auk b
   set b.kzporto = 1
 where b.manr = 46
   and nvl(b.kzporto, 0) = 0
   and b.ainr in (select s.ainr from t081auk_bak_20261231_fs s);

-- 8) Aufträge nur mit Rückstand (449): woher bekommt eine neue Teillieferung KZPORTO, aus Auftrag oder voriger Lieferung? (nur lesend)
with rueck as (
  select distinct b.manr, b.ainr, b.aart, b.kdnr, b.stat, b.kzporto
    from t081auk b
    join t088rue r on r.manr = b.manr and r.ainr = b.ainr
   where b.manr = 46
     and b.kdnr in (select t.adrn from tmp_kd_faktsp_20261231 t)
     and nvl(b.stat, ' ') <> '9'
     and not exists (select 1 from t082auli l
                      where l.manr = b.manr and l.ainr = b.ainr
                        and l.stat in ('1', '2', '3', '4') and l.renr <> 99999999)
), letzte as (
  select l.manr, l.ainr, max(l.lauf) as lauf
    from t082auli l
    join rueck r on r.manr = l.manr and r.ainr = l.ainr
   group by l.manr, l.ainr
), laeufe as (
  select l.manr, l.ainr, l.lauf, nvl(l.kzporto, 0) as kz
        ,lag(nvl(l.kzporto, 0)) over (partition by l.manr, l.ainr order by l.lauf) as kz_vorher
        ,nvl(b.kzporto, 0) as kz_kopf
    from t082auli l
    join t081auk b on b.manr = l.manr and b.ainr = l.ainr
   where l.manr = 46
     and l.ainr in (select x.ainr from t082auli x where x.manr = 46 and x.kzporto = 1
                    union
                    select y.ainr from t081auk y where y.manr = 46 and y.kzporto = 1)
)
select '1 Nur Rueckstand, Art ' || r.aart || ', Auftragsstatus ' || r.stat as bereich
      ,count(*) as anzahl
      ,'Kunden ' || count(distinct r.kdnr) || ' / letzte Lieferung Status ' || nvl(l.stat, 'keine')
       || ' / Sperre dort ' || nvl(to_char(l.kzporto), 'leer') as info
  from rueck r
  left join letzte z on z.manr = r.manr and z.ainr = r.ainr
  left join t082auli l on l.manr = z.manr and l.ainr = z.ainr and l.lauf = z.lauf
 group by r.aart, r.stat, l.stat, l.kzporto
union all
select '2 Folgelieferung, vorige ' || f.kz_vorher || ', Auftrag ' || f.kz_kopf || ', neue ' || f.kz
      ,count(*)
      ,'Auftraege ' || count(distinct f.ainr)
  from laeufe f
 where f.kz_vorher is not null
 group by f.kz_vorher, f.kz_kopf, f.kz
union all
select '3 Code ' || s.name, s.line, rtrim(s.text, chr(10) || chr(13) || ' ')
  from user_source s
 where s.type = 'PACKAGE BODY'
   and (   (s.name = 'SHC_LE_DRUCK' and s.line between 15480 and 15585)
        or (s.name = 'SHC_DRUCKVK'  and s.line between 85 and 145)
        or (s.name = 'SHC_EK010_4'  and s.line between 1270 and 1315))
 order by 1, 2;

--    Ergebnis 2026-12-31: 449 ohne Sperre, davon 407 RR (Status 8, fertig abgerechnet mit Restrückstand) und 42 LE/LK/LT.
--    Neue Lieferung aus der Rückstandszuteilung (SHC_EK010_4 1302) übernimmt KZPORTO aus dem Auftragskopf, Split beim Druck
--    (SHC_LE_DRUCK 15573) aus der bisherigen Lieferung -> hier reicht die Sperre im Kopf.

-- 9) Auftragskopf der Rückstandsaufträge sperren (Sicherung = Liste zum Aufheben). Erwartet: 449 Zeilen, Kontrolle 449 / 449 / 0
--    Ergebnis 2026-12-31: 449 / 449 / 0, committet.
create table t081auk_bak_20261231_rs as
select b.*
  from t081auk b
 where b.manr = 46
   and nvl(b.kzporto, 0) = 0
   and nvl(b.stat, ' ') <> '9'
   and b.kdnr in (select t.adrn from tmp_kd_faktsp_20261231 t)
   and exists (select 1 from t088rue r where r.manr = b.manr and r.ainr = b.ainr);

update t081auk b
   set b.kzporto = 1
 where b.manr = 46
   and nvl(b.kzporto, 0) = 0
   and b.ainr in (select s.ainr from t081auk_bak_20261231_rs s);

select (select count(*) from t081auk_bak_20261231_rs) as sicherung
      ,(select count(*) from t081auk b
          join t081auk_bak_20261231_rs s on s.manr = b.manr and s.ainr = b.ainr
         where b.kzporto = 1) as auftrag_gesperrt
      ,(select count(*) from t081auk b
          join t082auli l on l.manr = b.manr and l.ainr = b.ainr
         where b.manr = 46
           and b.kdnr in (select t.adrn from tmp_kd_faktsp_20261231 t)
           and nvl(b.stat, ' ') <> '9'
           and l.stat in ('1', '2', '3', '4') and l.renr <> 99999999
           and nvl(l.kzporto, 0) = 0) as offene_lief_ohne_sperre
  from dual;

-- Beim Aufheben beachten: Stamm (114), Belege aus den Sicherungen *_FS und *_RS UND alle seit dem 31.12.2026 neu angelegten
-- Aufträge/Lieferungen dieser Kunden. Schon vorher gesperrt war 1 Rückstandsauftrag (Art LE) -> nicht in den Sicherungen, nicht anfassen.
-- Später: Sperre im Stamm wieder aufheben (alle 114 hatten vorher 0)
/*
update t056ad a
   set a.faktsp = 0
 where a.manr = 46 and a.sart = 'K'
   and a.faktsp = 1
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);
*/
