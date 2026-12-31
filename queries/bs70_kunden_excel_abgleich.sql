-- =====================================================================================
-- Zweck   : Kundenstamm Betrieb 70 aus der Excel „Master_MHC“ pflegen (Mail Ansprechpartner,
--           E-Rechnungs-Adresse, Leitweg-ID, USt-ID, Steuernummer, ZUGFeRD, Kreditorennummer)
-- Mandant : BS, NUR MANR = 70 (MEGAHERTZCOM, „MHC“). Im Schema BS liegt auch Betrieb 30, dort sind
--           dieselben Kundennummern an ANDERE Kunden vergeben -> MANR = 70 nie weglassen!
-- Status  : abgeschlossen 2026-12-22, Schritte 1-11 inkl. 9a/9b ausgeführt und bestätigt (Endkontrolle Schritt 11).
--           Rest: Testrechnung (E-Rechnung), Hilfstabelle TMP_KD_MHC_20261222 und Sicherungen *_BAK_20261222 später löschen.
--
-- ACHTUNG : Ändert Produktivdaten! Schritt für Schritt, AutoCommit in PL/SQL Developer AUS.
-- Excel   : 2.766 Kunden; nur 723 Zeilen haben markierte Änderungen, aber auch unmarkierte Werte
--           fehlen teilweise in SHCWare -> gegen die DB vergleichen, nicht nur Markiertes übernehmen.
-- Regeln  : '.' in der Excel ist ein echter Wert und wird so übernommen (Benutzer 2026-12-22).
--           Vorschau: Fälle, in denen '.' einen gefüllten SHCWare-Wert ersetzen würde, einzeln vorlegen.
--           Eigene Adresse rechnungsversand@megahertzcom.de als E-Rechnungs-Adresse (21 Kunden) ist
--           gewollt und wird übernommen (Benutzer 2026-12-22).
--           2. Fassung der Excel (2026-12-22): 24 kaputte Mailadressen und 2 Zellen mit doppelter USt-ID
--           vom Benutzer korrigiert. Fragliche Restwerte (ADRN 300319, 301021, 301120, 302389)
--           bleiben laut Benutzer wie in der Excel.
-- Ziele   : (Benutzer 2026-12-22) E-Mail Ansprechpartner -> T042WKOM ART 'email1', E-Rechnung-Adresse -> T042WKOM
--           ART 'INVOIC', jeweils PERSNR 0 und KommKz TELKZ = 'E'; Kreditorennummer -> T056AD.KULI;
--           Leitweg-ID/USt-ID/Steuernummer -> T056AD.LEITWEGID/IDNR/REFNR; Zugferd -> T337INFP INFOKZ 'ZUG'.
--           Vorhandene Steuernummern (REFNR, außer '.') NIE ersetzen, führende Nullen behalten, Land Deutschland
--           = 'D' statt 'DE' (Benutzer 2026-12-22) -> Schritt 7 bereinigt die Hilfstabelle entsprechend.
-- Entschieden: leere Excel-Zellen (Mail, Kreditor) lassen den SHCWare-Wert unverändert; 'E-MAIL' (422) bleibt stehen;
--           Länderkürzel siehe 9b und
--           queries/bs_laenderstamm_pruefen.sql.
-- KORREKTUR 2026-12-23: 9a (Punkt bei USt-ID leeren) widerspricht der Regel des Benutzers, '.' gilt auch für die USt-ID.
--           9a künftig weglassen. In Betrieb 70 fehlen dadurch 1.521 Punkte in IDNR (Nachtrag: Schritt 12, beauftragt 2026-12-23).
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand (Kunden, T056AD-Felder, Mail-Arten, Zusatzinfos, E-Rechnung)
-- -------------------------------------------------------------------------------------
with k as (
  select a.manr, a.adrn, a.fr3, trim(a.idnr) idnr, trim(a.refnr) refnr,
         trim(a.leitwegid) leitwegid, trim(a.kuli) kuli
    from t056ad a
   where a.manr = 70 and a.sart = 'K'
), f as (
            select manr, adrn, 'IDNR'      feld, idnr      wert from k
  union all select manr, adrn, 'REFNR'     feld, refnr     wert from k
  union all select manr, adrn, 'LEITWEGID' feld, leitwegid wert from k
  union all select manr, adrn, 'KULI'      feld, kuli      wert from k
), e as (
  select manr, '1 Kunden' bereich,
         case when fr3 = 1 then 'inaktiv' else 'aktiv' end merkmal,
         count(*) anzahl, min(adrn) bsp_von, max(adrn) bsp_bis
    from k
   group by manr, case when fr3 = 1 then 'inaktiv' else 'aktiv' end
  union all
  select manr, '2 T056AD',
         feld || case when wert is null then ': leer' when wert = '.' then ': Punkt' else ': gefuellt' end,
         count(*), min(wert), max(wert)
    from f
   group by manr,
         feld || case when wert is null then ': leer' when wert = '.' then ': Punkt' else ': gefuellt' end
  union all
  select w.manr, '3 T042WKOM Mail',
         w.art || ' / Folge ' || w.folge || ' / Kz ' || w.telkz
               || case when w.persnr = 0 then ' / Kunde' else ' / Ansprechpartner' end,
         count(*), min(w.nr), max(w.nr)
    from t042wkom w
   where w.manr = 70 and w.sart = 'K' and w.nr like '%@%'
   group by w.manr,
         w.art || ' / Folge ' || w.folge || ' / Kz ' || w.telkz
               || case when w.persnr = 0 then ' / Kunde' else ' / Ansprechpartner' end
  union all
  select u.manr, '4 T337INFP', u.infokz || ' = ' || i.label,
         count(*), substr(min(u.inhalt1), 1, 60), substr(max(u.inhalt1), 1, 60)
    from t337infp u
    left join t335info i on i.sart = u.sart and i.infokz = u.infokz
   where u.manr = 70 and u.sart = 'KND' and u.sart56 = 'K'
   group by u.manr, u.infokz || ' = ' || i.label
  union all
  select r.manr, '5 T679ERK', 'Art ' || r.art,
         count(*), substr(min(r.mail), 1, 60), substr(max(r.mail), 1, 60)
    from t679erk r
   where r.manr = 70
   group by r.manr, 'Art ' || r.art
)
select user schema_name, e.*
  from e
 order by e.bereich, e.manr, e.merkmal;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle; Importdatei (alle Zellen Text) A2:L2767 per Strg+V ins Grid
