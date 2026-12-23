-- =====================================================================================
-- Zweck   : Kundenstamm Betrieb 30 aus der Excel „BSM_Master_final_3“ pflegen (Mail, E-Rechnungs-Adresse, Leitweg-ID,
--           USt-ID, Steuernummer, Land, ZUGFeRD)
-- Mandant : BS, NUR MANR = 30. Betrieb 70 hat dieselben Kundennummern für ANDERE Kunden -> MANR = 30 nie weglassen!
-- Status  : in Arbeit seit 2026-12-23; Schritt 1 noch nicht ausgeführt
-- Vorlage : queries/bs70_kunden_excel_abgleich.sql (gleicher Ablauf, Betrieb 70)
-- Excel   : 32.479 Kunden (Anrede überall „Firma“), 22.708 davon ohne jede Angabe außer Name/Land. Gefüllt: EMAIL1 8.735,
--           MAIL_INVOIC 2.847, LEITWEG_ID 2.875 (2.824 '.'), UST_IDNR 6.666 (1.201 '.'), STEUERNUMMER 3.743 (2.384 '.'),
--           Z_ZUGFERD 2.850 (2.831 J, 19 N). Alle Mailadressen formal in Ordnung.
-- Regeln  : wie Betrieb 70: '.' ist ein echter Wert und wird übernommen, AUCH bei der USt-ID (Benutzer 2026-12-23);
--           vorhandene Steuernummern nie ersetzen, leere Zellen löschen nichts, KommKz immer 'E'.
-- Offen   : - Länderkürzel, die nicht im Länderstamm stehen: B, DK, I, E, P, S, IRL, CN, BG, CDN (Umsetzung wie am 2026-12-22),
--             ohne Eintrag im Stamm: RO, ZA, M. Land nicht blind übernehmen (P bei 129196 = Polen).
--           - 14 Kommentare „ZU TUN“ bei USt-ID, 2 beim Namen; 14 USt-IDs mit falschem Format
--           - 3 Kunden mit ZUGFeRD J ohne Rechnungsmail (325910, 348172, 370977)
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand (nur lesend)
-- -------------------------------------------------------------------------------------
with k as (
  select a.adrn, a.fr3, trim(a.anrs) anrs, trim(a.name) name, trim(a.land) land, trim(a.idnr) idnr
        ,trim(a.refnr) refnr, trim(a.leitwegid) leitwegid, trim(a.kuli) kuli
    from t056ad a
   where a.manr = 30 and a.sart = 'K'
), f as (
            select adrn, 'LAND'      feld, land      wert from k
  union all select adrn, 'IDNR'      feld, idnr      wert from k
  union all select adrn, 'REFNR'     feld, refnr     wert from k
  union all select adrn, 'LEITWEGID' feld, leitwegid wert from k
  union all select adrn, 'KULI'      feld, kuli      wert from k
), e as (
  select '0 Stichprobe' bereich, k.adrn merkmal, 1 anzahl, 1 kunden, k.name bsp_von, k.land bsp_bis
    from k
   where trim(k.adrn) in ('100023', '100035', '100090', '29573', '306447', '364194')
  union all
  select '1 Kunden', case when k.fr3 = 1 then 'inaktiv' else 'aktiv' end
        ,count(*), count(distinct k.adrn), min(k.adrn), max(k.adrn)
    from k
   group by case when k.fr3 = 1 then 'inaktiv' else 'aktiv' end
  union all
  select '2 Anrede', 'ANRS = ' || k.anrs
        ,count(*), count(distinct k.adrn), min(k.name), max(k.name)
    from k
   group by 'ANRS = ' || k.anrs
  union all
  select '3 T056AD', f.feld || case when f.wert is null then ': leer' when f.wert = '.' then ': Punkt' else ': gefuellt' end
        ,count(*), count(distinct f.adrn), min(f.wert), max(f.wert)
    from f
   group by f.feld || case when f.wert is null then ': leer' when f.wert = '.' then ': Punkt' else ': gefuellt' end
  union all
  select '4 T042WKOM Mail'
        ,w.art || ' / Folge ' || w.folge || ' / Kenn ' || w.kenn || ' / Kz ' || w.telkz
               || case when w.persnr = 0 then ' / Kunde' else ' / Ansprechpartner' end
               || case when trim(w.nr) is null then ' / NR leer' end
        ,count(*), count(distinct w.adrn), min(w.nr), max(w.nr)
    from t042wkom w
   where w.manr = 30 and w.sart = 'K'
     and (w.nr like '%@%' or upper(w.art) like '%MAIL%' or upper(w.art) = 'INVOIC')
   group by w.art || ' / Folge ' || w.folge || ' / Kenn ' || w.kenn || ' / Kz ' || w.telkz
               || case when w.persnr = 0 then ' / Kunde' else ' / Ansprechpartner' end
               || case when trim(w.nr) is null then ' / NR leer' end
  union all
  select '5 T337INFP', u.infokz || ' = ' || i.label
        ,count(*), count(distinct u.adrn), substr(min(u.inhalt1), 1, 60), substr(max(u.inhalt1), 1, 60)
    from t337infp u
    left join t335info i on i.sart = u.sart and i.infokz = u.infokz
   where u.manr = 30 and u.sart = 'KND' and u.sart56 = 'K'
   group by u.infokz || ' = ' || i.label
  union all
  select '6 T679ERK', 'Art ' || r.art
        ,count(*), count(distinct r.kdnr), substr(min(r.mail), 1, 60), substr(max(r.mail), 1, 60)
    from t679erk r
   where r.manr = 30
   group by 'Art ' || r.art
)
select user schema_name, e.*
  from e
 order by e.bereich, e.merkmal;
