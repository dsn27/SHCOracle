-- =====================================================================================
-- Zweck   : Mailadressen in T042WKOM korrigieren, die '/' statt '@' enthalten
--           (Altdaten, z.B. 'info/treif.de' -> 'info@treif.de'), und TELKZ = 'E' setzen.
--           Nur Einträge, die nach dem Tausch des ersten '/' eine gültige Mailadresse ergeben.
-- Mandant : SHC / KBS (MANR = 46), nur Kunden (SART = 'K') inkl. Ansprechpartner
-- Geprüft : 2026-12-02 (105 Zeilen geändert, Prüfung ok, Commit)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Datum 20261202 in den Tabellennamen
--           jeweils durch das aktuelle Datum ersetzen.
--
-- Trigger : T042WKOM_TELNR rechnet TELNR nur bei TELKZ in ('T','F') neu -> durch TELKZ = 'E'
--           bleibt TELNR unverändert. T042WKOM_DATEV merkt jeden geänderten Kunden für den
--           DATEV-Export vor, T042WKOM_LVS meldet jede Zeile an die LVS-Schnittstelle.
--           (Details: schema/NOTES.md, Abschnitt T042WKOM)
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Sicherung (alle Mail-Zeilen der Kunden)
-- -------------------------------------------------------------------------------------
create table shc.t042wkom_bak_20261202 as
select w.*
  from shc.t042wkom w
 where w.sart = 'K'
   and upper(w.art) like '%MAIL%';

select count(*) from shc.t042wkom_bak_20261202;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle mit den betroffenen Zeilen (alt -> neu) + Vorschau
-- -------------------------------------------------------------------------------------
create table shc.tmp_wkom_slash_20261202 as
select w.manr, w.sart, w.adrn, w.persnr, w.kenn, w.art, w.folge
      ,w.nr                                       nr_alt
      ,w.telkz                                    telkz_alt
      ,regexp_replace(trim(w.nr), '/', '@', 1, 1) nr_neu
  from shc.t042wkom w
 where w.manr = 46
   and w.sart = 'K'
   and upper(w.art) like '%MAIL%'
   and instr(w.nr, '@') = 0
   and regexp_like(regexp_replace(trim(w.nr), '/', '@', 1, 1)
                  ,'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

select t.adrn, t.persnr, t.art, t.nr_alt, t.nr_neu, t.telkz_alt
  from shc.tmp_wkom_slash_20261202 t
 order by t.adrn, t.persnr;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Update (ohne Commit) – Anzahl muss = Zeilen der Hilfstabelle sein
-- -------------------------------------------------------------------------------------
update shc.t042wkom w
   set w.nr    = (select t.nr_neu
                    from shc.tmp_wkom_slash_20261202 t
                   where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                     and t.persnr = w.persnr and t.kenn = w.kenn
                     and t.art = w.art and t.folge = w.folge)
      ,w.telkz = 'E'
 where exists (select 1
                 from shc.tmp_wkom_slash_20261202 t
                where t.manr = w.manr and t.sart = w.sart and t.adrn = w.adrn
                  and t.persnr = w.persnr and t.kenn = w.kenn
                  and t.art = w.art and t.folge = w.folge
                  and t.nr_alt = w.nr);


-- -------------------------------------------------------------------------------------
-- Schritt 4: Prüfung – anzahl = nr_korrekt = telkz_e, dann COMMIT (sonst ROLLBACK)
-- -------------------------------------------------------------------------------------
select count(*)                                         anzahl
      ,sum(case when w.nr = t.nr_neu then 1 else 0 end) nr_korrekt
      ,sum(case when w.telkz = 'E' then 1 else 0 end)   telkz_e
  from shc.tmp_wkom_slash_20261202 t
  join shc.t042wkom w
    on w.manr = t.manr and w.sart = t.sart and w.adrn = t.adrn
   and w.persnr = t.persnr and w.kenn = t.kenn
   and w.art = t.art and w.folge = t.folge;

-- commit;