--   MARKIERT = Felder mit Kommentar „Vorher: …“ in der Excel, ROT = 'J' = nur über ADNR zugeordnet
-- -------------------------------------------------------------------------------------
create table tmp_kd_mhc_20261222 (
   adrn       varchar2(8)
  ,name       varchar2(100)
  ,land       varchar2(5)
  ,mail_asp   varchar2(100)
  ,mail_rech  varchar2(100)
  ,leitwegid  varchar2(30)
  ,idnr       varchar2(40)
  ,refnr      varchar2(26)
  ,zugferd    varchar2(1)
  ,kreditor   varchar2(20)
  ,markiert   varchar2(100)
  ,rot        varchar2(1)
);

select t.*, t.rowid from tmp_kd_mhc_20261222 t;

-- Kontrolle: 2766 / 2766 / 2431 / 2447 / 140 / 723 / 170
select count(*) zeilen, count(distinct x.adrn) versch_adrn
      ,count(x.mail_asp) mail_asp, count(x.mail_rech) mail_rech
      ,count(x.kreditor) kreditor, count(x.markiert) markiert
      ,sum(case when x.rot = 'J' then 1 else 0 end) rot
      ,sum(case when t.adrn is null then 1 else 0 end) nicht_in_shcware
      ,sum(case when upper(trim(t.name)) <> upper(trim(x.name)) then 1 else 0 end) name_abweichend
  from tmp_kd_mhc_20261222 x
  left join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Unter welcher Mail-Art stehen die Excel-Adressen heute? (nur lesend, nicht ausgeführt, nicht gebraucht)
-- -------------------------------------------------------------------------------------
with x as (
  select trim(t.adrn) adrn, lower(trim(t.mail_asp)) asp, lower(trim(t.mail_rech)) rech, t.idnr
    from tmp_kd_mhc_20261222 t
), q as (
  select trim(w.adrn) adrn
        ,case when w.persnr = 0 then 'Kunde / ' else 'Ansprechpartner / ' end || w.art quelle
        ,lower(trim(w.nr)) mail
    from t042wkom w
   where w.manr = 70 and w.sart = 'K' and w.nr like '%@%'
  union all
  select trim(r.kdnr), 'T679ERK / ' || r.art, lower(trim(r.mail))
    from t679erk r
   where r.manr = 70 and r.mail like '%@%'
)
select '1 je Quelle' block, q.quelle, count(*) eintraege, count(distinct q.adrn) kunden
      ,sum(case when q.mail = x.asp  then 1 else 0 end) gleich_mail_asp
      ,sum(case when q.mail = x.rech then 1 else 0 end) gleich_mail_rech
      ,sum(case when q.mail = x.asp or q.mail = x.rech then 0 else 1 end) weder_noch
  from q
  join x on x.adrn = q.adrn
 group by q.quelle
union all
select '2 Excel', 'MAIL_ASP nirgends in SHCWare', count(*), count(*), null, null, null
  from x
 where x.asp is not null
   and not exists (select 1 from q where q.adrn = x.adrn and q.mail = x.asp)
union all
select '2 Excel', 'MAIL_RECH nirgends in SHCWare', count(*), count(*), null, null, null
  from x
 where x.rech is not null
   and not exists (select 1 from q where q.adrn = x.adrn and q.mail = x.rech)
union all
select '3 SHCWare', 'Kunden mit E-MAIL und email1 zugleich', count(*), count(*), null, null, null
  from x
 where exists (select 1 from q where q.adrn = x.adrn and q.quelle = 'Kunde / E-MAIL')
   and exists (select 1 from q where q.adrn = x.adrn and q.quelle = 'Kunde / email1')
