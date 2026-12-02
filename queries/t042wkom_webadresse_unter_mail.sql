-- =====================================================================================
-- Zweck   : Webadressen (www./http…), die in T042WKOM unter einer Mail-Art (email, email1,
--           email2 …) erfasst sind, auf ART = 'WWW' umschlüsseln und TELKZ = 'I' setzen.
--           FOLGE bleibt erhalten; vorher auf Schlüsselkonflikt mit vorhandenem WWW prüfen.
--           Hat die Person schon eine (andere) Webadresse unter WWW, hat sie danach zwei.
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (6 Zeilen geändert, Prüfung ok, Commit; 3 davon hatten bereits
--           eine andere Webadresse unter WWW: Kunden 28077, 29175, 29295)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Datum 20261202 in den Tabellennamen
--           jeweils durch das aktuelle Datum ersetzen.
--
-- Standard: Webadressen stehen bei SHC unter ART = 'WWW', KENN = 'K' (TELKZ meist NULL oder 'I').
-- Trigger : NR ändert sich nicht -> T042WKOM_TELNR feuert nicht. T042WKOM_DATEV merkt die
--           Kunden für DATEV vor; T042WKOM_LVS meldet nur den neuen Schlüssel (ART = 'WWW').
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 0: Prüfen, ob die Person schon eine Webadresse hat (nur lesend)
-- -------------------------------------------------------------------------------------
with betroffen as (
  select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge, w.nr, w.telkz
    from shc.t042wkom w
   where w.manr = 46
     and w.sart = 'K'
     and upper(w.art) like '%MAIL%'
     and instr(w.nr, '@') = 0
     and (lower(trim(w.nr)) like 'www.%' or lower(trim(w.nr)) like 'http%')
)
select b.adrn, b.persnr, b.art art_mail, b.kenn, b.folge, b.telkz, b.nr nr_mail
      ,v.art art_vorhanden, v.kenn kenn_vorhanden, v.folge folge_vorhanden, v.nr nr_vorhanden
  from betroffen b
  left join shc.t042wkom v
    on v.manr = b.manr and v.sart = b.sart and v.adrn = b.adrn and v.persnr = b.persnr
   and upper(v.art) not like '%MAIL%'
   and (   v.telkz = 'I'
        or upper(v.art) like '%WWW%' or upper(v.art) like '%WEB%' or upper(v.art) like '%INTER%'
        or lower(trim(v.nr)) like 'www.%' or lower(trim(v.nr)) like 'http%')
 order by b.adrn, b.persnr;


-- -------------------------------------------------------------------------------------
-- Schritt 1: Sicherung (siehe t042wkom_mail_schraegstrich.sql, Schritt 1) – Kontrolle
-- -------------------------------------------------------------------------------------
select count(*)
  from shc.t042wkom_bak_20261202 w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and instr(w.nr, '@') = 0
   and (lower(trim(w.nr)) like 'www.%' or lower(trim(w.nr)) like 'http%');


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle + Konfliktprüfung (konflikte muss 0 sein)
-- -------------------------------------------------------------------------------------
create table shc.tmp_wkom_www_20261202 as
select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.folge
      ,w.art   art_alt
      ,w.telkz telkz_alt
      ,w.nr
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and instr(w.nr, '@') = 0
   and (lower(trim(w.nr)) like 'www.%' or lower(trim(w.nr)) like 'http%');

select (select count(*) from shc.tmp_wkom_www_20261202) anzahl
      ,(select count(*)
          from shc.tmp_wkom_www_20261202 t
          join shc.t042wkom v
            on v.manr = t.manr and v.sart = t.sart and v.adrn = t.adrn
           and v.persnr = t.persnr and v.kenn = t.kenn
           and v.art = 'WWW' and v.folge = t.folge)       konflikte
  from dual;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Update (ohne Commit) – Anzahl muss = anzahl aus Schritt 2 sein
-- -------------------------------------------------------------------------------------
update shc.t042wkom w
   set w.art   = 'WWW'
      ,w.telkz = 'I'
 where exists (select 1
                 from shc.tmp_wkom_www_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.folge = w.folge and t.art_alt = w.art
                  and t.nr = w.nr);


-- -------------------------------------------------------------------------------------
-- Schritt 4: Prüfung – neu_korrekt = anzahl, alt_noch_da = 0, dann COMMIT (sonst ROLLBACK)
-- -------------------------------------------------------------------------------------
select (select count(*)
          from shc.tmp_wkom_www_20261202 t
          join shc.t042wkom w
            on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
           and w.persnr = t.persnr and w.kenn = t.kenn and w.folge = t.folge
           and w.art = 'WWW' and w.telkz = 'I' and w.nr = t.nr) neu_korrekt
      ,(select count(*)
          from shc.tmp_wkom_www_20261202 t
          join shc.t042wkom w
            on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
           and w.persnr = t.persnr and w.kenn = t.kenn and w.folge = t.folge
           and w.art = t.art_alt)                              alt_noch_da
  from dual;

-- commit;
