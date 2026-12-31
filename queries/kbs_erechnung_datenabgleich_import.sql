-- =====================================================================================
-- Zweck   : Excel „Import - eRechnung Datenabgleich“ (KBS, Mail vom 2026-12-28) einspielen:
--           T679ERK (E-Rechnungsversand, SHC679K), T056AD (REFNR, IDNR, LEITWEGID), T337INFP (S10, S13)
-- Mandant : SHC / KBS (MANR = 46)
-- Status  : EINGESPIELT und committet 2026-12-31 (309 gelöscht, 1.750 gepflegt/neu, 1.750 Kundenstämme). In neuer Sitzung geprüft. Offen: Sichtprüfung, Testrechnung.
--           Schwesterablauf für BS: queries/bs_shc679k_xrechnung_import.sql
-- ACHTUNG : Änderungen nur Schritt für Schritt, AutoCommit in PL/SQL Developer AUS.
-- Excel   : 2.059 Kunden, keine Duplikate. Spalte B = Kundennummer (1.750, AKTION 'P' pflegen) oder „löschen“ (309, 'L').
--           Alle 'P': ART XR, Mail an die eigene Adresse, GUTSCH J, AUSGABEDATEIEN XML, LEITWEGID '.', S10 = 3.
--           Spalten ohne Tabelle/Feld in Zeile 1/2 (Mail, EmailInvoic, Land, ILN, KULI, VERB, LNR) sind nur Info.
--           Neue Fassung vom 2026-12-28, 14:44: Zelle für Zelle verglichen, einziger Unterschied XML_VERSION = SHC_XR_3.0 bei allen 'P'
--           (und Spalte L jetzt eindeutig als AUSGABEDATEIEN beschriftet) -> Hilfstabelle per Schritt 2d ergänzt.
-- Regeln  : DRUCK nicht anfassen (in SHCWare gefüllt, in der Excel nicht enthalten).
--           „löschen“ = nur den Eintrag im SHC679K (T679ERK) entfernen; Kunde, REFNR, IDNR, LEITWEGID, S10, S13 bleiben
--           (Entscheidung Benutzer 2026-12-28).
--           Entscheidungen Benutzer 2026-12-28: '.' wird übernommen, auch als USt-ID; USt-ID bei 32537 und 29811 sowie Steuernummer bei
--           34058 behalten; 21 USt-IDs mit falscher Prüfziffer entfernen (umgesetzt als '.', Schritt 3d).
--           Leere „EMAIL Kopie“ = vorhandenes CC behalten (26 Kunden, Benutzer 2026-12-28).
--           29538 (EGU) fehlt in der Excel, vom Benutzer gemeldet: direkt in SHCWare nachgepflegt -> der Import fasst ihn nicht an.
-- Offen   : - Kunde klärt: manueller Versand (MVERSAND 'J') bei 17212, 17863, 29235, 29357, 31546.
--           - Kunde klärt: 13496 und 31099 (neu, nicht in der Excel) senden direkt an den Kunden statt an rechnungsversand@.
-- =====================================================================================

-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand T679ERK (nur lesend)
--   Ergebnis 2026-12-28: 2.058 Sätze, kein Kunde mit mehreren Arten. M 262 (175 inaktiv), XR 1.796 (19 inaktiv).
--   Nur 1 Satz mit eigener Adresse rechnungsversand@..., alle anderen mit anderer oder ohne Mail. AUSGABEDATEIEN bei XR
--   fast immer leer (= alles, nur 7 x XML, 3 x ALL). XML_VERSION bei allen XR, DRUCK bei allen Sätzen gefüllt.
--   GUTSCH bei M: 166 J / 93 N / 3 leer = passt zu den „löschen“-Zeilen der Excel (213 J / 93 N / 3 leer)
--   -> alle M und 47 XR fallen weg (in Schritt 3 bestätigt), 1.746 XR bleiben, 4 Kunden sind neu, 3 stehen nicht in der Excel.
-- -------------------------------------------------------------------------------------
select x.art
      ,nvl(trim(x.ausgabedateien), '-')                    ausgabe
      ,nvl(trim(x.gutsch), '-')                            gutsch
      ,count(*)                                            anzahl
      ,sum(case when x.arten > 1 then 1 else 0 end)        mehrere_arten
      ,sum(case when x.fr3 = 1 then 1 else 0 end)          inaktiv
      ,sum(case when lower(trim(x.mail)) like 'rechnungsversand@%' then 1 else 0 end) mail_eigene
      ,count(trim(x.cc))                                   mit_cc
      ,count(trim(x.mtext))                                mit_mailtext
      ,count(trim(x.druck))                                mit_druck
      ,count(trim(x.xml_version))                          mit_xml_version
  from (select e.*, a.fr3
              ,count(*) over (partition by e.kdnr) arten
          from t679erk e
          left join t056ad a
            on a.manr = e.manr and a.sart = 'K' and a.adrn = e.kdnr
         where e.manr = 46) x
 group by x.art, nvl(trim(x.ausgabedateien), '-'), nvl(trim(x.gutsch), '-')
 order by 1, 2, 3;

