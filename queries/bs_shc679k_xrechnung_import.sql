-- =====================================================================================
-- Zweck   : Liste „SHC679K_neu“ (Kundendefinitionen E-Rechnungsversand, Programm SHC679K) in T679ERK importieren
-- Mandant : BS, Betrieb 30 (BSM) und 70 (MHC). 35 Kundennummern der Liste kommen in beiden Betrieben vor
--           (verschiedene Kunden!) -> immer MANR UND KDNR joinen.
-- Status  : AUSGEFÜHRT und bestätigt (commit) am 2026-12-31 vor dem Nachtlauf: 5.215 Zeilen importiert (5.198 neu, 17 geändert),
--           120 alte M-Einträge gelöscht, Kontrolle Schritt 8 in Ordnung.
-- Hinweis : 120 Kunden in Betrieb 30 hatten Art M (Mail an den Kunden) und stehen in der Excel als XR. ART gehört zum
--           Schlüssel -> der Import legt XR neben M an, SHCWare würde beides versenden (4f). Entschieden (Benutzer 2026-12-31):
--           ganz auf XR umstellen, M gelöscht (7b). Diese Kunden bekommen ihre Rechnung nur noch über die Nachbearbeitung.
--
-- ACHTUNG : Teil B ändert Produktivdaten! Schritt für Schritt, AutoCommit in PL/SQL Developer AUS.
-- Excel   : 5.302 Zeilen, keine doppelten Schlüssel: 30/XR 2.852, 30/M 2, 70/XR 2.448.
--           Alle XR-Zeilen sind gleich aufgebaut: Mail an die eigene Adresse rechnungsversand@..., Druck ja,
--           Drucker BS1, Gutschrift ja, SHC_XR_3.0, nur XML-Datei, Sammelmail N.
--           Sortierung der Excel: oben 203 (BSM) bzw. 21 (MHC) Kunden mit vorhandenem Eintrag, danach die neuen.
-- Mapping : AN->MAIL, DRUCK/GUTSCH ja/nein->J/N, AUSG_DAT „nur XML-Datei“->XML, „alles“ (nur Art M)->leer, übrige Spalten 1:1.
--           An vorhandenen Einträgen bestätigt (Schritt 1, 2026-12-28).
--           In der ganzen Excel leer und deshalb nicht importiert: SAMMELNR, SACHBEARB, CC, BCC, BETREFF, TEXT,
--           MANUELL, ZENTRALREGULIERUNG.
-- Bestätigt: XRechnungen gehen nur an die eigene Adresse und werden dort nachbearbeitet, SHCWare kann nicht alles (Benutzer 2026-12-28).
-- Regeln  : leere Excel-Zelle = vorhandenen Wert in SHCWare behalten; Einträge, die nicht in der Excel stehen,
--           bleiben unverändert (Schritt 4c listet sie auf). Beides noch vom Kunden bestätigen lassen.
-- =====================================================================================


-- #####################################################################################
-- TEIL A: Vorbereitung, jederzeit möglich (liest nur; legt in Schritt 2 eine eigene Hilfstabelle an)
-- #####################################################################################

-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand. Werte stehen in [ ], damit leer [] und Leerzeichen [ ] unterscheidbar sind.
--   Worauf achten: - Bereich 1: so speichert SHCWare vorhandene XR-Einträge (J/N, XML, Drucker) = Vorlage fürs Mapping
--                  - Bereich 2: Betrieb 30 UND 70 müssen vorkommen (Fremdschlüssel T679ERK.MANR -> T679ERS)
--                  - Bereich 3: Schreibweise der XML-Version SHC_XR_3.0
--                  - Bereich 4: Trigger auf T679ERK (falls vorhanden: Code vor Teil B lesen)
--   Ergebnis 2026-12-28: 30: 122 x M (alle Kundenadresse), 82 x XR (alle eigene Adresse); 70: 1 x M (30267, ohne Mail, nicht
--   in der Excel), 21 x XR (6 mit Kundenadresse; Dateien 10 x XML, 10 x ALL, 1 x leer; 303439 Manuell J).
--   T679ERS für 30 und 70 vorhanden, SHC_XR_3.0 gültig, keine Trigger. Mapping passt.
-- -------------------------------------------------------------------------------------
select '1 T679ERK' bereich, to_char(r.manr) betrieb, r.art
      ,'Druck ['       || r.druck          || '] Drucker [' || r.drucker     ||
       '] Gutsch ['    || r.gutsch         || '] XML ['     || r.xml_version ||
       '] Dateien ['   || r.ausgabedateien || '] Sammel ['  || r.sammelmail  ||
       '] Manuell ['   || r.mversand       || '] Zentral [' || r.zentral     || ']' werte
      ,case when lower(r.mail) like 'rechnungsversand@%' then 'eigene Adresse'
            when trim(r.mail) is null then 'ohne Mail' else 'Kundenadresse' end mail
      ,count(*) anzahl, min(r.kdnr) bsp_kunde
  from t679erk r
 group by r.manr, r.art
      ,'Druck ['       || r.druck          || '] Drucker [' || r.drucker     ||
       '] Gutsch ['    || r.gutsch         || '] XML ['     || r.xml_version ||
       '] Dateien ['   || r.ausgabedateien || '] Sammel ['  || r.sammelmail  ||
       '] Manuell ['   || r.mversand       || '] Zentral [' || r.zentral     || ']'
      ,case when lower(r.mail) like 'rechnungsversand@%' then 'eigene Adresse'
            when trim(r.mail) is null then 'ohne Mail' else 'Kundenadresse' end
union all
select '2 T679ERS', to_char(s.manr), null
      ,'Von [' || s.mailvon || '] Betreff [' || s.betreff || '] XR-Datei [' || s.xrechnungfname ||
       '] XR-Druck [' || s.xrechnungdruck || '] XR-Drucker [' || s.druckerxrechnung || ']'
      ,case when trim(s.mtext) is null then 'Mailtext fehlt' else 'Mailtext vorhanden' end
      ,1, null
  from t679ers s
union all
select '3 XML-Version', null, v.art
      ,'Version [' || v.version || '] Bezeichnung [' || v.bezeichnung || ']', null, 1, null
  from vshc679k_xml_version v
 where v.art = 'XR'
