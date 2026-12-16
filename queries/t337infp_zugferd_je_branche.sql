-- =====================================================================================
-- Zweck   : ZUGFeRD-Kennzeichen (T337INFP, INFOKZ 'S13', Maske/Excel: T337INFP_Inhalt1_S13)
--           für alle Kunden einer Branche (T056AD.KDSTAT) auf '1' setzen.
--           Vorhandene Zeilen werden geändert, fehlende angelegt.
-- Mandant : SHC / KBS (MANR = 46)
-- Geprüft : 2026-12-16 – Branche 43, 104 Kunden: vorher 99 × '0', 3 × '1', 2 ohne Zeile
--           (beide inaktiv); Merge 101 Zeilen (99 geändert, 2 neu); Kontrolle 104 × '1';
--           Commit durchgeführt. Sicherung: T337INFP_BAK_20261216 (102 Zeilen).
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, AutoCommit in
--           PL/SQL Developer AUS. Branche ('43') und Datum (20261216) jeweils ersetzen.
-- Hinweis : Inaktive Kunden (FR3 = 1) werden mitgenommen. Sollen sie außen vor bleiben, in
--           Schritt 3 im using-Teil "and nvl(a.fr3, 0) <> 1" ergänzen.
-- =====================================================================================

-- Schritt 1: Vorschau – Ist-Zustand je Wert (auch als Kontrolle nach Schritt 3 verwenden)
select case when u.adrn is null then 'keine Zeile'
            else 'Wert [' || u.inhalt1 || ']' end as zugferd_ist,
       count(*) as kunden,
       sum(case when nvl(a.fr3, 0) = 1 then 1 else 0 end) as davon_inaktiv
  from t056ad a
  left join t337infp u
    on u.manr = a.manr
   and u.adrn = a.adrn
   and u.sart56 = a.sart
   and u.sart = 'KND'
   and u.infokz = 'S13'
 where a.manr = 46
   and a.sart = 'K'
   and a.kdstat = '43'
 group by case when u.adrn is null then 'keine Zeile'
               else 'Wert [' || u.inhalt1 || ']' end
 order by 1;

-- Schritt 2: Sicherung der vorhandenen Zeilen (Anzahl = Kunden mit Zeile aus Schritt 1)
create table t337infp_bak_20261216 as
select u.*
  from t337infp u
 where u.manr = 46
   and u.sart = 'KND'
   and u.sart56 = 'K'
   and u.infokz = 'S13'
   and u.adrn in (select a.adrn
                    from t056ad a
                   where a.manr = 46
                     and a.sart = 'K'
                     and a.kdstat = '43');

select count(*) from t337infp_bak_20261216;

-- Schritt 3: Änderung (noch kein Commit). Erwartet: Kunden mit Wert <> '1' + Kunden ohne Zeile.
merge into t337infp u
using (select a.adrn
         from t056ad a
        where a.manr = 46
          and a.sart = 'K'
          and a.kdstat = '43') x
   on (    u.sart = 'KND'
       and u.infokz = 'S13'
       and u.manr = 46
       and u.sart56 = 'K'
       and u.adrn = x.adrn)
 when matched then
      update set u.inhalt1 = '1'
       where nvl(trim(u.inhalt1), '#') <> '1'
 when not matched then
      insert (sart, infokz, manr, sart56, adrn, inhalt1)
      values ('KND', 'S13', 46, 'K', x.adrn, '1');

-- Schritt 4: Kontrolle = Schritt 1 erneut; erwartet nur noch 'Wert [1]'.
-- Schritt 5: commit;   (bei Abweichung: rollback;)

-- Rückweg (falls nötig): alte Werte aus der Sicherung zurückschreiben, neu angelegte Zeilen löschen.
-- update t337infp u
--    set u.inhalt1 = (select b.inhalt1 from t337infp_bak_20261216 b
--                      where b.manr = u.manr and b.sart = u.sart and b.sart56 = u.sart56
--                        and b.infokz = u.infokz and b.adrn = u.adrn)
--  where u.manr = 46 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'S13'
--    and exists (select 1 from t337infp_bak_20261216 b where b.adrn = u.adrn);