-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle; Importdatei (alle Zellen Text) A2:M2060 per Strg+V ins Grid
--   Bei 'L' sind nur ADRN, AKTION, NAME gefüllt, damit dort keine Stammdaten überschrieben werden können.
-- -------------------------------------------------------------------------------------
create table tmp_kd_erechnung_20261231 (
   adrn            varchar2(8)
  ,aktion          varchar2(1)
  ,name            varchar2(100)
  ,art             varchar2(2)
  ,mail            varchar2(500)
  ,cc              varchar2(500)
  ,gutsch          varchar2(1)
  ,ausgabedateien  varchar2(3)
  ,refnr           varchar2(26)
  ,idnr            varchar2(20)
  ,leitwegid       varchar2(30)
  ,s10             varchar2(10)
  ,s13             varchar2(10)
);

select t.*, t.rowid from tmp_kd_erechnung_20261231 t;

-- Kontrolle nach dem Commit (2026-12-28 wie erwartet). Erwartet:
--   L:  309 /  309, alle übrigen 0
--   P: 1750 / 1750 / 1750 / 1750 / 102 / 1750 / 1750 / 1225 / 24 / 1750 / 1750 / 312 / 1438
select x.aktion, count(*) zeilen, count(distinct x.adrn) kunden
      ,sum(case when x.art = 'XR' then 1 else 0 end)                       xr
      ,sum(case when x.mail like 'rechnungsversand@%' then 1 else 0 end)   mail_eigene
      ,count(x.cc)                                                         mit_cc
      ,sum(case when x.gutsch = 'J' then 1 else 0 end)                     gutsch_j
      ,sum(case when x.ausgabedateien = 'XML' then 1 else 0 end)           nur_xml
      ,sum(case when x.refnr = '.' then 1 else 0 end)                      steuernr_punkt
      ,sum(case when x.idnr = '.' then 1 else 0 end)                       ustid_punkt
      ,sum(case when x.leitwegid = '.' then 1 else 0 end)                  leitweg_punkt
      ,sum(case when x.s10 = '3' then 1 else 0 end)                        s10_3
      ,sum(case when x.s13 = '1' then 1 else 0 end)                        zugferd_1
      ,sum(case when x.s13 = '0' then 1 else 0 end)                        zugferd_0
  from tmp_kd_erechnung_20261231 x
 group by x.aktion
 order by x.aktion;

-- 2d) Neue Excel-Fassung: XML_VERSION nachtragen (ändert nur die Hilfstabelle, erwartet: 1750 Zeilen)
alter table tmp_kd_erechnung_20261231 add (xml_version varchar2(25));

update tmp_kd_erechnung_20261231 x
   set x.xml_version = 'SHC_XR_3.0'
 where x.aktion = 'P';

commit;

-- 2e) Welche XML-Version haben die 1750 Kunden heute? (nur lesend)
--     Ergebnis 2026-12-28: 1746 x SHC_XR_3.0, 4 x kein Eintrag -> nur für die neuen Einträge nötig.
select nvl(x.xml_version, '-') version_neu
      ,case when e.kdnr is null then 'kein Eintrag' else nvl(trim(e.xml_version), 'leer') end version_heute
      ,count(*) anzahl
      ,min(x.adrn) bsp_kunde
  from tmp_kd_erechnung_20261231 x
  left join t679erk e on e.manr = 46 and e.kdnr = x.adrn
 where x.aktion = 'P'
 group by nvl(x.xml_version, '-')
         ,case when e.kdnr is null then 'kein Eintrag' else nvl(trim(e.xml_version), 'leer') end
 order by 3 desc;