union all
select '4 Trigger', null, null, g.trigger_name || ' / ' || g.status || ' / ' || g.triggering_event, null, 1, null
  from user_triggers g
 where g.table_name = 'T679ERK'
 order by 1, 2, 3, 6 desc;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle; Importdatei (alle Zellen Text) A2:K5303 per Strg+V ins Grid
-- -------------------------------------------------------------------------------------
create table tmp_t679erk_20261231 (
   manr            number(6)
  ,kdnr            varchar2(8)
  ,name            varchar2(100)
  ,art             varchar2(2)
  ,mail            varchar2(500)
  ,druck           varchar2(1)
  ,drucker         varchar2(30)
  ,gutsch          varchar2(1)
  ,xml_version     varchar2(25)
  ,ausgabedateien  varchar2(3)
  ,sammelmail      varchar2(1)
);

select t.*, t.rowid from tmp_t679erk_20261231 t;

-- Kontrolle nach dem Einfügen und Commit (2026-12-28 wie erwartet). Erwartet:
--   30 M  :    2 /    2 /    2 eigene 0    / Druck J 0    / Gutsch J 1    / Drucker 0    / XML 0
--   30 XR : 2852 / 2852 / 2852 eigene 2852 / Druck J 2852 / Gutsch J 2852 / Drucker 2852 / XML 2852
--   70 XR : 2448 / 2448 / 2448 eigene 2448 / Druck J 2448 / Gutsch J 2448 / Drucker 2448 / XML 2448
select x.manr, x.art, count(*) zeilen, count(distinct x.kdnr) kunden, count(x.mail) mail
      ,sum(case when x.mail = decode(x.manr, 30, 'rechnungsversand@b-schmitt.de'
                                           , 70, 'rechnungsversand@megahertzcom.de') then 1 else 0 end) eigene_adresse
      ,sum(case when x.druck  = 'J' then 1 else 0 end) druck_j
      ,sum(case when x.gutsch = 'J' then 1 else 0 end) gutsch_j
      ,sum(case when x.drucker = 'BS1' then 1 else 0 end) drucker_bs1
      ,sum(case when x.xml_version = 'SHC_XR_3.0' and x.ausgabedateien = 'XML' then 1 else 0 end) xr30_nur_xml
  from tmp_t679erk_20261231 x
 group by x.manr, x.art
 order by x.manr, x.art;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Passen die Kunden, und sind ihre Stammdaten reif für eine XRechnung? (nur lesend)
--   Soll 0: NICHT_IN_SHCWARE. NAME_ABWEICHEND und INAKTIV ansehen (3b).
--   LEITWEG_LEER: XRechnung verlangt immer eine Käuferreferenz (BT-10, Regel BR-DE-15); SHCWare füllt sie aus
--   T056AD.LEITWEGID, Platzhalter ist '.'.
--   PLZ/Ort des Käufers sind ebenfalls Pflicht. Land leer = Land aus dem Betriebsstamm.
--   Ergebnis 2026-12-28: alle Kunden vorhanden, Leitweg-ID bei allen XR-Kunden gefüllt (30: 2805 x '.', 70: 2431 x '.'), nur 1 x
--   leer bei einem M-Kunden (unkritisch); Land überall ok. Einzelfälle (3b): inaktiv 2/7, Name abweichend 3/0, PLZ leer 1/3, Ort leer 1/1.
-- -------------------------------------------------------------------------------------
select x.manr, x.art, count(*) zeilen
      ,sum(case when t.adrn is null then 1 else 0 end) nicht_in_shcware
      ,sum(case when t.fr3 = 1 then 1 else 0 end) inaktiv
      ,sum(case when upper(trim(t.name)) <> upper(trim(x.name)) then 1 else 0 end) name_abweichend
      ,sum(case when t.adrn is not null and trim(t.leitwegid) is null then 1 else 0 end) leitweg_leer
      ,sum(case when trim(t.leitwegid) = '.' then 1 else 0 end) leitweg_punkt
      ,sum(case when t.adrn is not null and trim(t.plz) is null then 1 else 0 end) plz_leer
      ,sum(case when t.adrn is not null and trim(t.ort) is null then 1 else 0 end) ort_leer
      ,sum(case when t.adrn is not null and trim(t.land) is null then 1 else 0 end) land_leer
      ,sum(case when trim(t.land) is not null
                 and not exists (select 1 from t065sch s
                                  where s.sart = 'LS' and trim(s.schl) = trim(t.land)) then 1 else 0 end) land_unbekannt
  from tmp_t679erk_20261231 x
  left join t056ad t on t.manr = x.manr and t.sart = 'K' and t.adrn = x.kdnr
 group by x.manr, x.art
 order by x.manr, x.art;

-- 3b) Auffällige Kunden einzeln
--     Ergebnis 2026-12-28 (16 Zeilen): 9 inaktiv, 3 Namen nur andere Schreibweise/Sonderzeichen -> kein falscher Kunde.
--     Fehlende Stammdaten pflegt der Vertrieb, nicht Teil des Imports (Benutzer 2026-12-31): PLZ/Ort 30/367432, 70/300940; PLZ 70/300372, 70/302276 (Malta, Land steht auf D).
select x.manr, x.kdnr, x.name name_excel, t.name name_shcware, t.fr3, t.plz, t.ort, t.land
      ,case when t.adrn is null then 'nicht in SHCWare'
            when upper(trim(t.name)) <> upper(trim(x.name)) then 'Name abweichend'
            when t.fr3 = 1 then 'inaktiv'
            else 'PLZ/Ort leer' end grund
  from tmp_t679erk_20261231 x
  left join t056ad t on t.manr = x.manr and t.sart = 'K' and t.adrn = x.kdnr
 where t.adrn is null
    or upper(trim(t.name)) <> upper(trim(x.name))
    or t.fr3 = 1
    or trim(t.plz) is null
    or trim(t.ort) is null
 order by 9, 1, 2;