union all
select '4 Import', 'alte Excel-Fassung (Soll 0)', count(*), count(*), null, null, null
  from x
 where x.idnr like '%,%'
 order by 1, 2;


-- -------------------------------------------------------------------------------------
-- Schritt 4: Vorschau je Feld (nur lesend; nach der Änderung wiederholen)
--   Ergebnis 2026-12-22 (neu / geändert): email1 1666/74, INVOIC 2438/3, LEITWEGID 2744/0 (2735 Punkte),
--   IDNR 2034/289 (1516 Punkte neu, 4 Punkt statt Wert), REFNR 2562/30 (2431/13), ZUG 2762/0, KULI 124/3,
--   LAND 2472/146; KommKz <> E: email1 1108, INVOIC 1. Rund 340 email1-Zeilen gibt es schon mit leerer NR
--   -> beim Schreiben UPDATE statt INSERT (sonst doppelte Einträge bzw. PK-Fehler).
-- -------------------------------------------------------------------------------------
with mail as (
  select w.adrn, upper(w.art) art, max(trim(w.nr)) nr
    from t042wkom w
   where w.manr = 70 and w.sart = 'K' and w.persnr = 0
     and upper(w.art) in ('EMAIL1', 'INVOIC')
   group by w.adrn, upper(w.art)
), v as (
  select x.adrn
        ,trim(x.mail_asp)  x_asp,  m1.nr             d_asp
        ,trim(x.mail_rech) x_rech, m2.nr             d_rech
        ,trim(x.leitwegid) x_leit, trim(t.leitwegid) d_leit
        ,trim(x.idnr)      x_idnr, trim(t.idnr)      d_idnr
        ,trim(x.refnr)     x_ref,  trim(t.refnr)     d_ref
        ,trim(x.zugferd)   x_zug,  trim(u.inhalt1)   d_zug
        ,trim(x.kreditor)  x_kuli, trim(t.kuli)      d_kuli
        ,trim(x.land)      x_land, trim(t.land)      d_land
    from tmp_kd_mhc_20261222 x
    join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn
    left join mail m1 on m1.adrn = t.adrn and m1.art = 'EMAIL1'
    left join mail m2 on m2.adrn = t.adrn and m2.art = 'INVOIC'
    left join t337infp u on u.manr = 70 and u.sart = 'KND' and u.sart56 = 'K'
                        and u.infokz = 'ZUG' and u.adrn = t.adrn
), w as (
            select '1 email1'    feld, x_asp  x, d_asp  d from v
  union all select '2 INVOIC'    feld, x_rech x, d_rech d from v
  union all select '3 LEITWEGID' feld, x_leit x, d_leit d from v
  union all select '4 IDNR'      feld, x_idnr x, d_idnr d from v
  union all select '5 REFNR'     feld, x_ref  x, d_ref  d from v
  union all select '6 ZUGFERD'   feld, x_zug  x, d_zug  d from v
  union all select '7 KULI'      feld, x_kuli x, d_kuli d from v
  union all select '8 LAND' feld, x_land x, d_land d from v
)
select w.feld
      ,sum(case when w.x is not null and w.d is null  then 1 else 0 end) neu
      ,sum(case when w.x = '.'       and w.d is null  then 1 else 0 end) davon_neu_punkt
      ,sum(case when w.x <> w.d                       then 1 else 0 end) geaendert
      ,sum(case when w.x = '.'       and w.d <> '.'   then 1 else 0 end) davon_punkt_statt_wert
      ,sum(case when w.x is null and w.d is not null  then 1 else 0 end) excel_leer_bleibt
      ,sum(case when w.x = w.d or (w.x is null and w.d is null) then 1 else 0 end) unveraendert
  from w
 group by w.feld
union all
select '9 KommKz <> E: ' || k.art || ' / Folge ' || k.folge
      ,0, 0, count(*), 0, 0, 0
  from t042wkom k
 where k.manr = 70 and k.sart = 'K' and k.persnr = 0
   and upper(k.art) in ('EMAIL1', 'INVOIC')
   and (k.telkz is null or k.telkz <> 'E')
 group by k.art, k.folge
 order by 1;