-- -------------------------------------------------------------------------------------
-- Schritt 3: Vorschau je Feld (nur lesend) -> am 31.12. direkt vor dem Import wiederholen
--   01-10: nur Kunden mit AKTION 'P'. DAVON_PUNKT_STATT_WERT = '.' würde einen echten Wert ersetzen,
--          EXCEL_LEER = Excel leer, SHCWare gefüllt (z.B. vorhandene Kopie-Adresse).
--   20-28: Prüfungen, nur Spalte ANZAHL.
--   Ergebnis 2026-12-28: ART 4 neu (Kunden ohne Eintrag), MAIL 6 neu / 1743 geändert, CC 102 neu / 26 x Excel leer, GUTSCH 10 neu /
--   4 geändert, AUSGABEDATEIEN 1743 neu / 2 geändert, STEUERNR 1604 geändert (davon 1225 x Punkt statt Wert!), USTID 304 (24 x Punkt),
--   LEITWEGID 1748 (alle Punkt statt Wert!), S10 und S13 unverändert (T337INFP muss nicht angefasst werden). 20-22 = 0, 23 = 4,
--   24 = 262, 25 = 47, 26 = 0, 27 = 3 (Eintrag, aber nicht in der Excel), 28 = 0 (kein Eintrag beim Musterkunden).
-- -------------------------------------------------------------------------------------
with v as (
  select x.adrn, x.aktion, a.adrn stamm, e.kdnr eintrag
        ,trim(x.art)            x_art,  trim(e.art)            d_art
        ,trim(x.mail)           x_mail, trim(e.mail)           d_mail
        ,trim(x.cc)             x_cc,   trim(e.cc)             d_cc
        ,trim(x.gutsch)         x_gut,  trim(e.gutsch)         d_gut
        ,trim(x.ausgabedateien) x_aus,  trim(e.ausgabedateien) d_aus
        ,trim(x.refnr)          x_ref,  trim(a.refnr)          d_ref
        ,trim(x.idnr)           x_idn,  trim(a.idnr)           d_idn
        ,trim(x.leitwegid)      x_lei,  trim(a.leitwegid)      d_lei
        ,trim(x.s10)            x_s10,  trim(i.inhalt1)        d_s10
        ,trim(x.s13)            x_s13,  trim(z.inhalt1)        d_s13
        ,case when upper(trim(a.name)) <> upper(trim(x.name)) then 1 else 0 end name_abw
        ,case when a.fr3 = 1 then 1 else 0 end inaktiv
    from tmp_kd_erechnung_20261231 x
    left join t056ad a   on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
    left join t679erk e  on e.manr = 46 and e.kdnr = x.adrn
    left join t337infp i on i.manr = 46 and i.sart = 'KND' and i.sart56 = 'K' and i.infokz = 'S10' and i.adrn = x.adrn
    left join t337infp z on z.manr = 46 and z.sart = 'KND' and z.sart56 = 'K' and z.infokz = 'S13' and z.adrn = x.adrn
), w as (
            select '01 ART'            feld, x_art  x, d_art  d from v where aktion = 'P'
  union all select '02 MAIL'           feld, x_mail x, d_mail d from v where aktion = 'P'
  union all select '03 CC'             feld, x_cc   x, d_cc   d from v where aktion = 'P'
  union all select '04 GUTSCH'         feld, x_gut  x, d_gut  d from v where aktion = 'P'
  union all select '05 AUSGABEDATEIEN' feld, x_aus  x, d_aus  d from v where aktion = 'P'
  union all select '06 STEUERNR'       feld, x_ref  x, d_ref  d from v where aktion = 'P'
  union all select '07 USTID'          feld, x_idn  x, d_idn  d from v where aktion = 'P'
  union all select '08 LEITWEGID'      feld, x_lei  x, d_lei  d from v where aktion = 'P'
  union all select '09 S10'            feld, x_s10  x, d_s10  d from v where aktion = 'P'
  union all select '10 S13 ZUGFERD'    feld, x_s13  x, d_s13  d from v where aktion = 'P'
)
select w.feld, count(*) anzahl
      ,sum(case when w.x = w.d or (w.x is null and w.d is null)         then 1 else 0 end) gleich
      ,sum(case when w.x is not null and w.d is null                    then 1 else 0 end) neu
      ,sum(case when w.x is not null and w.d is not null and w.x <> w.d then 1 else 0 end) geaendert
      ,sum(case when w.x = '.' and w.d is not null and w.d <> '.'       then 1 else 0 end) davon_punkt_statt_wert
      ,sum(case when w.x is null and w.d is not null                    then 1 else 0 end) excel_leer
  from w
 group by w.feld
union all select '20 Kunde fehlt im Stamm',         count(*), null, null, null, null, null from v where stamm is null
union all select '21 Name abweichend',              count(*), null, null, null, null, null from v where name_abw = 1
union all select '22 Pflegen, aber inaktiv',        count(*), null, null, null, null, null from v where aktion = 'P' and inaktiv = 1
union all select '23 Pflegen, ohne Eintrag (neu)',  count(*), null, null, null, null, null from v where aktion = 'P' and eintrag is null
union all select '24 Loeschen, Art M',              count(*), null, null, null, null, null from v where aktion = 'L' and d_art = 'M'
union all select '25 Loeschen, Art XR',             count(*), null, null, null, null, null from v where aktion = 'L' and d_art = 'XR'
union all select '26 Loeschen, ohne Eintrag',       count(*), null, null, null, null, null from v where aktion = 'L' and eintrag is null
union all select '27 Eintrag, nicht in Excel',      count(*), null, null, null, null, null from t679erk e
           where e.manr = 46 and not exists (select 1 from tmp_kd_erechnung_20261231 x where x.adrn = e.kdnr)