-- -------------------------------------------------------------------------------------
-- Schritt 4: Vorschau (nur lesend) -> am 31.12. als Schritt 5 wiederholen
-- -------------------------------------------------------------------------------------
--   Erwartung aus Schritt 1 (NEU / VORHANDEN): 30/M 0/2, 30/XR 2770/82 (SAMMEL_NEU 3), 70/XR 2427/21 (MAIL_NEU 6, DATEIEN_NEU 11);
--   4b: 3 Zeilen in Betrieb 30, 14 in Betrieb 70; 4c: 120 x 30/M mit EXCEL_ART XR und 1 x 70/M (30267)
--   Ergebnis 4a 2026-12-28: wie erwartet, nur 30/XR 2771/81 statt 2770/82 -> ein vorhandener XR-Eintrag in Betrieb 30 steht nicht
--   als XR in der Excel (30/142083, siehe 4c).
--   Ergebnis 4c 2026-12-28 (122 Zeilen): 30/142083 (XR an eigene Adresse, fehlt in der Excel, bleibt unverändert); 120 x M -> XR in
--   Betrieb 30, davon 116 x INVOIC = bisherige Mailadresse, 4 x anders (324333, 325092, 351733, 363246), nirgends leer -> beim
--   Löschen (7b) bleibt jeder Kunde mit Rechnungsmail im Stamm; 70/30267 (M ohne Mail) hat keinen Kunden in Betrieb 70, Altlast.
-- 4a) Was macht der Import? NEU + VORHANDEN = Zeilen; die *_NEU-Spalten zählen geänderte Felder vorhandener Einträge
select x.manr, x.art, count(*) zeilen
      ,sum(case when r.kdnr is null     then 1 else 0 end) neu
      ,sum(case when r.kdnr is not null then 1 else 0 end) vorhanden
      ,sum(case when r.kdnr is not null and x.mail           <> nvl(trim(r.mail), '#')           then 1 else 0 end) mail_neu
      ,sum(case when r.kdnr is not null and x.druck          <> nvl(trim(r.druck), '#')          then 1 else 0 end) druck_neu
      ,sum(case when r.kdnr is not null and x.drucker        <> nvl(trim(r.drucker), '#')        then 1 else 0 end) drucker_neu
      ,sum(case when r.kdnr is not null and x.gutsch         <> nvl(trim(r.gutsch), '#')         then 1 else 0 end) gutsch_neu
      ,sum(case when r.kdnr is not null and x.xml_version    <> nvl(trim(r.xml_version), '#')    then 1 else 0 end) xml_neu
      ,sum(case when r.kdnr is not null and x.ausgabedateien <> nvl(trim(r.ausgabedateien), '#') then 1 else 0 end) dateien_neu
      ,sum(case when r.kdnr is not null and x.sammelmail     <> nvl(trim(r.sammelmail), '#')     then 1 else 0 end) sammel_neu
  from tmp_t679erk_20261231 x
  left join t679erk r on r.manr = x.manr and r.kdnr = x.kdnr and r.art = x.art
 group by x.manr, x.art
 order by x.manr, x.art;

-- 4b) Vorhandene Einträge, die sich ändern (alt -> neu). Wichtig: Wo wird eine Kundenadresse durch die eigene ersetzt?
select x.manr, x.kdnr, x.name, x.art, r.mail mail_alt, x.mail mail_neu
      ,r.druck druck_alt, x.druck druck_neu, r.drucker drucker_alt, x.drucker drucker_neu
      ,r.gutsch gutsch_alt, x.gutsch gutsch_neu, r.xml_version xml_alt, x.xml_version xml_neu
      ,r.ausgabedateien dateien_alt, x.ausgabedateien dateien_neu, r.sammelmail sammel_alt, x.sammelmail sammel_neu
  from tmp_t679erk_20261231 x
  join t679erk r on r.manr = x.manr and r.kdnr = x.kdnr and r.art = x.art
 where x.mail           <> nvl(trim(r.mail), '#')
    or x.druck          <> nvl(trim(r.druck), '#')
    or x.drucker        <> nvl(trim(r.drucker), '#')
    or x.gutsch         <> nvl(trim(r.gutsch), '#')
    or x.xml_version    <> nvl(trim(r.xml_version), '#')
    or x.ausgabedateien <> nvl(trim(r.ausgabedateien), '#')
    or x.sammelmail     <> nvl(trim(r.sammelmail), '#')
 order by x.manr, x.kdnr;

-- 4c) Einträge in SHCWare, die nicht (mit dieser Art) in der Excel stehen. EXCEL_ART gefüllt = Kunde hätte nach dem Import
--     zwei Versandarten (z.B. M und XR) -> klären, ob die alte weg soll.
--     INVOIC/VERGLEICH: Steht die bisherige Mailadresse auch als Rechnungsmail im Kundenstamm (geht sie beim Löschen verloren)?
select r.manr, r.kdnr, t.name, r.art, x.art excel_art, r.mail mail_bisher, k.invoic
      ,case when k.invoic is null then 'INVOIC fehlt'
            when lower(k.invoic) = lower(trim(r.mail)) then 'gleich' else 'anders' end vergleich
  from t679erk r
  left join t056ad t on t.manr = r.manr and t.sart = 'K' and t.adrn = r.kdnr
  left join tmp_t679erk_20261231 x on x.manr = r.manr and x.kdnr = r.kdnr
  left join (select w.manr, w.adrn, max(trim(w.nr)) invoic
               from t042wkom w
              where w.manr in (30, 70) and w.sart = 'K' and w.persnr = 0 and upper(w.art) = 'INVOIC'
              group by w.manr, w.adrn) k on k.manr = r.manr and k.adrn = r.kdnr
 where r.manr in (30, 70)
   and not exists (select 1 from tmp_t679erk_20261231 y
                    where y.manr = r.manr and y.kdnr = r.kdnr and y.art = r.art)
 order by r.manr, r.art desc, 8, r.kdnr;