-- -------------------------------------------------------------------------------------
-- Schritt 5: Land alt -> neu, Kürzel im Länderstamm T065SCH (SART 'LS') vorhanden?
--   Ergebnis 2026-12-22: nur 4 echte Änderungen: leer -> DE 2.471, D -> DE 145, leer -> NL 1, DK -> DEK 1 (DEK fehlt im
--   Länderstamm, vermutlich Tippfehler). Alle übrigen Kürzel stehen schon so in SHCWare. Nicht im Länderstamm:
--   B, US, UK, LT, SL, HR, TU, FI, SE, I, EE (17 Kunden). 
--   Länderstamm (nur BETR 0): D und DE sind gleich hinterlegt (ISOCODE 'DEU', TEXT1 'GER', TEXT2 'DE'). TEXT2 ist überall
--   der zweistellige ISO-Code, ISOCODE nicht (DE/D 'DEU', A 'A'). OFFEN: welche Spalte nutzt die E-Rechnung? (5b)
--   Bereinigung möglich (nicht beauftragt): B->BE, US->USA, UK->GB, TU->TR, FI->FIN, SE->SW, I->IT, DK->DAN;
--   im Länderstamm fehlen LT, HR, EE und Slowenien (SL).
-- -------------------------------------------------------------------------------------
with ls as (
  select trim(s.schl) schl, max(trim(s.isocode)) isocode, max(trim(s.text4)) landname
    from t065sch s
   where s.sart = 'LS'
   group by trim(s.schl)
), v as (
  select trim(t.land) land_alt, trim(x.land) land_neu, x.adrn
    from tmp_kd_mhc_20261222 x
    join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn
)
select v.land_alt, v.land_neu
      ,case when v.land_alt = v.land_neu then 'gleich' else 'wird geaendert' end aenderung
      ,count(*) kunden
      ,case when l.schl is null then 'NEIN' else 'ja' end neu_im_laenderstamm
      ,l.isocode iso_neu, l.landname
      ,min(v.adrn) bsp_kunde
  from v
  left join ls l on l.schl = v.land_neu
 group by v.land_alt, v.land_neu
         ,case when v.land_alt = v.land_neu then 'gleich' else 'wird geaendert' end
         ,case when l.schl is null then 'NEIN' else 'ja' end, l.isocode, l.landname
 order by 3 desc, 4 desc;

-- 5a) Länderstamm ansehen (alle Einträge, je Betrieb)
select s.betr, s.schl, s.isocode, s.text1, s.text2, s.text3, s.text4
  from t065sch s
 where s.sart = 'LS'
 order by s.schl, s.betr;

-- 5b) Welche Spalte des Länderstamms nutzt die E-Rechnung, und was passiert mit '.' in USt-ID/Leitweg-ID? (Quelltext)
--   Ergebnis 2026-12-22: ZUGFeRD/XRechnung baut SHC_RAMAIL. Land über Shc_Utl_Isocodes.fGetIso_Country(... ALPHA_2),
--   USt-ID ungefiltert gelesen aus T653ZRAK.USTIDNR56, Leitweg-ID aus T056AD.LEITWEGID (BuyerReference). Details: 5c.
select s.name, s.type, s.line, trim(s.text) text
  from all_source s
 where s.owner = user
   and s.name in (select z.name from all_source z
                   where z.owner = user
                     and regexp_like(z.text, 'zugferd|xrechnung|countryid', 'i'))
   and (   regexp_like(s.text, 'isocode|countryid|idnr|leitweg', 'i')
        or (s.text like '%''LS''%' and regexp_like(s.text, 'sart|t065', 'i')))
 order by s.name, s.type, s.line;

-- 5c) Quelltext: Trigger der drei Tabellen (Liste siehe Schritt 8), Umwandlung des Landes, Ausgabe der USt-ID
--     Ergebnis 2026-12-22: siehe schema/NOTES.md (E-Rechnung/Trigger BS)
select s.type, s.name, s.line, rtrim(s.text, chr(10) || chr(13) || ' ') text
  from user_source s
 where (s.type = 'TRIGGER'
        and s.name in (select g.trigger_name from user_triggers g
                        where g.table_name in ('T056AD', 'T042WKOM', 'T337INFP')))
    or (s.type = 'PACKAGE BODY' and s.name = 'SHC_UTL_ISOCODES'
        and exists (select 1 from user_source z
                     where z.name = s.name and z.type = s.type
                       and regexp_like(z.text, 'function +fGetIso_Country', 'i')
                       and s.line between z.line - 5 and z.line + 120))
    or (s.type = 'PACKAGE BODY' and s.name = 'SHC_RAMAIL'
        and exists (select 1 from user_source z
                     where z.name = s.name and z.type = s.type
                       and regexp_like(z.text, 'STR_VA_Id|TaxRegistration', 'i')
                       and s.line between z.line - 8 and z.line + 8))
 order by s.type desc, s.name, s.line;