union all select '28 Eintrag beim Musterkunden',    count(*), null, null, null, null, null from t679erk e
            join t070betr b on b.manr = e.manr and to_char(b.defk) = trim(e.kdnr)
           where e.manr = 46
 order by 1;

-- -------------------------------------------------------------------------------------
-- Schritt 3b: Welche alten Werte würden bei STEUERNR, USTID, LEITWEGID ersetzt? (nur lesend)
--   Ergebnis 2026-12-28: LEITWEGID 1748 x '1' -> '.' (nur anderer Platzhalter). STEUERNR 1225 x '.': 1197 davon sind USt-IDs im
--   falschen Feld, 28 andere Nummern, fast alle mit unpassender Stellenzahl (Ausnahme 34058: 337/5739/1564b); 379 x gleiche Ziffern, nur andere Schreibweise.
--   USTID 280 x nur Schreibweise (Leerzeichen, a0, 96), 24 x '.', davon 22 formal ungültig. Keine einzige Nummer inhaltlich geändert.
--   MUSTER_ALT: Ziffer = 9, Buchstabe = A. BSP_ALT_BYTES zeigt unsichtbare Zeichen (09 Tab, a0 geschütztes Leerzeichen, d/a Umbruch).
-- -------------------------------------------------------------------------------------
with v as (
            select 'STEUERNR'  feld, x.adrn, trim(x.refnr)     x, trim(a.refnr)     d
              from tmp_kd_erechnung_20261231 x
              join t056ad a on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
             where x.aktion = 'P'
  union all select 'USTID'     feld, x.adrn, trim(x.idnr)      x, trim(a.idnr)      d
              from tmp_kd_erechnung_20261231 x
              join t056ad a on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
             where x.aktion = 'P'
  union all select 'LEITWEGID' feld, x.adrn, trim(x.leitwegid) x, trim(a.leitwegid) d
              from tmp_kd_erechnung_20261231 x
              join t056ad a on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
             where x.aktion = 'P'
), m as (
  select v.feld, v.adrn, v.x, v.d
        ,regexp_replace(regexp_replace(v.d, '[0-9]', '9'), '[A-Za-z]', 'A') muster_alt
        ,case when v.x = '.' then 'Punkt'
              when nvl(regexp_replace(upper(v.x), '[^A-Z0-9]', ''), '#')
                 = nvl(regexp_replace(upper(v.d), '[^A-Z0-9]', ''), '#') then 'gleiche Nummer, andere Schreibweise'
              else 'andere Nummer' end neu
    from v
   where v.x <> v.d
)
select m.feld, m.muster_alt, m.neu, count(*) anzahl
      ,min(m.adrn) bsp_kunde
      ,min(m.d) keep (dense_rank first order by m.adrn) bsp_alt
      ,min(m.x) keep (dense_rank first order by m.adrn) bsp_neu
      ,dump(min(m.d) keep (dense_rank first order by m.adrn), 16) bsp_alt_bytes
  from m
 group by m.feld, m.muster_alt, m.neu
 order by m.feld, count(*) desc, m.muster_alt;

-- -------------------------------------------------------------------------------------
-- Schritt 3c: Einzelfälle für den Kunden, Vorlage für die neuen Einträge, Trigger (nur lesend)
--   Ergebnis 2026-12-28: neu 16488, 28763, 32517, 33982. Nicht in der Excel: 29538 (EGU), 33000 (Test Krancher), 7 (kein Kunde im
--   Stamm, Altlast). 26 x CC meist Adresse des Kunden. Vorlage für neue XR: DRUCK 'N', DRUCKER/SAMMELMAIL/MVERSAND/ZENTRAL/SKONTO leer.
--   Trigger T679ERK_PROT_TRIGGER (INSERT/UPDATE/DELETE) aktiv -> Code vor dem Import lesen (3e). 5 x XR mit MVERSAND 'J'.
-- -------------------------------------------------------------------------------------
select '1 neuer Eintrag' bereich, x.adrn kdnr, x.name, 1 anzahl
      ,'kommt neu als XR dazu' info
  from tmp_kd_erechnung_20261231 x
 where x.aktion = 'P'
   and not exists (select 1 from t679erk e where e.manr = 46 and e.kdnr = x.adrn)
union all
select '2 nicht in der Excel', e.kdnr, a.name, 1
      ,'Art ' || e.art || ', Mail ' || e.mail || ', CC ' || e.cc || ', inaktiv ' || a.fr3
  from t679erk e
  left join t056ad a on a.manr = e.manr and a.sart = 'K' and a.adrn = e.kdnr
 where e.manr = 46
   and not exists (select 1 from tmp_kd_erechnung_20261231 x where x.adrn = e.kdnr)
union all
select '3 Kopie heute, Excel leer', x.adrn, x.name, 1
      ,'CC ' || e.cc
  from tmp_kd_erechnung_20261231 x
  join t679erk e on e.manr = 46 and e.kdnr = x.adrn
 where x.aktion = 'P' and x.cc is null and trim(e.cc) is not null