-- 4d) Kunden mit Rechnungen in 2026, die auch nach dem Import keinen Eintrag haben (zusammengefasst, einzeln > 10.000 Zeilen)
--     Ergebnis 2026-12-28: keiner davon hat eine Rechnungsmail INVOIC -> die Excel enthält alle Kunden mit INVOIC.
--     Ohne INVOIC: 30 mit USt-ID 458 Kunden (170 seit Oktober, 8,0 Mio.), 30 ohne USt-ID 9.662 (5,2 Mio.), 70 ohne USt-ID 9.
with u as (
  select s.manr, s.kdnr, max(s.reda) letzte_rechnung, sum(s.vkwert) umsatz
    from t096stat s
   where s.manr in (30, 70) and s.sart = 'V' and s.reda >= date '2026-01-01'
   group by s.manr, s.kdnr
), k as (
  select u.manr, u.kdnr, u.letzte_rechnung, u.umsatz
        ,case when exists (select 1 from t042wkom w
                            where w.manr = u.manr and w.sart = 'K' and w.adrn = u.kdnr
                              and w.persnr = 0 and upper(w.art) = 'INVOIC'
                              and trim(w.nr) is not null) then 'ja' else 'nein' end rechnungsmail
        ,case when length(trim(t.idnr)) > 1 then 'ja' else 'nein' end ust_id
    from u
    left join t056ad t on t.manr = u.manr and t.sart = 'K' and t.adrn = u.kdnr
   where not exists (select 1 from tmp_t679erk_20261231 x where x.manr = u.manr and x.kdnr = u.kdnr)
     and not exists (select 1 from t679erk r             where r.manr = u.manr and r.kdnr = u.kdnr)
)
select k.manr, k.rechnungsmail, k.ust_id, count(*) kunden
      ,sum(case when k.letzte_rechnung >= date '2026-10-01' then 1 else 0 end) davon_seit_oktober
      ,round(sum(k.umsatz)) umsatz_2026
      ,min(k.kdnr) bsp_von, max(k.kdnr) bsp_bis
  from k
 group by k.manr, k.rechnungsmail, k.ust_id
 order by k.manr, k.rechnungsmail, k.ust_id;

--     Entschieden (Benutzer 2026-12-28): Diese Kunden pflegt der Kunde nach und nach selbst, nicht Teil dieses Imports.

-- 4d2) Die Firmen (mit USt-ID) daraus als Liste für den Kunden (erwartet: 458 Zeilen, nach Umsatz sortiert)
with u as (
  select s.manr, s.kdnr, max(s.reda) letzte_rechnung, sum(s.vkwert) umsatz
    from t096stat s
   where s.manr in (30, 70) and s.sart = 'V' and s.reda >= date '2026-01-01'
   group by s.manr, s.kdnr
)
select u.manr, u.kdnr, t.name, t.plz, t.ort, t.land, t.idnr, u.letzte_rechnung, round(u.umsatz, 2) umsatz_2026
  from u
  join t056ad t on t.manr = u.manr and t.sart = 'K' and t.adrn = u.kdnr
 where length(trim(t.idnr)) > 1
   and not exists (select 1 from tmp_t679erk_20261231 x where x.manr = u.manr and x.kdnr = u.kdnr)
   and not exists (select 1 from t679erk r             where r.manr = u.manr and r.kdnr = u.kdnr)
 order by u.umsatz desc;


-- 4e) Wie wählt SHCWare die Versandart, wenn ein Kunde M und XR hat? (Quelltextstellen zu T679ERK)
select s.name, s.type, s.line, trim(s.text) text
  from user_source s
 where upper(s.text) like '%T679ERK%'
 order by s.name, s.type, s.line;
--   Ergebnis 2026-12-28: SHC_RAMAIL (ab Z. 1245) läuft in einer Schleife über die T679ERK-Einträge des Kunden und legt je Eintrag
--   eine Versandposition in T679ERP an (Z. 1345) -> M und XR führen sehr wahrscheinlich zu zwei Versandpositionen.
--   Zu prüfen (4f): Z. 5878 (Mailadresse ohne Filter auf ART), Z. 4021 fGetAbwMailadresse, SHC_FAKT.isLaufWechsel.

-- 4f) Quelltext dieser Stellen (erst Zeilen im Ergebnis abwarten und „Letzte Seite abrufen“, dann exportieren)
with q as (
  select /*+ materialize */ s.name, s.line, s.text
    from user_source s
   where (s.name in ('SHC_RAMAIL', 'SHC_FAKT') and s.type = 'PACKAGE BODY')
      or (s.name = 'SHC_ADD_RECHNUNGSNUMMER' and s.type = 'PROCEDURE')
), f as (
  select q.line
    from q
   where q.name = 'SHC_RAMAIL' and upper(q.text) like '%FUNCTION%FGETABWMAILADRESSE%'
)
select q.name, q.line, rtrim(q.text, chr(10) || chr(13) || ' ') text
  from q
 where (q.name = 'SHC_RAMAIL'
        and (   q.line between  280 and  315
             or q.line between 1225 and 1365
             or q.line between 5860 and 5895
             or q.line between 6055 and 6080
             or q.line between 6200 and 6220
             or q.line between 6325 and 6345
             or exists (select 1 from f where q.line between f.line and f.line + 70)))
    or (q.name = 'SHC_FAKT' and (q.line between 515 and 545 or q.line between 8920 and 8965))
    or (q.name = 'SHC_ADD_RECHNUNGSNUMMER' and q.line <= 60)
 order by q.name, q.line;


--   Ergebnis 4f 2026-12-28 (BS):
--   - M und XR nebeneinander ist vorgesehen (SHC_RAMAIL Z. 1244): je Eintrag eine Versandposition, der Kunde bekommt also weiter die Mail.
--   - Update_Mail_Adresse (Z. 5867, Aufruf aus SHC679 „Mail-Adressen aktualisieren“) filtert nicht nach ART: bei Kunden mit M und XR
--     bekommen beide Positionen dieselbe Adresse -> bei den 120 Kunden nicht verwenden.
--   - fGetAbwMailadresse (Z. 3683): Rechnungsmail am Auftrag (T381ZUSA) bzw. R-MAIL der Lieferanschrift geht vor T679ERK.MAIL.
--   - SHC_FAKT.isLaufWechsel (Z. 8928): Kunde mit XR -> nur EINE Lieferung je Rechnung, also evtl. keine Sammelrechnungen mehr!
--   - Einträge des Musterkunden (T070BETR.DEFK) gelten für alle Kunden ohne eigenen Eintrag derselben Art.