-- -------------------------------------------------------------------------------------
-- Schritt 6: Details alt -> neu, wo SHCWare schon einen Wert hat (ohne Land)
--   Ergebnis 2026-12-22 (405 Zeilen): IDNR 249 x nur Schreibweise, 36 anderer Wert, 4 Punkt statt Wert (alte Werte
--   ungültig, ok); REFNR 17 anderer Wert, 13 Punkt statt Wert; email1 74, INVOIC 3, KULI 3.
--   DB-Wert behalten (Benutzer 2026-12-22: alle vorhandenen Steuernummern, führende Nullen), u.a.:
--   - REFNR echte Steuernummer statt '.': 300291, 300359, 300435, 300456, 300488, 300534
--   - führende Nullen in Excel verloren: REFNR 302429, 302768, 302899, 303624; KULI 301101
-- -------------------------------------------------------------------------------------
with mail as (
  select w.adrn, upper(w.art) art, max(trim(w.nr)) nr
    from t042wkom w
   where w.manr = 70 and w.sart = 'K' and w.persnr = 0
     and upper(w.art) in ('EMAIL1', 'INVOIC')
   group by w.adrn, upper(w.art)
), v as (
  select x.adrn, t.name
        ,trim(x.mail_asp)  x_asp,  m1.nr         d_asp
        ,trim(x.mail_rech) x_rech, m2.nr         d_rech
        ,trim(x.idnr)      x_idnr, trim(t.idnr)  d_idnr
        ,trim(x.refnr)     x_ref,  trim(t.refnr) d_ref
        ,trim(x.kreditor)  x_kuli, trim(t.kuli)  d_kuli
    from tmp_kd_mhc_20261222 x
    join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn
    left join mail m1 on m1.adrn = t.adrn and m1.art = 'EMAIL1'
    left join mail m2 on m2.adrn = t.adrn and m2.art = 'INVOIC'
), w as (
            select '1 email1' feld, adrn, name, d_asp alt, x_asp neu
                  ,regexp_replace(lower(d_asp), '[[:space:]]', '')  alt_n
                  ,regexp_replace(lower(x_asp), '[[:space:]]', '')  neu_n from v
  union all select '2 INVOIC', adrn, name, d_rech, x_rech
                  ,regexp_replace(lower(d_rech), '[[:space:]]', '')
                  ,regexp_replace(lower(x_rech), '[[:space:]]', '') from v
  union all select '4 IDNR', adrn, name, d_idnr, x_idnr
                  ,regexp_replace(upper(d_idnr), '[^A-Z0-9]', '')
                  ,regexp_replace(upper(x_idnr), '[^A-Z0-9]', '') from v
  union all select '5 REFNR', adrn, name, d_ref, x_ref
                  ,regexp_replace(upper(d_ref), '[^A-Z0-9]', '')
                  ,regexp_replace(upper(x_ref), '[^A-Z0-9]', '') from v
  union all select '7 KULI', adrn, name, d_kuli, x_kuli
                  ,regexp_replace(upper(d_kuli), '[^A-Z0-9]', '')
                  ,regexp_replace(upper(x_kuli), '[^A-Z0-9]', '') from v
)
select w.feld
      ,case when w.neu is null    then '4 Excel leer, bleibt'
            when w.neu = '.'      then '1 Punkt ersetzt Wert'
            when w.alt_n = w.neu_n then '3 nur Schreibweise'
            else '2 anderer Wert' end art
      ,w.adrn, w.name, w.alt, w.neu
  from w
 where w.alt is not null
   and (w.neu is null or w.alt <> w.neu)
 order by 1, 2, 3;


-- -------------------------------------------------------------------------------------
-- Schritt 7: Hilfstabelle nach den Regeln des Benutzers anpassen (ausgeführt 2026-12-22, Kontrolle wie erwartet)
-- -------------------------------------------------------------------------------------
-- 1) Land: DE -> D (erwartet: 2639 Zeilen)
update tmp_kd_mhc_20261222 x
   set x.land = 'D'
 where trim(x.land) = 'DE';

-- 2) vorhandene Steuernummern behalten (erwartet: 28 Zeilen)
update tmp_kd_mhc_20261222 x
   set x.refnr = (select trim(t.refnr) from t056ad t
                   where t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn)
 where exists (select 1 from t056ad t
                where t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn
                  and trim(t.refnr) is not null
                  and trim(t.refnr) <> '.'
                  and trim(t.refnr) <> trim(x.refnr));

-- 3) Kreditorennummer mit führenden Nullen behalten (erwartet: 1 Zeile)
update tmp_kd_mhc_20261222 x
   set x.kreditor = (select trim(t.kuli) from t056ad t
                      where t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn)
 where x.adrn = '301101';

-- 4) DK behalten, DEK gibt es im Länderstamm nicht (erwartet: 1 Zeile)
update tmp_kd_mhc_20261222 x
   set x.land = 'DK'
 where x.adrn = '301154' and trim(x.land) = 'DEK';

commit;

-- Kontrolle: erwartet 2472 / 23 / 2562 / 2 / 2
select sum(case when trim(t.land)  is null and trim(x.land)  is not null then 1 else 0 end) land_neu
      ,sum(case when trim(t.land)  <> trim(x.land)                       then 1 else 0 end) land_geaendert
      ,sum(case when trim(t.refnr) is null and trim(x.refnr) is not null then 1 else 0 end) refnr_neu
      ,sum(case when trim(t.refnr) <> trim(x.refnr)                      then 1 else 0 end) refnr_geaendert
      ,sum(case when trim(t.kuli)  <> trim(x.kreditor)                   then 1 else 0 end) kuli_geaendert
  from tmp_kd_mhc_20261222 x
  join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn;