union all
select '4 Gutschrift N wird J', x.adrn, x.name, 1
      ,'Mail heute ' || e.mail
  from tmp_kd_erechnung_20261231 x
  join t679erk e on e.manr = 46 and e.kdnr = x.adrn
 where x.aktion = 'P' and trim(e.gutsch) = 'N'
union all
select '5 Werte vorhandener XR', null, null, count(*)
      ,'Druck [' || e.druck || '] Drucker [' || e.drucker || '] Sammelmail [' || e.sammelmail ||
       '] Manuell [' || e.mversand || '] Zentral [' || e.zentral || '] Skonto [' || e.skonto || ']'
  from t679erk e
 where e.manr = 46 and e.art = 'XR'
 group by e.druck, e.drucker, e.sammelmail, e.mversand, e.zentral, e.skonto
union all
select '6 Trigger', null, null, 1
      ,g.trigger_name || ' / ' || g.status || ' / ' || g.triggering_event
  from user_triggers g
 where g.table_name = 'T679ERK'
 order by 1, 4 desc, 2;

-- -------------------------------------------------------------------------------------
-- Schritt 3d: Entscheidungen in die Hilfstabelle übernehmen (ändert nur die Hilfstabelle)
-- -------------------------------------------------------------------------------------
-- 3d-1) USt-ID bei 32537 und 29811 behalten (heutiger Wert ohne Leerzeichen; erwartet: 2 Zeilen)
update tmp_kd_erechnung_20261231 x
   set x.idnr = (select regexp_replace(a.idnr, '[^A-Za-z0-9]', '')
                   from t056ad a
                  where a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn)
 where x.aktion = 'P'
   and x.adrn in ('32537', '29811');

-- 3d-2) Steuernummer bei 34058 behalten (heutiger Wert unverändert; erwartet: 1 Zeile)
update tmp_kd_erechnung_20261231 x
   set x.refnr = (select trim(a.refnr)
                    from t056ad a
                   where a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn)
 where x.aktion = 'P'
   and x.adrn = '34058';

-- 3d-3) 21 USt-IDs mit falscher Prüfziffer durch '.' ersetzen (erwartet: 21 Zeilen)
update tmp_kd_erechnung_20261231 x
   set x.idnr = '.'
 where x.aktion = 'P'
   and x.adrn in ('15302', '15432', '16322', '17254', '18027', '28429', '29224', '29246', '29266', '29799', '30219'
                 ,'30434', '30493', '30541', '30718', '30728', '31106', '32076', '32085', '33349', '33913');

commit;   -- nur Hilfstabelle

-- 3d-4) Kontrolle (2026-12-28 wie erwartet, 34058 inzwischen ohne das b am Ende). Erwartet: 1750 / 43 / 1224 / DE124090759 / DE288089049 / 337/5739/1564b
select count(*) zeilen
      ,sum(case when x.idnr  = '.' then 1 else 0 end)      ustid_punkt
      ,sum(case when x.refnr = '.' then 1 else 0 end)      steuernr_punkt
      ,max(case when x.adrn = '32537' then x.idnr end)     ustid_32537
      ,max(case when x.adrn = '29811' then x.idnr end)     ustid_29811
      ,max(case when x.adrn = '34058' then x.refnr end)    steuernr_34058
  from tmp_kd_erechnung_20261231 x
 where x.aktion = 'P';

-- -------------------------------------------------------------------------------------
-- Schritt 3e: Trigger-Code lesen, Kunden mit manuellem Versand (nur lesend)
--   Ergebnis 2026-12-28: Trigger schreibt nur das Änderungsprotokoll (T310CP1/T310CP3), Fehler werden abgefangen -> unkritisch.
--   AUSGABEDATEIEN und XML_VERSION protokolliert er NICHT -> alte Werte stehen nur in der Sicherung (Schritt 5).
-- -------------------------------------------------------------------------------------
select '1 Trigger-Code' bereich, s.line zeile, null kdnr
      ,rtrim(s.text, chr(10) || chr(13) || ' ') info
  from user_source s
 where s.name = 'T679ERK_PROT_TRIGGER'
   and s.type = 'TRIGGER'
union all
select '2 Manueller Versand', null, e.kdnr
      ,a.name || ' / Excel: ' || nvl(x.aktion, 'nicht enthalten') || ' / Mail heute ' || e.mail
  from t679erk e
  left join t056ad a on a.manr = e.manr and a.sart = 'K' and a.adrn = e.kdnr
  left join tmp_kd_erechnung_20261231 x on x.adrn = e.kdnr
 where e.manr = 46
   and e.mversand = 'J'
 order by 1, 2, 3;

-- #####################################################################################
-- TEIL B: IMPORT AM 31.12.2026 (erst nach Freigabe; Zeitpunkt zum Rechnungslauf mit dem Kunden abstimmen)
--   AutoCommit AUS, Schritt 6 und 7 im selben Fenster.
-- #####################################################################################

