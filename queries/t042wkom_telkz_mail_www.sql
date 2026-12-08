-- =====================================================================================
-- Zweck   : TELKZ in T042WKOM vereinheitlichen: Mail-Arten (ART like '%MAIL%') -> 'E',
--           Web-Arten (WWW / www) -> 'I'. Einträge, deren Inhalt nicht zur Art passt
--           (Mail/Telefon/leer unter WWW), werden ausgenommen und separat bereinigt.
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (11.484 Zeilen: 8.425 Mail -> E, 3.059 Web -> I; 21 Ausreißer unter
--           WWW ausgenommen; Prüfung ok)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Datum 20261202 in den Tabellennamen
--           jeweils durch das aktuelle Datum ersetzen. Vorher die Mail-Bereinigung
--           (t042wkom_mail_*.sql) ausführen.
--
-- Trigger : Nur TELKZ ändert sich -> T042WKOM_TELNR feuert nicht. T042WKOM_DATEV setzt je
--           Kunde T469DATEV2.MELDEKZ = '0' (bei SHC 2026-12-02 ohnehin alle Kunden vorgemerkt),
--           T042WKOM_LVS ist bei SHC ohne Wirkung (UserHook leer).
-- Sicherung: Die Hilfstabelle enthält TELKZ_ALT je Zeile.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Hilfstabelle
-- -------------------------------------------------------------------------------------
create table shc.tmp_wkom_telkz_20261202 as
select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge
      ,w.telkz telkz_alt
      ,case when upper(w.art) like '%MAIL%' then 'E' else 'I' end telkz_neu
      ,w.nr
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and (   (upper(w.art) like '%MAIL%' and nvl(w.telkz, '#') <> 'E')
        or (upper(w.art) = 'WWW'       and nvl(w.telkz, '#') <> 'I'));


-- -------------------------------------------------------------------------------------
-- Schritt 2: Vorschau mit Inhaltsprüfung
--            Mail-Arten nur 'Mailadresse', WWW nur 'Webadresse/Text' erwartet
-- -------------------------------------------------------------------------------------
select t.art
      ,nvl(t.telkz_alt, '<NULL>') telkz_alt
      ,t.telkz_neu
      ,case when instr(t.nr, '@') > 0               then 'Mailadresse'
            when regexp_like(trim(t.nr), '^[0-9+(]') then 'Telefonnummer'
            when trim(t.nr) is null                 then 'leer'
            else                                         'Webadresse/Text' end inhalt
      ,count(*) anzahl
  from shc.tmp_wkom_telkz_20261202 t
 group by t.art, nvl(t.telkz_alt, '<NULL>'), t.telkz_neu
         ,case when instr(t.nr, '@') > 0               then 'Mailadresse'
               when regexp_like(trim(t.nr), '^[0-9+(]') then 'Telefonnummer'
               when trim(t.nr) is null                 then 'leer'
               else                                         'Webadresse/Text' end
 order by 1, 2, 4;

-- Schritt 2b: Ausreißer unter WWW aus der Hilfstabelle nehmen (danach commit)
delete from shc.tmp_wkom_telkz_20261202 t
 where t.telkz_neu = 'I'
   and (   instr(t.nr, '@') > 0
        or regexp_like(trim(t.nr), '^[0-9+(]')
        or trim(t.nr) is null);

select count(*) from shc.tmp_wkom_telkz_20261202;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Update (ohne Commit) – Anzahl muss = Zeilen der Hilfstabelle sein
-- -------------------------------------------------------------------------------------
update shc.t042wkom w
   set w.telkz = (select t.telkz_neu
                    from shc.tmp_wkom_telkz_20261202 t
                   where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                     and t.persnr = w.persnr and t.kenn = w.kenn
                     and t.art = w.art and t.folge = w.folge)
 where exists (select 1
                 from shc.tmp_wkom_telkz_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.art = w.art and t.folge = w.folge
                  and nvl(t.telkz_alt, '#') = nvl(w.telkz, '#'));


-- -------------------------------------------------------------------------------------
-- Schritt 4: Prüfung – anzahl = telkz_korrekt, mail_ohne_e = 0,
--            www_ohne_i = Anzahl Ausreißer; dann COMMIT (sonst ROLLBACK)
-- -------------------------------------------------------------------------------------
select (select count(*) from shc.tmp_wkom_telkz_20261202)   anzahl
      ,(select count(*)
          from shc.tmp_wkom_telkz_20261202 t
          join shc.t042wkom w
            on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
           and w.persnr = t.persnr and w.kenn = t.kenn
           and w.art = t.art and w.folge = t.folge
         where w.telkz = t.telkz_neu)                       telkz_korrekt
      ,(select count(*)
          from shc.t042wkom w
         where w.manr = 46 and w.sart = 'K'
           and upper(w.art) like '%MAIL%'
           and nvl(w.telkz, '#') <> 'E')                    mail_ohne_e
      ,(select count(*)
          from shc.t042wkom w
         where w.manr = 46 and w.sart = 'K'
           and upper(w.art) = 'WWW'
           and nvl(w.telkz, '#') <> 'I')                    www_ohne_i
  from dual;

-- commit;
