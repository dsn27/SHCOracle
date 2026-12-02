-- =====================================================================================
-- Zweck   : Einträge unter ART = 'WWW'/'www' in T042WKOM bereinigen, deren Inhalt keine
--           Webadresse ist (Mailadresse, Telefonnummer, leer).
--           Mail -> email1/email2/email (je nachdem, was bei der Person frei ist), Telefon ->
--           TEL1/TEL2/Mobil, doppelte (gleiche Adresse/Nummer schon vorhanden) und leere löschen.
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (21 Zeilen: 11 geändert, 10 gelöscht; Prüfung ok, Commit)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Die Updates in Schritt 3 sind ein Beispiel
--           vom 2026-12-02 (Einzelentscheidungen je Eintrag nach Schritt 1).
--           Voraussetzung: t042wkom_telkz_mail_www.sql (WWW sonst überall TELKZ = 'I').
--
-- Trigger : TELKZ 'E'/'I' -> T042WKOM_TELNR ohne Wirkung; bei Telefon TELKZ = 'T' und
--           NR = trim(NR) mitsetzen, dann berechnet der Trigger TELNR.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Ausreißer mit vorhandenen Mail-/Telefoneinträgen der Person (nur lesend)
-- -------------------------------------------------------------------------------------
select x.kategorie, x.adrn, x.persnr, x.art, x.folge, x.telkz, x.nr
      ,(select listagg(v.art || '(' || v.folge || '): ' || v.nr, ' | ')
                 within group (order by v.art, v.folge)
          from shc.t042wkom v
         where v.manr = x.manr and v.sart = x.sart and v.adrn = x.adrn
           and v.persnr = x.persnr
           and not (v.kenn = x.kenn and v.art = x.art and v.folge = x.folge)
           and (   upper(v.art) like '%MAIL%'
                or v.art in ('TEL1', 'TEL2', 'Mobil', 'MOBIL', 'FAX'))) vorhanden
  from (select w.*
              ,case when instr(w.nr, '@') > 0               then '1 Mailadresse'
                    when regexp_like(trim(w.nr), '^[0-9+(]') then '2 Telefonnummer'
                    when trim(w.nr) is null                 then '3 leer'
                end kategorie
          from shc.t042wkom w
         where w.manr = 46
           and w.sart = 'K'
           and upper(w.art) = 'WWW'
           and nvl(w.telkz, '#') <> 'I') x
 order by x.kategorie, x.adrn, x.persnr;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Sicherung
-- -------------------------------------------------------------------------------------
create table shc.t042wkom_bak_www_20261202 as
select w.*
  from shc.t042wkom w
 where w.manr = 46 and w.sart = 'K'
   and upper(w.art) = 'WWW'
   and nvl(w.telkz, '#') <> 'I';


-- -------------------------------------------------------------------------------------
-- Schritt 3: Änderungen (ohne Commit) – Beispiel 2026-12-02
-- -------------------------------------------------------------------------------------
-- Mailadressen -> email1 (6)
update shc.t042wkom w
   set w.art = 'email1', w.telkz = 'E'
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and w.art = 'WWW'
   and (w.adrn, w.persnr, w.folge) in (('11682', 949, 6), ('30247', 907, 6), ('30353', 841, 6),
                                       ('30470', 0, 5), ('31102', 8217, 6), ('33348', 0, 5));

-- Mailadresse -> email2 (1)
update shc.t042wkom w
   set w.art = 'email2', w.telkz = 'E'
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and w.art = 'WWW'
   and (w.adrn, w.persnr, w.folge) in (('18958', 0, 5));

-- Mailadresse -> email (1)
update shc.t042wkom w
   set w.art = 'email', w.telkz = 'E'
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and w.art = 'WWW'
   and (w.adrn, w.persnr, w.folge) in (('18543', 0, 5));

-- Webadresse korrigieren (1)
update shc.t042wkom w
   set w.nr = 'www.ahlers-kaeltetechnik.de', w.telkz = 'I'
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and w.art = 'WWW'
   and (w.adrn, w.persnr, w.folge) in (('17261', 0, 5))
   and w.nr like '%ahlers@%';

-- Webadresse ohne www: nur Kennzeichen (1)
update shc.t042wkom w
   set w.telkz = 'I'
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and w.art = 'WWW'
   and (w.adrn, w.persnr, w.folge) in (('17217', 0, 5));

-- Telefonnummer -> TEL1 (1)
update shc.t042wkom w
   set w.art = 'TEL1', w.telkz = 'T', w.nr = trim(w.nr)
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and w.art = 'www'
   and (w.adrn, w.persnr, w.folge) in (('31506', 9647, 6));

-- Doppelte und leere Einträge löschen (10)
delete from shc.t042wkom w
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K' and upper(w.art) = 'WWW'
   and nvl(w.telkz, '#') <> 'I'
   and (w.adrn, w.persnr, w.folge) in (('30314', 0, 5), ('32844', 0, 5), ('32428', 0, 5),
                                       ('1111', 9876, 6), ('15348', 0, 7), ('17439', 0, 5),
                                       ('28318', 0, 5), ('30705', 0, 5), ('30758', 0, 5),
                                       ('31170', 0, 5));


-- -------------------------------------------------------------------------------------
-- Schritt 4: Prüfung – www_ohne_i = 0, noch_da_korrekt = Anzahl Updates; dann COMMIT
-- -------------------------------------------------------------------------------------
select (select count(*)
          from shc.t042wkom w
         where w.manr = 46 and w.sart = 'K'
           and upper(w.art) = 'WWW'
           and nvl(w.telkz, '#') <> 'I')                          www_ohne_i
      ,(select count(*)
          from shc.t042wkom_bak_www_20261202 b
          join shc.t042wkom w
            on w.manr = b.manr and w.sart = b.sart and w.adrn = b.adrn
           and w.persnr = b.persnr and w.kenn = b.kenn and w.folge = b.folge
         where (w.art = 'WWW' and w.telkz = 'I')
            or (upper(w.art) like '%MAIL%' and w.telkz = 'E')
            or (w.art = 'TEL1' and w.telkz = 'T'))                 noch_da_korrekt
  from dual;

-- commit;