-- 4g) Wie stark wirkt sich das aus? (Musterkunde in der Liste? Sammelrechnungen? XR an fremde Adressen? Aufruf von isLaufWechsel)
with li as (
  select l.manr, l.renr, l.kdnr, count(*) lieferungen
    from t082auli l
    join t084resu r on r.manr = l.manr and r.renr = l.renr
   where l.manr in (30, 70) and r.reda >= date '2026-01-01'
   group by l.manr, l.renr, l.kdnr
), k as (
  select x.manr, x.kdnr
        ,case when e.kdnr is null then 'kuenftig XR' else 'heute schon XR' end gruppe
    from tmp_t679erk_20261231 x
    left join t679erk e on e.manr = x.manr and e.kdnr = x.kdnr and e.art = 'XR'
   where x.art = 'XR'
), src as (
  select /*+ materialize */ s.name, s.line, s.text
    from user_source s
   where s.type = 'PACKAGE BODY' and s.name = 'SHC_FAKT'
), tr as (
  select src.line from src where upper(src.text) like '%ISLAUFWECHSEL%'
)
select '1 Musterkunde' bereich, b.manr betrieb
      ,'DEFK ' || b.defk || ' (Anzahl = Eintraege in Excel, Kunden = Eintraege in T679ERK)' info
      ,(select count(*) from tmp_t679erk_20261231 x where x.manr = b.manr and x.kdnr = to_char(b.defk)) anzahl
      ,(select count(*) from t679erk e              where e.manr = b.manr and e.kdnr = to_char(b.defk)) kunden
  from t070betr b
 where b.manr in (30, 70)
union all
select '2 Rechnungen 2026', li.manr
      ,k.gruppe || case when li.lieferungen > 1 then ': mehrere Lieferungen' else ': eine Lieferung' end
      ,count(*), count(distinct li.kdnr)
  from li
  join k on k.manr = li.manr and k.kdnr = li.kdnr
 group by li.manr, k.gruppe || case when li.lieferungen > 1 then ': mehrere Lieferungen' else ': eine Lieferung' end
union all
select '3 XR-Versand bisher', p.manr
      ,case when lower(p.mail) like 'rechnungsversand@%' then 'eigene Adresse'
            when trim(p.mail) is null then 'ohne Mail' else 'andere Adresse' end || ', Status ' || p.status
      ,count(*), count(distinct p.kdnr)
  from t679erp p
 where p.manr in (30, 70) and p.art = 'XR'
 group by p.manr
      ,case when lower(p.mail) like 'rechnungsversand@%' then 'eigene Adresse'
            when trim(p.mail) is null then 'ohne Mail' else 'andere Adresse' end || ', Status ' || p.status
union all
select '4 abweichende Mail', w.manr, 'R-MAIL an Lieferanschrift', count(*), count(distinct w.adrn)
  from t042wkom w
 where w.manr in (30, 70) and w.sart = 'AN' and upper(w.art) = 'R-MAIL' and trim(w.nr) is not null
 group by w.manr
union all
select '4 abweichende Mail', a.manr, 'Rechnungsmail am Auftrag', count(*), count(distinct a.kdnr)
  from t381zusa z
  join t081auk a on a.manr = z.manr and a.ainr = z.ainr
 where z.manr in (30, 70) and trim(z.rechnungsmail) is not null
 group by a.manr
union all
select '5 Quelltext', null, rtrim(src.text, chr(10) || chr(13) || ' '), src.line, null
  from src
 where exists (select 1 from tr where src.line between tr.line - 12 and tr.line + 8)
 order by 1, 2, 4;
--   Ergebnis 4g 2026-12-28: Musterkunde (100000) weder in der Excel noch in T679ERK. Sammelrechnungen unkritisch: von rund 9.200
--   Rechnungen 2026 an künftige XR-Kunden hatten nur 3 mehrere Lieferungen. Abweichende Mail: nur 1 Auftrag (T381ZUSA), keine R-MAIL.
--   Versendete XR bisher (Status 4): 30: 87 eigene / 172 andere Adresse, 70: 30 / 28 -> Zeitraum prüfen (4h).

-- 4h) Wann gingen XRechnungen zuletzt an andere Adressen, und steht bei diesen Kunden heute die eigene Adresse?
--   Ergebnis 2026-12-28: Umstellung auf die eigene Adresse nach und nach (30 seit 06.11., 70 seit 18.09.), letzter Versand an andere
--   Adressen am 08.12. (30) bzw. 07.12.2026 (70) -> alte Fälle, passt. Nebenbefund: 29 XR-Positionen mit Status 1 (gedruckt, nicht
--   versendet): 30: 15 (25.09.-16.11.), 70: 14 (07.10.-22.12.).
select p.manr, p.status
      ,case when lower(p.mail) like 'rechnungsversand@%' then 'eigene Adresse' else 'andere Adresse' end versand_an
      ,case when e.kdnr is null then 'kein XR-Eintrag'
            when lower(e.mail) like 'rechnungsversand@%' then 'eigene Adresse' else 'Kundenadresse' end eintrag_heute
      ,count(*) anzahl, count(distinct p.kdnr) kunden, min(p.fdatum) von, max(p.fdatum) bis
  from t679erp p
  left join t679erk e on e.manr = p.manr and e.kdnr = p.kdnr and e.art = 'XR'
 where p.manr in (30, 70) and p.art = 'XR' and p.status <> '9'
 group by p.manr, p.status
      ,case when lower(p.mail) like 'rechnungsversand@%' then 'eigene Adresse' else 'andere Adresse' end
      ,case when e.kdnr is null then 'kein XR-Eintrag'
            when lower(e.mail) like 'rechnungsversand@%' then 'eigene Adresse' else 'Kundenadresse' end
 order by 1, 3, 2, 4;

-- 4i) Nicht versendete XRechnungen (Status weder 4 noch 9) einzeln. ANDERS_VERSENDET > 0 = Rechnung ging über eine andere Position raus
select p.manr, p.renr, p.kdnr, t.name, p.status, p.fdatum fakturiert, p.ddatum gedruckt, p.vdatum versendet
      ,p.mail, p.mversand nur_manuell, p.lauf, l.status lauf_status
      ,case when p.xmlcontent is null then 'nein' else 'ja' end xml_da
      ,(select count(*) from t679erp v
         where v.manr = p.manr and v.renr = p.renr and v.status = '4') anders_versendet
      ,p.fnummer, substr(p.bemerkung, 1, 200) bemerkung
  from t679erp p
  left join t679erl l on l.lauf = p.lauf
  left join t056ad t on t.manr = p.manr and t.sart = 'K' and t.adrn = p.kdnr
 where p.manr in (30, 70) and p.art = 'XR' and p.status not in ('4', '9')
 order by p.manr, p.fdatum;