-- -------------------------------------------------------------------------------------
-- Schritt 4: Schritt 3 (Vorschau) wiederholen und mit dem Ergebnis vom 28.12. vergleichen
--   Erwartet abweichend wegen 3d: STEUERNR davon Punkt 1224, USTID davon Punkt 43. Zusätzlich 4b.
-- -------------------------------------------------------------------------------------
--   Ergebnis 2026-12-31: wie am 28.12. bis auf: STEUERNR 12 x und USTID 21 x inzwischen leer (alle bekommen '.', kein Wert geht
--   verloren; Punkt statt Wert 1212 + 12 = 1224, 22 + 21 = 43), Zeile 27 = 5 statt 3 (2 neue Einträge). Klärung mit 4a.
-- 4a) Was hat sich seit dem 28.12. geändert? (nur lesend)
select '1 Eintrag nicht in Excel' bereich, e.kdnr kdnr, a.name name
      ,'Art ' || e.art || ', Mail ' || e.mail || ', Druck ' || e.druck info
  from t679erk e
  left join t056ad a on a.manr = e.manr and a.sart = 'K' and a.adrn = e.kdnr
 where e.manr = 46
   and not exists (select 1 from tmp_kd_erechnung_20261231 x where x.adrn = e.kdnr)
union all
select '2 USt-ID jetzt leer', x.adrn, x.name
      ,'wird ' || x.idnr || ', Steuernummer heute ' || a.refnr
  from tmp_kd_erechnung_20261231 x
  join t056ad a on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
 where x.aktion = 'P' and trim(a.idnr) is null
union all
select '3 Steuernummer jetzt leer', x.adrn, x.name
      ,'wird ' || x.refnr || ', USt-ID heute ' || a.idnr
  from tmp_kd_erechnung_20261231 x
  join t056ad a on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
 where x.aktion = 'P' and trim(a.refnr) is null
union all
select '4 Protokoll ' || c.tabelle || ' ' || f.feldname, null, null
      ,to_char(trunc(c.datum), 'dd.mm.yyyy') || ', Sachb. ' || c.sac || ', Anzahl ' || count(*)
  from t310cp1 c
  join t310cp3 f on f.cid = c.cid and f.tabelle = c.tabelle
 where c.datum >= date '2026-12-28'
   and c.keyinhalt like '46|%'
   and (   (c.tabelle = 'T056AD'  and f.feldname in ('IDNR', 'REFNR'))
        or (c.tabelle = 'T679ERK' and f.feldname in ('ART', 'MAIL')))
 group by c.tabelle, f.feldname, trunc(c.datum), c.sac
 order by 1, 2, 4;

--   Ergebnis 2026-12-31: leer sind genau die 21 USt-IDs aus 3d-3 und die 12 Steuernummern, von der KBS selbst (KRAN) ab dem 28.12. gepflegt.
--   Neu im SHC679K und nicht in der Excel: 13496 und 31099 (Art XR, Mail geht direkt an den Kunden) -> Import fasst sie nicht an.
-- 4c) Würde der Import Nummern überschreiben, die seit dem 28.12. gepflegt wurden? (nur lesend) Spalte ERGEBNIS = PRUEFEN ansehen
--   Ergebnis 2026-12-31: 9 x PRUEFEN, alles USt-IDs im Feld Steuernummer (USt-ID steht in der Excel richtig in IDNR) -> '.' wie entschieden.
--   3 x gleiche Nummer. Kein neuer Wert geht verloren. (Die Excel schreibt Steuernummern einheitlich als 999/999/9999 bzw. 999/999/99999.)
with p as (
  select c.datum, c.sac, f.feldname, f.inhalt_alt, f.inhalt_neu
        ,'|' || c.keyinhalt || '|' as schluessel
    from t310cp1 c
    join t310cp3 f on f.cid = c.cid and f.tabelle = c.tabelle
   where c.datum >= date '2026-12-28'
     and c.tabelle = 'T056AD'
     and c.keyinhalt like '46|%'
     and f.feldname in ('IDNR', 'REFNR')
)
select x.adrn as kdnr, x.name, p.feldname as feld
      ,to_char(p.datum, 'dd.mm. hh24:mi') as geaendert, p.sac
      ,p.inhalt_alt as alt, p.inhalt_neu as neu
      ,case when p.feldname = 'IDNR' then a.idnr else a.refnr end as heute
      ,case when p.feldname = 'IDNR' then x.idnr else x.refnr end as nach_import
      ,case when regexp_replace(upper(case when p.feldname = 'IDNR' then a.idnr else a.refnr end), '[^A-Z0-9]', '')
               = regexp_replace(upper(case when p.feldname = 'IDNR' then x.idnr else x.refnr end), '[^A-Z0-9]', '')
            then 'gleiche Nummer' else 'PRUEFEN' end as ergebnis
  from p
  join tmp_kd_erechnung_20261231 x on instr(p.schluessel, '|' || x.adrn || '|') > 0
  join t056ad a on a.manr = 46 and a.sart = 'K' and a.adrn = x.adrn
 where x.aktion = 'P'
   and trim(case when p.feldname = 'IDNR' then a.idnr else a.refnr end) is not null
 order by 10 desc, p.datum, x.adrn;

