-- Zweck   : Fakturiersperre für alle Kunden mit SEPA-Lastschrift setzen: Kundenstamm (T056AD.FAKTSP = 1) UND offene Aufträge
--           (T081AUK.KZPORTO / T082AULI.KZPORTO = 1). Vorlage und Wirkung: kbs_fakturiersperre_sepa.sql, NOTES.md „Fakturiersperre“.
-- Mandant : BS, Betrieb 30 (BSM) und 70 (MHC). Eigene Kunden je Betrieb -> immer MANR UND ADRN/KDNR.
-- Status  : ENTWURF 2026-12-31, noch nichts geändert.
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
