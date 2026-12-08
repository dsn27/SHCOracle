-- =====================================================================================
-- Zweck   : Mail-Einträge in T042WKOM bereinigen
--           Teil A: Leerzeichen/Enter/Tab/NBSP am Anfang und Ende entfernen (TELKZ = 'E')
--           Teil B: alle danach noch ungültigen Mail-Einträge löschen
--                   (kein gültiges Format oder nur Leer-/Steuerzeichen)
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (Teil B: Löschung durchgeführt, Prüfung ok, Commit)
--
-- ACHTUNG : Ändert/löscht Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Datum 20261202 in den Tabellennamen
--           jeweils durch das aktuelle Datum ersetzen.
--           Die Prüfung ist streng: Umlaut-Domains (info@müller.de) und Sonderzeichen
--           (o'brien@…, &) gelten als ungültig -> Vorschau prüfen, ggf. aus TMP-Tabelle nehmen.
--
-- Vorher  : t042wkom_mail_schraegstrich.sql, t042wkom_webadresse_unter_mail.sql,
--           t042wkom_telefon_unter_mail.sql, t042wkom_mail_hochkomma.sql ausführen,
--           sonst werden reparierbare Einträge gelöscht.
-- Trigger : TELKZ = 'E' mitsetzen, sonst versucht T042WKOM_TELNR bei TELKZ 'T'/'F' aus der
--           Mailadresse eine Telefonnummer zu machen. DELETE: nur T042WKOM_LVS (Löschmeldung).
-- =====================================================================================


-- =====================================================================================
-- Teil A: Trimmen
-- =====================================================================================
create table shc.tmp_wkom_trim_20261202 as
select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge
      ,w.nr    nr_alt
      ,w.telkz telkz_alt
      ,regexp_replace(w.nr
                     ,'^[[:space:]' || unistr('\00A0') || ']+|[[:space:]' || unistr('\00A0') || ']+$'
                     ,'') nr_neu
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and regexp_like(w.nr
                  ,'^[[:space:]' || unistr('\00A0') || ']|[[:space:]' || unistr('\00A0') || ']$');

select t.adrn, t.persnr, t.art, t.telkz_alt
      ,'[' || replace(replace(replace(replace(t.nr_alt
            ,chr(13), '<CR>'), chr(10), '<LF>'), chr(9), '<TAB>'), unistr('\00A0'), '<NBSP>') || ']' nr_alt
      ,'[' || t.nr_neu || ']' nr_neu
  from shc.tmp_wkom_trim_20261202 t
 order by t.adrn, t.persnr;

select count(*)                                                     anzahl
      ,sum(case when t.nr_neu is null then 1 else 0 end)            leer_nach_trim
      ,sum(case when regexp_like(t.nr_neu
                    ,'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
                then 1 else 0 end)                                  gueltig_nach_trim
  from shc.tmp_wkom_trim_20261202 t;

update shc.t042wkom w
   set w.nr    = (select t.nr_neu
                    from shc.tmp_wkom_trim_20261202 t
                   where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                     and t.persnr = w.persnr and t.kenn = w.kenn
                     and t.art = w.art and t.folge = w.folge)
      ,w.telkz = 'E'
 where exists (select 1
                 from shc.tmp_wkom_trim_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.art = w.art and t.folge = w.folge
                  and t.nr_alt = w.nr
                  and t.nr_neu is not null);

-- Prüfung: anzahl = nr_korrekt = telkz_e, dann COMMIT
select count(*)                                         anzahl
      ,sum(case when w.nr = t.nr_neu then 1 else 0 end) nr_korrekt
      ,sum(case when w.telkz = 'E' then 1 else 0 end)   telkz_e
  from shc.tmp_wkom_trim_20261202 t
  join shc.t042wkom w
    on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
   and w.persnr = t.persnr and w.kenn = t.kenn
   and w.art = t.art and w.folge = t.folge
 where t.nr_neu is not null;

-- commit;


-- =====================================================================================
-- Teil B: Ungültige Mail-Einträge löschen
--         TMP-Tabelle = vollständige Sicherung + Liste für den Kunden
-- =====================================================================================
create table shc.tmp_wkom_ungueltig_20261202 as
select w.*
      ,a.name kunde
      ,trim(asp.vorname || ' ' || asp.name) ansprechpartner
  from shc.t042wkom w
  left join shc.t056ad  a   on a.manr = w.manr and a.sart = w.sart and a.adrn = w.adrn
  left join shc.t058asp asp on asp.manr = w.manr and asp.sart = w.sart
                           and asp.adrn = w.adrn and asp.persnr = w.persnr
                           and w.persnr > 0
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and (   regexp_replace(w.nr, '^[[:space:]' || unistr('\00A0') || ']+|[[:space:]'
                                || unistr('\00A0') || ']+$', '') is null
        or not regexp_like(regexp_replace(w.nr, '^[[:space:]' || unistr('\00A0') || ']+|[[:space:]'
                                || unistr('\00A0') || ']+$', '')
                          ,'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'));

select t.adrn, t.kunde, t.persnr, t.ansprechpartner, t.art
      ,'[' || replace(replace(replace(t.nr, chr(13), '<CR>'), chr(10), '<LF>'), chr(9), '<TAB>') || ']' nr
  from shc.tmp_wkom_ungueltig_20261202 t
 order by t.adrn, t.persnr;

-- ggf. gültige Adressen aus der Hilfstabelle nehmen, z.B.:
-- delete from shc.tmp_wkom_ungueltig_20261202 where nr = 'info@müller.de'; commit;

delete from shc.t042wkom w
 where exists (select 1
                 from shc.tmp_wkom_ungueltig_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.art = w.art and t.folge = w.folge
                  and t.nr = w.nr);

-- Prüfung: noch_vorhanden = 0, dann COMMIT (sonst ROLLBACK)
select count(*) noch_vorhanden
  from shc.tmp_wkom_ungueltig_20261202 t
  join shc.t042wkom w
    on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
   and w.persnr = t.persnr and w.kenn = t.kenn
   and w.art = t.art and w.folge = t.folge;

-- commit;
