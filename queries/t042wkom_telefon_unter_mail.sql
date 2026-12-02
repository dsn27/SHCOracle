-- =====================================================================================
-- Zweck   : Telefon-/Faxnummern, die in T042WKOM unter einer Mail-Art (email1, email2 …)
--           erfasst sind, auf die passende Art umschlüsseln (TEL1 / TEL2 / FAX / Mobil)
--           und TELKZ = 'T' (Telefon) bzw. 'F' (Fax) setzen.
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (3 Zeilen einzeln geändert, Prüfung ok, Commit)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Sicherung: t042wkom_bak_YYYYMMDD
--           (siehe t042wkom_mail_schraegstrich.sql, Schritt 1).
--
-- Standard-Arten bei SHC: TEL1, TEL2, FAX, Mobil (so geschrieben!).
-- Trigger : T042WKOM_TELNR füllt TELNR (Nummer ohne Sonderzeichen) nur bei TELKZ in ('T','F')
--           und nur, wenn NR im SET steht -> deshalb NR = trim(NR) mitsetzen.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1a: Welche Arten für Telefon/Fax sind üblich? (nur lesend)
-- -------------------------------------------------------------------------------------
select w.art, nvl(w.telkz, '<NULL>') telkz, w.kenn, count(*) anzahl
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and regexp_like(trim(w.nr), '^[0-9+(]')
 group by w.art, nvl(w.telkz, '<NULL>'), w.kenn
 order by 4 desc;


-- -------------------------------------------------------------------------------------
-- Schritt 1b: Betroffene Einträge + vorhandene Nummern derselben Person (nur lesend)
-- -------------------------------------------------------------------------------------
with betroffen as (
  select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge, w.nr, w.telkz, w.bemerk
    from shc.t042wkom w
   where w.manr = 46
     and w.sart = 'K'
     and upper(w.art) like '%MAIL%'
     and instr(w.nr, '@') = 0
     and regexp_like(trim(w.nr), '^[0-9+(]')
)
select b.adrn, b.persnr, b.art art_mail, b.kenn, b.folge, b.telkz, b.nr nr_mail, b.bemerk
      ,v.art art_vorhanden, v.folge folge_vorhanden, v.nr nr_vorhanden
      ,case when regexp_replace(v.nr, '[^0-9]', '') = regexp_replace(b.nr, '[^0-9]', '')
            then 'JA' end gleiche_nummer
  from betroffen b
  left join shc.t042wkom v
    on v.manr = b.manr and v.sart = b.sart and v.adrn = b.adrn and v.persnr = b.persnr
   and upper(v.art) not like '%MAIL%'
   and regexp_like(trim(v.nr), '^[0-9+(]')
 order by b.adrn, b.persnr, v.art;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Updates einzeln über den vollen Schlüssel (je 1 Zeile, ohne Commit)
--            Beispiel 2026-12-02; GLEICHE_NUMMER = 'JA' -> Mail-Eintrag stattdessen löschen
-- -------------------------------------------------------------------------------------
update shc.t042wkom w
   set w.art = 'FAX', w.telkz = 'F', w.nr = '06007/9148919'
 where w.manr = 46 and w.sart = 'K' and w.adrn = '14891' and w.persnr = 0
   and w.kenn = 'K' and w.art = 'email2' and w.folge = 7
   and w.nr = '06007/9148919 [FAX]';

update shc.t042wkom w
   set w.art = 'TEL1', w.telkz = 'T', w.nr = trim(w.nr)
 where w.manr = 46 and w.sart = 'K' and w.adrn = '17378' and w.persnr = 19460
   and w.kenn = 'K' and w.art = 'email2' and w.folge = 9
   and trim(w.nr) = '0661 49581110';

update shc.t042wkom w
   set w.art = 'Mobil', w.telkz = 'T', w.nr = trim(w.nr)
 where w.manr = 46 and w.sart = 'K' and w.adrn = '17405' and w.persnr = 376
   and w.kenn = 'K' and w.art = 'email1' and w.folge = 8
   and trim(w.nr) = '01726091135';


-- -------------------------------------------------------------------------------------
-- Schritt 3: Prüfung (neue Art, TELNR vom Trigger gefüllt), dann COMMIT (sonst ROLLBACK)
-- -------------------------------------------------------------------------------------
select w.adrn, w.persnr, w.art, w.folge, w.telkz, w.nr, w.telnr
  from shc.t042wkom w
 where w.manr = 46 and w.sart = 'K' and w.kenn = 'K'
   and (w.adrn, w.persnr, w.folge) in (('14891', 0, 7), ('17378', 19460, 9), ('17405', 376, 8))
 order by w.adrn;

-- commit;
