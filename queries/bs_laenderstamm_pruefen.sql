-- =====================================================================================
-- Zweck   : Länderstamm (T065SCH, SART 'LS') prüfen und korrigieren, damit das Land in E-Rechnungen richtig ankommt
-- Mandant : BS (Länderstamm steht unter BETR 0 und gilt damit für Betrieb 30 UND 70)
-- Status  : in Arbeit seit 2026-12-22; Schritt 1 noch nicht ausgeführt
-- Logik   : Shc_Utl_Isocodes.fGetIso_Country (Quelltext gelesen 2026-12-22): ISOCODE = V000COUNTRIES.ID -> ISO-Code;
--           sonst wird ISOCODE selbst genommen, wenn er für die Norm gültig ist; sonst KEIN Land in der Rechnung.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Alle Länder im Stamm und alle benutzten Kürzel gegen die ISO-Tabelle prüfen (nur lesend)
--   IN_RECHNUNG = Land, das heute in der E-Rechnung ankommt; SOLL_* = laut TEXT2 (fehlt der Eintrag: laut Kürzel).
--   Achtung bei fehlenden Kürzeln: ISO_LAND kann ein anderes Land sein (z.B. SL = Sierra Leone, gemeint Slowenien = SI).
-- -------------------------------------------------------------------------------------
with u as (
  select trim(a.land) land
        ,sum(case when a.sart = 'K' and a.manr = 70 then 1 else 0 end)  kunden_70
        ,sum(case when a.sart = 'K' and a.manr <> 70 then 1 else 0 end) kunden_30
        ,sum(case when a.sart = 'L' then 1 else 0 end)                  lieferanten
        ,sum(case when a.sart not in ('K', 'L') then 1 else 0 end)      anschriften
    from t056ad a
   where trim(a.land) is not null
   group by trim(a.land)
), s as (
  select x.betr, trim(x.schl) schl, trim(x.isocode) isocode, trim(x.text2) text2, trim(x.text4) landname
    from t065sch x
   where x.sart = 'LS'
), k as (
  select schl code from s
  union
  select land from u
  union
  select trim(b.fr11) from t070betr b where trim(b.fr11) is not null
), z as (
  select k.code, s.betr, s.schl, s.landname, s.isocode, s.text2
        ,trim(v1.id) id_direkt
        ,coalesce(trim(v1.iso_3166_1_alpha_2), trim(v2.iso_3166_1_alpha_2)) rechnung
        ,trim(v3.id) soll_id, trim(v3.iso_3166_1_alpha_2) soll_iso2, trim(v3.description) iso_land
        ,nvl(u.kunden_70, 0) kunden_70, nvl(u.kunden_30, 0) kunden_30
        ,nvl(u.lieferanten, 0) lieferanten, nvl(u.anschriften, 0) anschriften
    from k
    left join s on s.schl = k.code
    left join u on u.land = k.code
    left join v000countries v1 on trim(v1.id) = s.isocode
    left join v000countries v2 on trim(v2.iso_3166_1_alpha_2) = s.isocode
    left join v000countries v3 on trim(v3.iso_3166_1_alpha_2) = nvl(s.text2, k.code)
)
select case when z.schl is null                               then '1 FEHLT im Laenderstamm'
            when z.rechnung is null                           then '2 ISO-Code ungueltig'
            when z.soll_iso2 is null or z.rechnung <> z.soll_iso2 then '3 ISO-Code pruefen'
            when z.id_direkt is null                          then '4 ok (zweistellig)'
            else                                                   '5 ok (ID)' end status
      ,z.betr, z.code, z.landname, z.isocode iso_heute, z.rechnung in_rechnung
      ,z.soll_iso2, z.soll_id, z.iso_land
      ,z.kunden_70, z.kunden_30, z.lieferanten, z.anschriften
  from z
 order by 1, z.code, z.betr;