-- 4b) Wie viele Zeilen fassen 6a bis 6c an? (Zahlen notieren, sie müssen in Schritt 6 genauso herauskommen)
--     Generalprobe 2026-12-28: 309 / 1750 / 1750 / 0
select (select count(*) from t679erk e join tmp_kd_erechnung_20261231 x on x.adrn = e.kdnr
         where e.manr = 46 and x.aktion = 'L')                                                  loeschen_6a
      ,(select count(*) from tmp_kd_erechnung_20261231 x
          left join t679erk e on e.manr = 46 and e.kdnr = x.adrn and e.art = x.art
         where x.aktion = 'P'
           and (e.kdnr is null
                or x.mail                  <> nvl(trim(e.mail), '#')
                or nvl(x.cc, nvl(trim(e.cc), '#')) <> nvl(trim(e.cc), '#')
                or x.gutsch                <> nvl(trim(e.gutsch), '#')
                or x.ausgabedateien        <> nvl(trim(e.ausgabedateien), '#')
                or x.xml_version           <> nvl(trim(e.xml_version), '#')))                   pflegen_6b
      ,(select count(*) from tmp_kd_erechnung_20261231 x
          join t056ad t on t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn
         where x.aktion = 'P'
           and (x.refnr                    <> nvl(trim(t.refnr), '#')
                or x.idnr                  <> nvl(trim(t.idnr), '#')
                or x.leitwegid             <> nvl(trim(t.leitwegid), '#')))                     stamm_6c
      ,(select count(*) from tmp_kd_erechnung_20261231 x
          join t679erk e on e.manr = 46 and e.kdnr = x.adrn
         where x.aktion = 'P' and e.art <> 'XR')                                                andere_art_soll_0
  from dual;

-- -------------------------------------------------------------------------------------
-- Schritt 5: Sicherung. Kontrolle: Original = Sicherung, T056AD 1750
--   Ergebnis 2026-12-31: 2060 / 2060 / 1750
-- -------------------------------------------------------------------------------------
create table t679erk_bak_20261231 as
select e.* from t679erk e
 where e.manr = 46;

create table t056ad_bak_20261231 as
select t.* from t056ad t
 where t.manr = 46 and t.sart = 'K'
   and t.adrn in (select x.adrn from tmp_kd_erechnung_20261231 x where x.aktion = 'P');

select (select count(*) from t679erk e where e.manr = 46) erk_original
      ,(select count(*) from t679erk_bak_20261231)        erk_sicherung
      ,(select count(*) from t056ad_bak_20261231)         stamm_sicherung
  from dual;

-- -------------------------------------------------------------------------------------
-- Schritt 6: Änderungen (noch kein Commit)
-- -------------------------------------------------------------------------------------
-- 6a) „löschen“: nur der Eintrag im SHC679K (erwartet: LOESCHEN_6A, am 28.12. 309)
delete from t679erk e
 where e.manr = 46
   and exists (select 1 from tmp_kd_erechnung_20261231 x
                where x.adrn = e.kdnr and x.aktion = 'L');

-- 6b) Pflegen und neu anlegen (erwartet: PFLEGEN_6B). Leere „EMAIL Kopie“ = vorhandenes CC behalten.
merge into t679erk e
using (select x.adrn, x.art, x.mail, x.cc, x.gutsch, x.ausgabedateien, x.xml_version
         from tmp_kd_erechnung_20261231 x
        where x.aktion = 'P') q
   on (e.manr = 46 and e.kdnr = q.adrn and e.art = q.art)
 when matched then
      update set e.mail           = q.mail
                ,e.cc             = nvl(q.cc, e.cc)
                ,e.gutsch         = q.gutsch
                ,e.ausgabedateien = q.ausgabedateien
                ,e.xml_version    = q.xml_version
       where q.mail               <> nvl(trim(e.mail), '#')
          or nvl(q.cc, nvl(trim(e.cc), '#')) <> nvl(trim(e.cc), '#')
          or q.gutsch             <> nvl(trim(e.gutsch), '#')
          or q.ausgabedateien     <> nvl(trim(e.ausgabedateien), '#')
          or q.xml_version        <> nvl(trim(e.xml_version), '#')
 when not matched then
      insert (manr, kdnr, art, mail, cc, gutsch, ausgabedateien, xml_version, druck)
      values (46, q.adrn, q.art, q.mail, q.cc, q.gutsch, q.ausgabedateien, q.xml_version, 'N');

