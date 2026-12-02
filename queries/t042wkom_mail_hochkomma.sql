-- =====================================================================================
-- Zweck   : Mailadressen in T042WKOM von Hochkommas am Anfang/Ende befreien
--           (z.B. 'steinberg-cornelia@kunkel-grosskuechentechnik.de' mit ' vorne/hinten)
--           und TELKZ = 'E' setzen. Nur Einträge, die danach eine gültige Mailadresse sind.
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (9 Zeilen geändert, Prüfung ok, Commit)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Sicherung: t042wkom_bak_YYYYMMDD
--           (siehe t042wkom_mail_schraegstrich.sql, Schritt 1).
--
-- Trigger : T042WKOM_TELNR rechnet TELNR nur bei TELKZ in ('T','F') -> bei 'E' keine Wirkung.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Hilfstabelle + Vorschau + Kontrolle
-- -------------------------------------------------------------------------------------
create table shc.tmp_wkom_hochkomma_20261202 as
select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge
      ,w.nr                                                       nr_alt
      ,w.telkz                                                    telkz_alt
      ,trim(regexp_replace(trim(w.nr), '^''+|''+$', ''))          nr_neu
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and (trim(w.nr) like '''%' or trim(w.nr) like '%''')
   and regexp_like(trim(regexp_replace(trim(w.nr), '^''+|''+$', ''))
                  ,'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

select t.adrn, t.persnr, t.art, t.nr_alt, t.nr_neu, t.telkz_alt
  from shc.tmp_wkom_hochkomma_20261202 t
 order by t.adrn, t.persnr;

-- korrigierbar = mit_hochkomma_gesamt -> alle erfasst; Differenz = weitere Fehler (manuell)
select (select count(*) from shc.tmp_wkom_hochkomma_20261202) korrigierbar
      ,(select count(*)
          from shc.t042wkom w
         where w.manr = 46 and w.sart = 'K'
           and upper(w.art) like '%MAIL%'
           and (trim(w.nr) like '''%' or trim(w.nr) like '%'''))  mit_hochkomma_gesamt
  from dual;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Update (ohne Commit) – Anzahl muss = korrigierbar sein
-- -------------------------------------------------------------------------------------
update shc.t042wkom w
   set w.nr    = (select t.nr_neu
                    from shc.tmp_wkom_hochkomma_20261202 t
                   where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                     and t.persnr = w.persnr and t.kenn = w.kenn
                     and t.art = w.art and t.folge = w.folge)
      ,w.telkz = 'E'
 where exists (select 1
                 from shc.tmp_wkom_hochkomma_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.art = w.art and t.folge = w.folge
                  and t.nr_alt = w.nr);


-- -------------------------------------------------------------------------------------
-- Schritt 3: Prüfung – anzahl = nr_korrekt = telkz_e, dann COMMIT (sonst ROLLBACK)
-- -------------------------------------------------------------------------------------
select count(*)                                         anzahl
      ,sum(case when w.nr = t.nr_neu then 1 else 0 end) nr_korrekt
      ,sum(case when w.telkz = 'E' then 1 else 0 end)   telkz_e
  from shc.tmp_wkom_hochkomma_20261202 t
  join shc.t042wkom w
    on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
   and w.persnr = t.persnr and w.kenn = t.kenn
   and w.art = t.art and w.folge = t.folge;

-- commit;