-- -------------------------------------------------------------------------------------
-- Schritt 8: Sicherung (angelegt 2026-12-22)
-- -------------------------------------------------------------------------------------
create table t056ad_bak_20261222 as
select t.* from t056ad t
 where t.manr = 70 and t.sart = 'K';

create table t042wkom_bak_20261222 as
select w.* from t042wkom w
 where w.manr = 70 and w.sart = 'K' and w.persnr = 0
   and upper(w.art) in ('EMAIL1', 'INVOIC');

create table t337infp_bak_20261222 as
select u.* from t337infp u
 where u.manr = 70 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'ZUG';

-- Kontrolle: T056AD 2768, T042WKOM 1118 (1.108 email1 + 10 INVOIC), T337INFP 5
select 'T056AD' tabelle, count(*) zeilen from t056ad_bak_20261222
union all select 'T042WKOM', count(*) from t042wkom_bak_20261222
union all select 'T337INFP', count(*) from t337infp_bak_20261222;

-- Trigger auf den drei Tabellen. Ergebnis 2026-12-22 (alle ENABLED):
--   T042WKOM: _LVS, _NULLTRIG, _ORAFLEX, _TELNR | T337INFP: _LVS
--   T056AD: _DATEV, _EOS_PROT_TRIGGER (u.a. LAND), _LVS, _MATCHCODE_TRIGGER, _NULLTRIG, _ORAFLEX, _PLZ_ORT_LISTE,
--           _PROT_TRIGGER, _T355VERT, UPD_WECO_T056AD -> Code vor dem Schreiben lesen (5c)
select g.table_name, g.trigger_name, g.status, g.triggering_event, g.trigger_type, g.description
  from user_triggers g
 where g.table_name in ('T056AD', 'T042WKOM', 'T337INFP')
 order by g.table_name, g.trigger_name;


-- -------------------------------------------------------------------------------------
-- Schritt 9: Kundenstamm T056AD schreiben (inkl. 9a/9b ausgeführt 2026-12-22, Kontrolle 2766 / alles 0)
--   Ein einziges UPDATE für alle Felder: Trigger (Protokoll, DATEV, LVS) laufen je Zeile nur einmal.
--   IDNR leer in der Hilfstabelle = Feld leeren (' '); leere Kreditorennummer = SHCWare-Wert behalten.
-- -------------------------------------------------------------------------------------
-- 9a) USt-ID: '.' leeren (erwartet: 1521 Zeilen)
update tmp_kd_mhc_20261222 x
   set x.idnr = null
 where trim(x.idnr) = '.';

-- 9b) Länderkürzel, die im Länderstamm fehlen, auf vorhandene umstellen (erwartet: 14 Zeilen)
update tmp_kd_mhc_20261222 x
   set x.land = decode(trim(x.land), 'B', 'BE', 'US', 'USA', 'UK', 'GB', 'TU', 'TR'
                                   , 'FI', 'FIN', 'SE', 'SW', 'I', 'IT', 'DK', 'DAN')
 where trim(x.land) in ('B', 'US', 'UK', 'TU', 'FI', 'SE', 'I', 'DK');

commit;

-- 9c) Änderung (AutoCommit AUS)
update t056ad t
   set (t.leitwegid, t.idnr, t.refnr, t.kuli, t.land) =
       (select nvl(trim(x.leitwegid), t.leitwegid)
              ,nvl(trim(x.idnr), ' ')
              ,case when trim(t.refnr) is null or trim(t.refnr) = '.'
                    then nvl(trim(x.refnr), t.refnr) else t.refnr end
              ,nvl(trim(x.kreditor), t.kuli)
              ,nvl(trim(x.land), t.land)
          from tmp_kd_mhc_20261222 x
         where x.adrn = t.adrn)
 where t.manr = 70 and t.sart = 'K'
   and exists (select 1 from tmp_kd_mhc_20261222 x
                where x.adrn = t.adrn
                  and (   nvl(trim(x.leitwegid), '#') <> nvl(trim(t.leitwegid), '#')
                       or nvl(trim(x.idnr), '#')      <> nvl(trim(t.idnr), '#')
                       or nvl(trim(x.refnr), '#')     <> nvl(trim(t.refnr), '#')
                       or nvl(trim(x.land), '#')      <> nvl(trim(t.land), '#')
                       or (trim(x.kreditor) is not null
                           and trim(x.kreditor) <> nvl(trim(t.kuli), '#'))));