--   Ergebnis 2026-12-31: weiter 29, alle Status 1, ohne XML, nirgends anders versendet. 16 x Nur manueller Versand = J (14 x 30/363353,
--   70/302128, 70/303324); 1 x 30/28796 (25.09.); 2 x 70/303142 (11.11.); 1 x 70/302175 mit Fehler 3002 (Rechnungskopf nicht ermittelt);
--   9 x Betrieb 70 vom 22.12. (303618, 303324) ohne Fehlertext. Ursache siehe 4j.

-- 4j) Alle XRechnungen seit 01.12.: Was unterscheidet versendete von hängenden?
select p.manr, p.renr, p.kdnr, p.status, p.fdatum fakturiert, p.vdatum versendet, p.mversand nur_manuell
      ,case when p.xmlcontent  is null then 'nein' else 'ja' end xml_da
      ,case when p.filecontent is null then 'nein' else 'ja' end pdf_da
      ,p.xml_version, e.ausgabedateien, p.anzaufb, p.druckid, p.t390printgrp_printgrpid druckgruppe
      ,trim(t.leitwegid) leitwegid, trim(t.land) land, p.fnummer, substr(p.bemerkung, 1, 150) bemerkung
  from t679erp p
  left join t679erk e on e.manr = p.manr and e.kdnr = p.kdnr and e.art = p.art
  left join t056ad t on t.manr = p.manr and t.sart = 'K' and t.adrn = p.kdnr
 where p.manr in (30, 70) and p.art = 'XR' and p.fdatum >= date '2026-12-01'
 order by p.manr, p.fdatum;
--   Ergebnis 2026-12-31 (112 Zeilen): Betrieb 30: 74 versendet, davon 29 nachts um 23 Uhr, 6 gelöscht (Auftrag gesperrt), 0 hängen.
--   Betrieb 70: 21 versendet, ALLE tagsüber, keine einzige um 23 Uhr; 10 hängen (302175 mit Fehler 3002, 9 vom 22.12.).
--   303618 ging am 28.12. zweimal wieder raus -> Versand in 70 funktioniert, Einstellungen wie bei den versendeten. Die 9 wurden offenbar
--   nur nicht angestoßen; in Betrieb 30 holt der Nachtlauf solche Positionen um 23 Uhr nach, in Betrieb 70 anscheinend nicht -> 4k.