-- 6c) Kundenstamm: Steuernummer, USt-ID, Leitweg-ID in einem Schritt (erwartet: STAMM_6C)
--     Jede geänderte Zeile wird per Trigger für DATEV vorgemerkt -> Buchhaltung vorher informieren.
merge into t056ad t
using (select x.adrn, x.refnr, x.idnr, x.leitwegid
         from tmp_kd_erechnung_20261231 x
        where x.aktion = 'P') q
   on (t.manr = 46 and t.sart = 'K' and t.adrn = q.adrn)
 when matched then
      update set t.refnr     = q.refnr
                ,t.idnr      = q.idnr
                ,t.leitwegid = q.leitwegid
       where q.refnr     <> nvl(trim(t.refnr), '#')
          or q.idnr      <> nvl(trim(t.idnr), '#')
          or q.leitwegid <> nvl(trim(t.leitwegid), '#');

-- -------------------------------------------------------------------------------------
-- Schritt 7: Kontrolle in derselben Sitzung
--   Erwartet: 0 / 1750 / 1750 / 0 / 128 -> commit; sonst rollback;
--   (CC: 102 Metro-Kunden neu + 26 behaltene)
--   Ergebnis 2026-12-31: 0 / 1750 / 1750 / 0 / 128, committet.
-- -------------------------------------------------------------------------------------
select (select count(*) from t679erk e join tmp_kd_erechnung_20261231 x on x.adrn = e.kdnr
         where e.manr = 46 and x.aktion = 'L')                                                  noch_nicht_geloescht
      ,(select count(*) from tmp_kd_erechnung_20261231 x
          join t679erk e on e.manr = 46 and e.kdnr = x.adrn and e.art = x.art
         where x.aktion = 'P' and e.mail = x.mail and e.gutsch = x.gutsch
           and e.ausgabedateien = x.ausgabedateien and e.xml_version = x.xml_version
           and (x.cc is null or e.cc = x.cc))                                                   erk_gleich
      ,(select count(*) from tmp_kd_erechnung_20261231 x
          join t056ad t on t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn
         where x.aktion = 'P' and trim(t.refnr) = x.refnr and trim(t.idnr) = x.idnr
           and trim(t.leitwegid) = x.leitwegid)                                                 stamm_gleich
      ,(select count(*) from (select b.* from t679erk_bak_20261231 b
                               where not exists (select 1 from tmp_kd_erechnung_20261231 x where x.adrn = b.kdnr)
                              minus
                              select e.* from t679erk e where e.manr = 46))                     fremde_geaendert
      ,(select count(*) from t679erk e join tmp_kd_erechnung_20261231 x on x.adrn = e.kdnr
         where e.manr = 46 and x.aktion = 'P' and trim(e.cc) is not null)                       mit_cc
  from dual;

-- commit;
-- rollback;

-- -------------------------------------------------------------------------------------
-- Schritt 8: Abfrage unten in einem NEUEN SQL-Fenster, dann im SHCWare einen neuen, einen geänderten und einen gelöschten
--   Kunden ansehen und mit dem Kunden eine Testrechnung (XR) prüfen. Später löschen: TMP_KD_ERECHNUNG_20261231, nach einigen
--   Wochen die beiden Sicherungen.
-- -------------------------------------------------------------------------------------

-- Erwartet: 1755 (2060 - 309 + 4) / 0 / 4 (13496, 31099, 33000, 7) / 5
-- Ergebnis 2026-12-31: 1755 / 0 / 4 / 5
select (select count(*) from t679erk e where e.manr = 46) as eintraege
      ,(select count(*) from t679erk e where e.manr = 46 and e.art <> 'XR') as andere_art
      ,(select count(*) from t679erk e where e.manr = 46
          and lower(trim(e.mail)) <> 'rechnungsversand@kbs-gastrotechnik.de') as andere_mail
      ,(select count(*) from t679erk e where e.manr = 46 and e.mversand = 'J') as manuell
  from dual;

-- -------------------------------------------------------------------------------------
-- RÜCKWEG (nur falls nach dem COMMIT etwas nicht stimmt; verwirft auch spätere Pflege dieser Felder)
-- -------------------------------------------------------------------------------------
-- delete from t679erk e where e.manr = 46;
-- insert into t679erk select b.* from t679erk_bak_20261231 b;
-- merge into t056ad t using t056ad_bak_20261231 b on (t.manr = b.manr and t.sart = b.sart and t.adrn = b.adrn)
--  when matched then update set t.refnr = b.refnr, t.idnr = b.idnr, t.leitwegid = b.leitwegid
--   where nvl(t.refnr, '#') <> nvl(b.refnr, '#') or nvl(t.idnr, '#') <> nvl(b.idnr, '#')
--      or nvl(t.leitwegid, '#') <> nvl(b.leitwegid, '#');
