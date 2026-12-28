-- =====================================================================================
-- Zweck   : Excel „Import - eRechnung Datenabgleich“ (KBS, Mail vom 2026-12-28) einspielen:
--           T679ERK (E-Rechnungsversand, SHC679K), T056AD (REFNR, IDNR, LEITWEGID), T337INFP (S10, S13)
-- Mandant : SHC / KBS (MANR = 46)
-- Status  : IN ARBEIT 2026-12-28. Schritt 1 ausgeführt, Schritt 2 vorbereitet. Import erst am 31.12.2026.
--           Schwesterablauf für BS: queries/bs_shc679k_xrechnung_import.sql
-- ACHTUNG : Änderungen nur Schritt für Schritt, AutoCommit in PL/SQL Developer AUS.
-- Excel   : 2.059 Kunden, keine Duplikate. Spalte B = Kundennummer (1.750, AKTION 'P' pflegen) oder „löschen“ (309, 'L').
--           Alle 'P': ART XR, Mail an die eigene Adresse, GUTSCH J, AUSGABEDATEIEN XML, LEITWEGID '.', S10 = 3.
--           Spalten ohne Tabelle/Feld in Zeile 1/2 (Mail, EmailInvoic, Land, ILN, KULI, VERB, LNR) sind nur Info.
-- Regeln  : XML_VERSION und DRUCK nicht anfassen (in SHCWare gefüllt, in der Excel leer bzw. nicht enthalten).
--           „löschen“ = nur den Eintrag im SHC679K (T679ERK) entfernen; Kunde, REFNR, IDNR, LEITWEGID, S10, S13 bleiben
--           (Entscheidung Benutzer 2026-12-28).
-- Offen   : - Hat der Musterkunde (T070BETR.DEFK) einen Eintrag in T679ERK? Bei BS gilt der laut Quelltext für alle Kunden ohne
--             eigenen Eintrag, also auch für die gelöschten -> in der Vorschau prüfen.
--           - Darf '.' vorhandene Steuernummern/Leitweg-IDs überschreiben? '.' als USt-ID?
--           - Leere „EMAIL Kopie“: vorhandenes CC löschen oder behalten (heute 32 Sätze mit CC)?
-- =====================================================================================

-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand T679ERK (nur lesend)
--   Ergebnis 2026-12-28: 2.058 Sätze, kein Kunde mit mehreren Arten. M 262 (175 inaktiv), XR 1.796 (19 inaktiv).
--   Nur 1 Satz mit eigener Adresse rechnungsversand@..., alle anderen mit anderer oder ohne Mail. AUSGABEDATEIEN bei XR
--   fast immer leer (= alles, nur 7 x XML, 3 x ALL). XML_VERSION bei allen XR, DRUCK bei allen Sätzen gefüllt.
--   GUTSCH bei M: 166 J / 93 N / 3 leer = passt zu den „löschen“-Zeilen der Excel (213 J / 93 N / 3 leer)
--   -> vermutlich fallen alle M und 47 XR weg, 1.749 XR werden geändert, 1 Kunde ist neu (Vorschau prüft das).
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

-- Kontrolle nach dem Commit. Erwartet:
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
