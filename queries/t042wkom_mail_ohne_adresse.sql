-- =====================================================================================
-- Zweck   : Mail-Einträge in T042WKOM (ART like '%MAIL%') ohne Adresse (NR leer) löschen
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (55 Zeilen gelöscht, Prüfung ok, Commit; 1 Zeile mit
--           BEMERK = 'T056AD.FAX' = Herkunftsvermerk Datenübernahme, ohne Inhalt)
--
-- ACHTUNG : Löscht Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Datum 20261202 in den Tabellennamen
--           jeweils durch das aktuelle Datum ersetzen.
--
-- Trigger : Beim DELETE feuert nur T042WKOM_LVS (Löschmeldung an LVS-Schnittstelle).
--           Lücken in FOLGE sind unkritisch.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Sicherung (siehe t042wkom_mail_schraegstrich.sql, Schritt 1) – Kontrolle
-- -------------------------------------------------------------------------------------
select count(*)
  from shc.t042wkom_bak_20261202 w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and trim(w.nr) is null;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle + Vorschau (Zeilen mit Bemerkung vorher ansehen)
-- -------------------------------------------------------------------------------------
create table shc.tmp_wkom_leer_20261202 as
select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge
      ,w.nr, w.telkz, w.bemerk
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and trim(w.nr) is null;

select count(*)                                                    anzahl
      ,sum(case when trim(t.bemerk) is not null then 1 else 0 end) mit_bemerkung
  from shc.tmp_wkom_leer_20261202 t;

select t.adrn, t.persnr, t.art, t.folge, t.bemerk
  from shc.tmp_wkom_leer_20261202 t
 where trim(t.bemerk) is not null;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Löschen (ohne Commit) – Anzahl muss = anzahl aus Schritt 2 sein
-- -------------------------------------------------------------------------------------
delete from shc.t042wkom w
 where trim(w.nr) is null
   and exists (select 1
                 from shc.tmp_wkom_leer_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.art = w.art and t.folge = w.folge);


-- -------------------------------------------------------------------------------------
-- Schritt 4: Prüfung – beide Werte 0, dann COMMIT (sonst ROLLBACK)
-- -------------------------------------------------------------------------------------
select (select count(*)
          from shc.tmp_wkom_leer_20261202 t
          join shc.t042wkom w
            on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
           and w.persnr = t.persnr and w.kenn = t.kenn
           and w.art = t.art and w.folge = t.folge)  noch_vorhanden
      ,(select count(*)
          from shc.t042wkom w
         where w.manr = 46 and w.sart = 'K'
           and upper(w.art) like '%MAIL%'
           and trim(w.nr) is null)                   leer_gesamt
  from dual;

-- commit;