-- 4k) Welche Jobs versenden bzw. fakturieren nachts, und für welche Betriebe?
select 'Scheduler' art, j.job_name name, j.enabled aktiv, j.state status, j.repeat_interval wiederholung
      ,to_char(j.last_start_date at time zone 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') zuletzt
      ,to_char(j.next_run_date   at time zone 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') naechster
      ,substr(nvl(j.job_action, 'Programm ' || j.program_name), 1, 500) aufruf
  from user_scheduler_jobs j
 where upper(j.job_name || ' ' || j.job_action || ' ' || j.program_name) like '%RAMAIL%'
    or upper(j.job_name || ' ' || j.job_action || ' ' || j.program_name) like '%FAKT%'
    or upper(j.job_name || ' ' || j.job_action || ' ' || j.program_name) like '%679%'
    or to_char(j.last_start_date at time zone 'Europe/Berlin', 'HH24') in ('22', '23')
    or to_char(j.next_run_date   at time zone 'Europe/Berlin', 'HH24') in ('22', '23')
union all
select 'DBMS_JOB', to_char(d.job), case d.broken when 'Y' then 'FALSE' else 'TRUE' end, 'Fehler: ' || d.failures, d.interval
      ,to_char(d.last_date, 'DD.MM.YYYY HH24:MI'), to_char(d.next_date, 'DD.MM.YYYY HH24:MI'), substr(d.what, 1, 500)
  from user_jobs d
 where upper(d.what) like '%RAMAIL%' or upper(d.what) like '%FAKT%' or upper(d.what) like '%679%'
    or to_char(d.last_date, 'HH24') in ('22', '23') or to_char(d.next_date, 'HH24') in ('22', '23')
 order by 1, 2;
--   Ergebnis 2026-12-31: leer -> kein passender Oracle-Job im Schema BS, der Nachtlauf in Betrieb 30 wird anders gestartet.

-- 4l) Gab es in Betrieb 70 je einen Nachtversand, und gibt es dazu Stapeljobs in SHCWare (T380JSEL)?
select '1 Versand' bereich, p.manr betrieb
      ,'Art ' || p.art || case when to_char(p.vdatum, 'HH24') = '23' then ', 23 Uhr' else ', tagsueber' end info
      ,count(*) anzahl, min(p.vdatum) von, max(p.vdatum) bis
  from t679erp p
 where p.manr in (30, 70) and p.status = '4'
 group by p.manr, 'Art ' || p.art || case when to_char(p.vdatum, 'HH24') = '23' then ', 23 Uhr' else ', tagsueber' end
union all
select '2 Fakturierung um 23 Uhr', p.manr, 'Art ' || p.art, count(*), min(p.fdatum), max(p.fdatum)
  from t679erp p
 where p.manr in (30, 70) and to_char(p.fdatum, 'HH24') = '23'
 group by p.manr, 'Art ' || p.art
union all
select '3 Stapeljob', j.mand
      ,j.prog || ' / Job ' || j.jobnr || ' / ' || j.text || ' / Status ' || j.status || ' / Erfasser ' || j.sac || ' / zuletzt durch ' || j.versac
      ,1, j.erfdat, j.verarb
  from t380jsel j
 where j.verarb >= date '2026-12-21'
   and (to_char(j.verarb, 'HH24') in ('22', '23')
        or upper(j.prog || ' ' || j.text) like '%679%'
        or upper(j.prog || ' ' || j.text) like '%RAMAIL%'
        or upper(j.prog || ' ' || j.text) like '%FAKT%'
        or upper(j.prog || ' ' || j.text) like '%RECHNUNG%')
 order by 1, 2, 3;
--   Ergebnis 2026-12-31: Betrieb 70 hat noch nie nachts versendet (60 x XR, alle tagsüber). Stapeljobs in T380JSEL:
--     30 (ab 23:00): AB010 Job 6 Sofortfaktura / 7 Wochenfaktura, SEL679 Job 1 „Mailversand Mail“ und Job 2 „Mailversand Xrechnung“.
--     70 (ab 20:45): AB010 Job 9 Sofortfaktura / 10 Wochenfaktura, aber KEIN SEL679 -> XRechnungen dort im SHC679 von Hand versenden
--     oder einen SEL679-Job wie 30/Job 2 anlegen und in den Nachtlauf aufnehmen (Aufgabe des Kunden).

-- #####################################################################################
-- TEIL B: Import am 31.12.2026 (entschieden Benutzer 31.12.: VOR dem Nachtlauf um 23 Uhr)
-- #####################################################################################

-- -------------------------------------------------------------------------------------
-- Schritt 5: Startprüfung (nur lesend, fasst 4a-4c und 5b zusammen). Direkt vor Schritt 6 ausführen.
--   Erwartete Zeilen beim MERGE in Schritt 7 = Zeile 3 + Zeile 4; beim DELETE in 7b = Zeile 5.
--   Ergebnis 2026-12-31: 5302 / 0 / 5198 / 17 / 120 / 0 / 0 -> MERGE erwartet 5215 Zeilen, DELETE (7b) 120.
--   Zeile 7 > 0: zuerst diese Mail-Rechnungen im SHC679 versenden, dann Prüfung wiederholen.
-- -------------------------------------------------------------------------------------
with x as (
  select t.*
        ,case when exists (select 1 from tmp_t679erk_20261231 y
                            where y.manr = t.manr and y.kdnr = t.kdnr and y.art = 'M') then 1 else 0 end hat_m
    from tmp_t679erk_20261231 t
), wechsel as (
  select r.manr, r.kdnr
    from t679erk r
    join x on x.manr = r.manr and x.kdnr = r.kdnr and x.art = 'XR' and x.hat_m = 0
   where r.art = 'M'
), v as (
  select x.manr, x.kdnr, x.art
        ,case when r.kdnr is null then 1 else 0 end neu
        ,case when r.kdnr is not null
               and (x.mail           <> nvl(trim(r.mail), '#')
                 or x.druck          <> nvl(trim(r.druck), '#')
                 or x.drucker        <> nvl(trim(r.drucker), '#')
                 or x.gutsch         <> nvl(trim(r.gutsch), '#')
                 or x.xml_version    <> nvl(trim(r.xml_version), '#')
                 or x.ausgabedateien <> nvl(trim(r.ausgabedateien), '#')
                 or x.sammelmail     <> nvl(trim(r.sammelmail), '#')) then 1 else 0 end geaendert
    from x
    left join t679erk r on r.manr = x.manr and r.kdnr = x.kdnr and r.art = x.art
)
select 1 nr, 'Zeilen in der Hilfstabelle' pruefung, count(*) ist, '5302' erwartet, null hinweis from x
union all
select 2, 'Kunden, die es in SHCWare nicht gibt', count(*), '0', null from x
 where not exists (select 1 from t056ad k where k.manr = x.manr and k.sart = 'K' and k.adrn = x.kdnr)
union all
select 3, 'Neue Eintraege', nvl(sum(v.neu), 0), '5198', null from v
union all
select 4, 'Vorhandene Eintraege, die sich aendern', nvl(sum(v.geaendert), 0), 'hoechstens 20', null from v
union all
select 5, 'Mail-Eintraege, die geloescht werden', count(*), '120', null from wechsel
union all
select 6, 'Offene Mail-Rechnungen dieser Kunden', count(*), '1 (vom 09.10.)'
      ,min('Rechnung ' || p.renr || ', Kunde ' || p.kdnr) from t679erp p
 where p.art = 'M' and p.status not in ('4', '9')
   and exists (select 1 from wechsel w where w.manr = p.manr and w.kdnr = p.kdnr)
union all
select 7, 'davon heute fakturiert', count(*), '0', null from t679erp p
 where p.art = 'M' and p.status not in ('4', '9') and p.fdatum >= trunc(sysdate)
   and exists (select 1 from wechsel w where w.manr = p.manr and w.kdnr = p.kdnr)
 order by 1;


-- 5b) Offene Mail-Rechnungen der 120 Kunden, direkt vor 6 wiederholen. SHC_RAMAIL (Z. 4021) nimmt die Mailadresse beim Versand aus dem
--     AKTUELLEN T679ERK-Eintrag: Wird der M-Eintrag gelöscht, solange Rechnungen offen sind, fehlt ihnen der Empfänger.
--     Ergebnis 2026-12-31: 1 offen (Status 1, vom 09.10.2026, Altfall), 34 nachts und 2 tagsüber versendet, letzte Fakturierung 28.12.
select case when p.status <> '4' then 'OFFEN, Status ' || p.status
            when to_char(p.vdatum, 'HH24') = '23' then 'versendet nachts (23 Uhr)'
            else 'versendet tagsueber' end stand
      ,count(*) rechnungen, count(distinct p.kdnr) kunden
      ,min(p.fdatum) fakturiert_von, max(p.fdatum) fakturiert_bis, max(p.vdatum) zuletzt_versendet
  from t679erp p
 where p.manr = 30 and p.art = 'M' and p.status <> '9'
   and (p.status <> '4' or p.fdatum >= date '2026-12-01')
   and exists     (select 1 from tmp_t679erk_20261231 x where x.manr = p.manr and x.kdnr = p.kdnr and x.art = 'XR')
   and not exists (select 1 from tmp_t679erk_20261231 x where x.manr = p.manr and x.kdnr = p.kdnr and x.art = 'M')
 group by case when p.status <> '4' then 'OFFEN, Status ' || p.status
               when to_char(p.vdatum, 'HH24') = '23' then 'versendet nachts (23 Uhr)'
               else 'versendet tagsueber' end
 order by 1;

-- -------------------------------------------------------------------------------------
-- Schritt 6: Sicherung. Kontrolle: beide Zahlen gleich
-- -------------------------------------------------------------------------------------
create table t679erk_bak_20261231 as
select r.* from t679erk r
 where r.manr in (30, 70);