-- 9d) Kontrolle: 2766, sonst alles 0 -> commit; sonst rollback;
select count(*) kunden
      ,sum(case when nvl(trim(x.leitwegid), '#') <> nvl(trim(t.leitwegid), '#') then 1 else 0 end) leitweg_abw
      ,sum(case when nvl(trim(x.idnr), '#')      <> nvl(trim(t.idnr), '#')      then 1 else 0 end) idnr_abw
      ,sum(case when nvl(trim(x.refnr), '#')     <> nvl(trim(t.refnr), '#')     then 1 else 0 end) refnr_abw
      ,sum(case when nvl(trim(x.land), '#')      <> nvl(trim(t.land), '#')      then 1 else 0 end) land_abw
      ,sum(case when trim(x.kreditor) <> nvl(trim(t.kuli), '#')                 then 1 else 0 end) kuli_abw
      ,sum(case when trim(b.refnr) <> '.' and trim(b.refnr) <> nvl(trim(t.refnr), '#') then 1 else 0 end) steuernr_ersetzt
  from tmp_kd_mhc_20261222 x
  join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn
  join t056ad_bak_20261222 b on b.manr = t.manr and b.sart = t.sart and b.adrn = t.adrn;


-- -------------------------------------------------------------------------------------
-- Schritt 10: Mailadressen (email1, INVOIC mit KommKz E) und ZUGFeRD schreiben (ausgeführt 2026-12-22)
-- -------------------------------------------------------------------------------------
-- 10a) Vorprüfung (erwartet: K / email1 / 6 / 1108 / 1108 und K / INVOIC / 13 / 10 / 10)
select w.kenn, w.art, w.folge, count(*) zeilen, count(distinct w.adrn) kunden
  from t042wkom w
 where w.manr = 70 and w.sart = 'K' and w.persnr = 0
   and upper(w.art) in ('EMAIL1', 'INVOIC')
 group by w.kenn, w.art, w.folge;

-- 10b) email1: vorhandene Einträge füllen/ändern, KommKz E
update t042wkom w
   set (w.nr, w.telkz) =
       (select trim(x.mail_asp), 'E' from tmp_kd_mhc_20261222 x where x.adrn = w.adrn)
 where w.manr = 70 and w.sart = 'K' and w.persnr = 0 and w.art = 'email1'
   and exists (select 1 from tmp_kd_mhc_20261222 x
                where x.adrn = w.adrn and trim(x.mail_asp) is not null
                  and (nvl(trim(w.nr), '#') <> trim(x.mail_asp) or nvl(w.telkz, '#') <> 'E'));

-- 10c) email1: neue Einträge (10b + 10c zusammen: 2431)
insert into t042wkom (manr, sart, adrn, persnr, kenn, art, nr, folge, telkz, telnr)
select 70, 'K', x.adrn, 0, 'K', 'email1', trim(x.mail_asp), 6, 'E', ' '
  from tmp_kd_mhc_20261222 x
 where trim(x.mail_asp) is not null
   and not exists (select 1 from t042wkom w
                    where w.manr = 70 and w.sart = 'K' and w.adrn = x.adrn
                      and w.persnr = 0 and w.art = 'email1');

-- 10d) INVOIC: vorhandene Einträge ändern, KommKz E (3 bis 4 Zeilen)
update t042wkom w
   set (w.nr, w.telkz) =
       (select trim(x.mail_rech), 'E' from tmp_kd_mhc_20261222 x where x.adrn = w.adrn)
 where w.manr = 70 and w.sart = 'K' and w.persnr = 0 and w.art = 'INVOIC'
   and exists (select 1 from tmp_kd_mhc_20261222 x
                where x.adrn = w.adrn and trim(x.mail_rech) is not null
                  and (nvl(trim(w.nr), '#') <> trim(x.mail_rech) or nvl(w.telkz, '#') <> 'E'));

-- 10e) INVOIC: neue Einträge (erwartet: 2438)
insert into t042wkom (manr, sart, adrn, persnr, kenn, art, nr, folge, telkz, telnr)
select 70, 'K', x.adrn, 0, 'K', 'INVOIC', trim(x.mail_rech), 13, 'E', ' '
  from tmp_kd_mhc_20261222 x
 where trim(x.mail_rech) is not null
   and not exists (select 1 from t042wkom w
                    where w.manr = 70 and w.sart = 'K' and w.adrn = x.adrn
                      and w.persnr = 0 and w.art = 'INVOIC');

-- 10f) KommKz E auch bei den übrigen Einträgen (10b + 10f zusammen rund 1108)
update t042wkom w
   set w.telkz = 'E'
 where w.manr = 70 and w.sart = 'K' and w.persnr = 0
   and w.art in ('email1', 'INVOIC')
   and nvl(w.telkz, '#') <> 'E';

-- 10g) ZUGFeRD-Kennzeichen (erwartet: 2762)
merge into t337infp u
using (select x.adrn, trim(x.zugferd) wert from tmp_kd_mhc_20261222 x
        where trim(x.zugferd) is not null) q
   on (u.sart = 'KND' and u.infokz = 'ZUG' and u.manr = 70 and u.sart56 = 'K' and u.adrn = q.adrn)
 when matched then
      update set u.inhalt1 = q.wert where nvl(trim(u.inhalt1), '#') <> q.wert
 when not matched then
      insert (sart, infokz, manr, sart56, adrn, inhalt1)
      values ('KND', 'ZUG', 70, 'K', q.adrn, q.wert);

-- 10h) Kontrolle: INVOIC 2447/2447, ZUG 2766/2766, email1 2431/2431, sonst 0 -> commit; sonst rollback;
with m as (
  select w.adrn, w.art, count(*) anz, max(trim(w.nr)) nr
        ,sum(case when w.telkz = 'E' then 0 else 1 end) ohne_e
    from t042wkom w
   where w.manr = 70 and w.sart = 'K' and w.persnr = 0 and w.art in ('email1', 'INVOIC')
   group by w.adrn, w.art
  union all
  select u.adrn, 'ZUG', count(*), max(trim(u.inhalt1)), 0
    from t337infp u
   where u.manr = 70 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'ZUG'
   group by u.adrn
), e as (
            select x.adrn, 'email1' art, trim(x.mail_asp) wert from tmp_kd_mhc_20261222 x
  union all select x.adrn, 'INVOIC', trim(x.mail_rech) from tmp_kd_mhc_20261222 x
  union all select x.adrn, 'ZUG',    trim(x.zugferd)   from tmp_kd_mhc_20261222 x
)
select e.art, count(e.wert) soll
      ,sum(case when e.wert = m.nr then 1 else 0 end) gleich
      ,sum(case when e.wert is not null and e.wert <> nvl(m.nr, '#') then 1 else 0 end) abweichend
      ,sum(case when m.anz > 1 then 1 else 0 end) doppelt
      ,sum(nvl(m.ohne_e, 0)) kommkz_fehlt
  from e
  left join m on m.adrn = e.adrn and m.art = e.art
 group by e.art
 order by e.art;


-- -------------------------------------------------------------------------------------
-- Schritt 11: Endkontrolle in einem NEUEN SQL-Fenster (eigene Sitzung = sieht nur bestätigte Daten)
--   erwartet: USTID_PUNKT 0-2 (mit 9a), LAND_D mind. 2639, LAND_NICHT_IM_STAMM 0 (mit 9b), INVOIC 2448, ZUGFERD 2767
--   Ergebnis 2026-12-22: 0 / 2639 / 0 / 2448 / 2767 -> wie erwartet
--   Danach: TMP_KD_MHC_20261222 löschen, Sicherungen (*_BAK_20261222) einige Wochen behalten.
-- -------------------------------------------------------------------------------------
select (select count(*) from t056ad t
         where t.manr = 70 and t.sart = 'K' and trim(t.idnr) = '.')                     ustid_punkt
      ,(select count(*) from t056ad t
         where t.manr = 70 and t.sart = 'K' and trim(t.land) = 'D')                     land_d
      ,(select count(*) from t056ad t
         where t.manr = 70 and t.sart = 'K'
           and trim(t.land) in ('B', 'US', 'UK', 'TU', 'FI', 'SE', 'I', 'DK'))          land_nicht_im_stamm
      ,(select count(*) from t042wkom w
         where w.manr = 70 and w.sart = 'K' and w.persnr = 0 and w.art = 'INVOIC')      invoic
      ,(select count(*) from t337infp u
         where u.manr = 70 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'ZUG')  zugferd
  from dual;


-- -------------------------------------------------------------------------------------
-- Schritt 12: Punkte bei der USt-ID wieder eintragen (Nachtrag zu 9a, beauftragt 2026-12-23)
--   In der Excel war keine USt-ID leer -> IDNR leer in der Hilfstabelle = genau die 1.521 Punkte. Nur heute leere Felder füllen.
-- -------------------------------------------------------------------------------------
-- 12a) Sicherung (2766 Zeilen)
create table t056ad_bak_20261223_70 as
select t.* from t056ad t
 where t.manr = 70 and t.sart = 'K'
   and exists (select 1 from tmp_kd_mhc_20261222 x where x.adrn = t.adrn);

-- 12b) Änderung (AutoCommit AUS; erwartet 1521 Zeilen)
update t056ad t
   set t.idnr = '.'
 where t.manr = 70 and t.sart = 'K'
   and trim(t.idnr) is null
   and exists (select 1 from tmp_kd_mhc_20261222 x
                where x.adrn = t.adrn and trim(x.idnr) is null);

-- 12c) Kontrolle: 2766 / 1521 / 1521 / 0 / 0 -> commit; sonst rollback;
select count(*) kunden
      ,sum(case when nvl(trim(t.idnr), '#') <> nvl(trim(b.idnr), '#') then 1 else 0 end)              geaendert
      ,sum(case when trim(t.idnr) = '.' then 1 else 0 end)                                            ustid_punkt
      ,sum(case when trim(t.idnr) is null then 1 else 0 end)                                          ustid_leer
      ,sum(case when trim(b.idnr) is not null and trim(b.idnr) <> nvl(trim(t.idnr), '#') then 1 else 0 end) nummer_ersetzt
  from tmp_kd_mhc_20261222 x
  join t056ad t on t.manr = 70 and t.sart = 'K' and t.adrn = x.adrn
  join t056ad_bak_20261223_70 b on b.manr = t.manr and b.sart = t.sart and b.adrn = t.adrn;