select (select count(*) from t679erk r where r.manr in (30, 70)) original
      ,(select count(*) from t679erk_bak_20261231)               sicherung
  from dual;


-- -------------------------------------------------------------------------------------
-- Schritt 7: Import (AutoCommit AUS). Erwartete Zeilenzahl = NEU aus 4a + Anzahl Zeilen aus 4b,
--   abzüglich NICHT_IN_SHCWARE aus Schritt 3.
--   Schreibt nur Kunden, die es in SHCWare gibt, und nur Einträge mit echter Änderung.
-- -------------------------------------------------------------------------------------
merge into t679erk r
using (select x.manr, x.kdnr, x.art, x.mail, x.druck, x.drucker, x.gutsch
             ,x.xml_version, x.ausgabedateien, x.sammelmail
         from tmp_t679erk_20261231 x
        where exists (select 1 from t056ad t
                       where t.manr = x.manr and t.sart = 'K' and t.adrn = x.kdnr)) q
   on (r.manr = q.manr and r.kdnr = q.kdnr and r.art = q.art)
 when matched then
      update set r.mail           = nvl(q.mail, r.mail)
                ,r.druck          = nvl(q.druck, r.druck)
                ,r.drucker        = nvl(q.drucker, r.drucker)
                ,r.gutsch         = nvl(q.gutsch, r.gutsch)
                ,r.xml_version    = nvl(q.xml_version, r.xml_version)
                ,r.ausgabedateien = nvl(q.ausgabedateien, r.ausgabedateien)
                ,r.sammelmail     = nvl(q.sammelmail, r.sammelmail)
       where q.mail           <> nvl(trim(r.mail), '#')
          or q.druck          <> nvl(trim(r.druck), '#')
          or q.drucker        <> nvl(trim(r.drucker), '#')
          or q.gutsch         <> nvl(trim(r.gutsch), '#')
          or q.xml_version    <> nvl(trim(r.xml_version), '#')
          or q.ausgabedateien <> nvl(trim(r.ausgabedateien), '#')
          or q.sammelmail     <> nvl(trim(r.sammelmail), '#')
 when not matched then
      insert (manr, kdnr, art, mail, druck, drucker, gutsch, xml_version, ausgabedateien, sammelmail)
      values (q.manr, q.kdnr, q.art, q.mail, q.druck, q.drucker, q.gutsch, q.xml_version, q.ausgabedateien, q.sammelmail);


-- 7b) Alte Mail-Einträge (M) der Kunden löschen, die laut Excel auf XR wechseln (entschieden Benutzer 2026-12-31).
--     Erwartet: 120. Gleiche Sitzung wie 7, noch vor dem commit. Vorher muss Schritt 5 Zeile 7 = 0 sein.
delete from t679erk r
 where r.manr in (30, 70) and r.art = 'M'
   and exists     (select 1 from tmp_t679erk_20261231 x where x.manr = r.manr and x.kdnr = r.kdnr and x.art = 'XR')
   and not exists (select 1 from tmp_t679erk_20261231 x where x.manr = r.manr and x.kdnr = r.kdnr and x.art = 'M')
   and exists     (select 1 from t679erk n where n.manr = r.manr and n.kdnr = r.kdnr and n.art = 'XR');


-- -------------------------------------------------------------------------------------
-- Schritt 8: Kontrolle in derselben Sitzung. Erwartet: ZEILEN = GLEICH (2 / 2852 / 2448, abzüglich nicht in SHCWare
--   vorhandener Kunden aus Schritt 3), FREMD_GEAENDERT = 120 (die in 7b gelöschten Mail-Einträge) -> commit; sonst rollback;
--   FREMD_GEAENDERT = Einträge außerhalb der Excel, die sich gegenüber der Sicherung geändert haben (beide Betriebe).
-- -------------------------------------------------------------------------------------
select x.manr, x.art, count(*) zeilen
      ,sum(case when r.kdnr is not null
                 and (x.mail           is null or x.mail           = r.mail)
                 and (x.druck          is null or x.druck          = r.druck)
                 and (x.drucker        is null or x.drucker        = r.drucker)
                 and (x.gutsch         is null or x.gutsch         = r.gutsch)
                 and (x.xml_version    is null or x.xml_version    = r.xml_version)
                 and (x.ausgabedateien is null or x.ausgabedateien = r.ausgabedateien)
                 and (x.sammelmail     is null or x.sammelmail     = r.sammelmail) then 1 else 0 end) gleich
      ,sum(case when r.kdnr is null then 1 else 0 end) fehlt
      ,(select count(*)
          from (select b.* from t679erk_bak_20261231 b
                 where not exists (select 1 from tmp_t679erk_20261231 y
                                    where y.manr = b.manr and y.kdnr = b.kdnr and y.art = b.art)
                minus
                select c.* from t679erk c where c.manr in (30, 70))) fremd_geaendert
  from tmp_t679erk_20261231 x
  left join t679erk r on r.manr = x.manr and r.kdnr = x.kdnr and r.art = x.art
 group by x.manr, x.art
 order by x.manr, x.art;

-- commit;
-- rollback;


-- -------------------------------------------------------------------------------------
-- Schritt 9: Endkontrolle in einem NEUEN SQL-Fenster (eigene Sitzung = sieht nur bestätigte Daten): Schritt 8 wiederholen.
--   Danach im SHC679K je Betrieb einen neuen und einen geänderten Kunden ansehen und mit dem Kunden eine Testrechnung
--   (XR) erzeugen und prüfen. Später löschen: TMP_T679ERK_20261231, nach einigen Wochen T679ERK_BAK_20261231.
-- -------------------------------------------------------------------------------------


-- -------------------------------------------------------------------------------------
-- RÜCKWEG (nur falls nach dem COMMIT etwas nicht stimmt; verwirft auch alles, was danach im SHC679K gepflegt wurde)
--   Kontrolle: Zeilenzahl des INSERT = Sicherung aus Schritt 6, dann commit;
-- -------------------------------------------------------------------------------------
-- delete from t679erk r where r.manr in (30, 70);
-- insert into t679erk select b.* from t679erk_bak_20261231 b;
