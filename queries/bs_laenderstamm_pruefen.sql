-- =====================================================================================
-- Zweck   : Länderstamm (T065SCH, SART 'LS') prüfen und korrigieren, damit das Land in E-Rechnungen richtig ankommt
-- Mandant : BS (Länderstamm steht unter BETR 0 und gilt damit für Betrieb 30 UND 70)
-- Status  : abgeschlossen 2026-12-22, Schritte 1-5 ausgeführt (Kontrollen 193 / 193 / 0 und 48 / 48 / 0 / 0 / 38), COMMIT bestätigt.
--           Später löschen: TMP_LAND_BS30_20261222, T065SCH_BAK_20261222, T056AD_BAK_20261222_30
-- Logik   : Shc_Utl_Isocodes.fGetIso_Country (Quelltext gelesen 2026-12-22): ISOCODE = V000COUNTRIES.ID -> ISO-Code;
--           sonst wird ISOCODE selbst genommen, wenn er für die Norm gültig ist; sonst KEIN Land in der Rechnung.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Alle Länder im Stamm und alle benutzten Kürzel gegen die ISO-Tabelle prüfen (nur lesend)
--   IN_RECHNUNG = Land, das heute in der E-Rechnung ankommt; SOLL_* = laut TEXT2 (fehlt der Eintrag: laut Kürzel).
--   Achtung bei fehlenden Kürzeln: ISO_LAND kann ein anderes Land sein (z.B. SL = Sierra Leone, gemeint Slowenien = SI).
--   Ergebnis 2026-12-22: Betrieb 70: nur noch LT, HR, EE, SL fehlen (je 1 Kunde). A steht inzwischen auf AUT -> erledigt.
--   Übrige 38 Länder: zweistelliger ISOCODE, passt zu TEXT2 (in Schritt 5 auf dreistellig umgestellt). Betrieb 30: ca. 180 Kunden und 11 Lieferanten mit
--   falschem Kürzel in T056AD.LAND (De 68, d 46, 009 9, 0 6, I 6, B 5, Deu, Polen, ...; Groß/Klein zählt) -> Adressen
--   bereinigen statt Schreibweisen im Länderstamm anzulegen (noch nicht beauftragt).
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


-- -------------------------------------------------------------------------------------
-- Schritt 2: Fehlende Länder anlegen (AutoCommit AUS)
-- -------------------------------------------------------------------------------------
-- 2a) Vorprüfung: LAENDER 42, VARIANTEN 1, SCHON_DA 0, TRIGGER_RECNUM 1 -> sonst stoppen
select (select count(*) from t065sch s
         where s.sart = 'LS')                                                  laender
      ,(select count(distinct s.zahl1 || '|' || s.zahl2 || '|' || s.zahl3 || '|' ||
                              trim(s.schalt1) || '|' || trim(s.schalt2) || '|' ||
                              trim(s.schalt3) || '|' || trim(s.schalt4) || '|' ||
                              s.datum1 || '|' || s.datum2 || '|' || s.datum3 || '|' ||
                              trim(s.text3) || '|' || trim(s.frei))
          from t065sch s
         where s.sart = 'LS')                                                  varianten
      ,(select count(*) from t065sch s
         where s.sart = 'LS'
           and trim(s.schl) in ('LT', 'HR', 'EE', 'SL', 'IRAN', 'KAZ'))        schon_da
      ,(select count(*) from user_triggers g
         where g.trigger_name = 'T065SCH_ORAFLEX' and g.status = 'ENABLED')    trigger_recnum
  from dual;

--     Ergebnis 2026-12-22: 42 / 2 / 0 / 1. Die 2 Varianten sind fachlich gleich: 34 Länder ZAHL2/3 = 0 und DATUM1-3 = 03.11.2003,
--     8 später angelegte (u.a. PL) dort leer; SCHALT1-4, TEXT3, FREI überall leer -> Kopie von PL ist in Ordnung.

-- 2b) Sicherung (42 Zeilen)
create table t065sch_bak_20261222 as
select * from t065sch where sart = 'LS';

-- 2c) Anlegen (6 Zeilen), übrige Felder wie Polen
insert into t065sch (sart, betr, schl, text1, text2, text3, text4
                    ,zahl1, zahl2, zahl3, schalt1, schalt2, schalt3, schalt4
                    ,datum1, datum2, datum3, frei, isocode)
select p.sart, p.betr, n.schl, n.schl, n.iso2, p.text3, n.name
      ,p.zahl1, p.zahl2, p.zahl3, p.schalt1, p.schalt2, p.schalt3, p.schalt4
      ,p.datum1, p.datum2, p.datum3, p.frei, trim(v.id)
  from (          select 'LT' schl, 'LT' iso2, 'Litauen' name from dual
        union all select 'HR',      'HR',      'Kroatien'     from dual
        union all select 'EE',      'EE',      'Estland'      from dual
        union all select 'SL',      'SI',      'Slowenien'    from dual
        union all select 'IRAN',    'IR',      'Iran'         from dual
        union all select 'KAZ',     'KZ',      'Kasachstan'   from dual) n
  join t065sch p on p.sart = 'LS' and p.betr = 0 and trim(p.schl) = 'PL'
  join v000countries v on trim(v.iso_3166_1_alpha_2) = n.iso2
 where not exists (select 1 from t065sch s
                    where s.sart = 'LS' and s.betr = 0 and trim(s.schl) = n.schl);

-- 2d) Kontrolle: IN_RECHNUNG A=AT, LT, HR, EE, SL=SI, IRAN=IR, KAZ=KZ; RECNUM je Zeile verschieden und > 0 -> commit; sonst rollback;
--     Ergebnis 2026-12-22: alle 7 wie erwartet (RECNUM 18099-18104 neu)
select s.recnum, s.betr, s.schl, s.text1, s.text2, s.text4, s.isocode
      ,v.iso_3166_1_alpha_2 in_rechnung, v.description iso_land
  from t065sch s
  left join v000countries v on trim(v.id) = trim(s.isocode)
 where s.sart = 'LS'
   and trim(s.schl) in ('A', 'LT', 'HR', 'EE', 'SL', 'IRAN', 'KAZ')
 order by s.schl;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Adressen mit Länderkürzel, das nicht im Länderstamm steht, mit Vorschlag (nur lesend; erwartet ca. 190 Zeilen)
--   PLZ/Ort/USt-ID/Vorwahl zur Plausibilität; '?' = von Hand entscheiden (0, 000, 009, '.', '#', Aus, Austr)
-- -------------------------------------------------------------------------------------
select a.manr, a.sart, a.adrn, trim(a.name) name, trim(a.land) land_alt
      ,case when trim(a.land) in ('d', 'De', 'de', 'DD', 'Df', 'DF', 'Deu', 'Deuts', 'GER') then 'D'
            when trim(a.land) = 'B'                       then 'BE'
            when trim(a.land) = 'CA'                      then 'CAN'
            when trim(a.land) = 'CN'                      then 'C'
            when trim(a.land) = 'cz'                      then 'CZ'
            when trim(a.land) = 'DK'                      then 'DAN'
            when trim(a.land) in ('E', 'Spani')           then 'ESP'
            when trim(a.land) = 'Fin'                     then 'FIN'
            when trim(a.land) = 'I'                       then 'IT'
            when trim(a.land) = 'Kazac'                   then 'KAZ'
            when trim(a.land) = 'LU'                      then 'L'
            when trim(a.land) in ('P', 'PT')              then 'PO'
            when trim(a.land) in ('pl', 'polen', 'Polen') then 'PL'
            when trim(a.land) in ('S', 'SE')              then 'SW'
            when trim(a.land) = 'UK'                      then 'GB'
            when trim(a.land) = 'ungar'                   then 'H'
            else '?' end vorschlag
      ,trim(a.plz) plz, trim(a.ort) ort
      ,substr(trim(a.idnr), 1, 2) ustid_land, substr(trim(a.tel), 1, 6) vorwahl
      ,case when a.fr3 = 1 then 'inaktiv' else 'aktiv' end status
  from t056ad a
 where trim(a.land) is not null
   and not exists (select 1 from t065sch s
                    where s.sart = 'LS' and trim(s.schl) = trim(a.land))
 order by vorschlag, land_alt, a.sart, a.adrn;
--   Ergebnis 2026-12-22: 193 Zeilen (181 Kunden, 11 Lieferanten, 1 Anschrift; nur Betrieb 30), alle über PLZ/Ort eindeutig.
--   Abweichend vom Kürzel: 129196 P = Polen; 104037, 337401 S = Deutschland; 11984 (009) Ungarn; 14174 (009), 33232 (Austr) Österreich;
--   37685 (Aus) Australien; übrige '#', '.', 0, 000, 009 = Deutschland.


-- -------------------------------------------------------------------------------------
-- Schritt 4: Länderkürzel in Betrieb 30 berichtigen (AutoCommit AUS; ausgeführt 2026-12-22)
--   T056AD_PLZ_ORT_LISTE läuft nur bei Änderung von PLZ/Ort, also hier nicht. DATEV merkt die Adressen vor.
-- -------------------------------------------------------------------------------------
-- 4a) Hilfstabelle mit altem und neuem Kürzel (193 Zeilen)
create table tmp_land_bs30_20261222 as
select a.manr, a.sart, a.adrn, trim(a.land) land_alt
      ,case when a.manr = 30 and a.sart = 'K' and trim(a.adrn) = '37685'               then 'AUS'
            when a.manr = 30 and a.sart = 'K' and trim(a.adrn) in ('14174', '33232')   then 'A'
            when a.manr = 30 and a.sart = 'K' and trim(a.adrn) = '11984'               then 'H'
            when a.manr = 30 and a.sart = 'K' and trim(a.adrn) = '129196'              then 'PL'
            when a.manr = 30 and a.sart = 'K' and trim(a.adrn) in ('104037', '337401') then 'D'
            when trim(a.land) in ('#', '.', '0', '000', '009', 'd', 'De', 'de', 'DD'
                                 ,'Df', 'DF', 'Deu', 'Deuts', 'GER')                   then 'D'
            when trim(a.land) = 'B'                       then 'BE'
            when trim(a.land) = 'CA'                      then 'CAN'
            when trim(a.land) = 'CN'                      then 'C'
            when trim(a.land) = 'cz'                      then 'CZ'
            when trim(a.land) = 'DK'                      then 'DAN'
            when trim(a.land) in ('E', 'Spani')           then 'ESP'
            when trim(a.land) = 'Fin'                     then 'FIN'
            when trim(a.land) = 'I'                       then 'IT'
            when trim(a.land) = 'Kazac'                   then 'KAZ'
            when trim(a.land) = 'LU'                      then 'L'
            when trim(a.land) = 'PT'                      then 'PO'
            when trim(a.land) in ('pl', 'polen', 'Polen') then 'PL'
            when trim(a.land) in ('S', 'SE')              then 'SW'
            when trim(a.land) = 'UK'                      then 'GB'
            when trim(a.land) = 'ungar'                   then 'H'
       end land_neu
  from t056ad a
 where a.manr = 30
   and trim(a.land) is not null
   and not exists (select 1 from t065sch s
                    where s.sart = 'LS' and trim(s.schl) = trim(a.land));

-- 4b) Vorschau: D 149, PL 8, IT 7, BE 5, L 4, SW 3, A/C/ESP/GB/H je 2, AUS/CAN/CZ/DAN/FIN/KAZ/PO je 1; NICHT_IM_STAMM 0
select nvl(t.land_neu, '???') land_neu, count(*) adressen
      ,sum(case when l.schl is null then 1 else 0 end) nicht_im_stamm
  from tmp_land_bs30_20261222 t
  left join (select distinct trim(s.schl) schl from t065sch s where s.sart = 'LS') l on l.schl = t.land_neu
 group by t.land_neu
 order by 2 desc, 1;

-- 4c) Sicherung (193 Zeilen)
create table t056ad_bak_20261222_30 as
select a.* from t056ad a
 where exists (select 1 from tmp_land_bs30_20261222 t
                where t.manr = a.manr and t.sart = a.sart and t.adrn = a.adrn);

-- 4d) Änderung (193 Zeilen)
update t056ad a
   set a.land = (select t.land_neu from tmp_land_bs30_20261222 t
                  where t.manr = a.manr and t.sart = a.sart and t.adrn = a.adrn)
 where exists (select 1 from tmp_land_bs30_20261222 t
                where t.manr = a.manr and t.sart = a.sart and t.adrn = a.adrn
                  and t.land_neu is not null and t.land_alt = trim(a.land));

-- 4e) Kontrolle: 193 / 193 / 0 -> commit; sonst rollback;
select (select count(*) from tmp_land_bs30_20261222)                          adressen
      ,(select count(*) from tmp_land_bs30_20261222 t
          join t056ad a on a.manr = t.manr and a.sart = t.sart and a.adrn = t.adrn
         where trim(a.land) = t.land_neu)                                     richtig
      ,(select count(*) from t056ad a
         where trim(a.land) is not null
           and not exists (select 1 from t065sch s
                            where s.sart = 'LS' and trim(s.schl) = trim(a.land))) noch_falsch
  from dual;


-- -------------------------------------------------------------------------------------
-- Schritt 5: ISOCODE im Länderstamm von zwei- auf dreistellig umstellen (Vorgabe Benutzer 2026-12-22: muss dreistellig sein)
--   Dreistellig = V000COUNTRIES.ID, so wie SHCWare es selbst speichert (DEU, AUT). Sicherung: T065SCH_BAK_20261222 aus 2b.
-- -------------------------------------------------------------------------------------
-- 5a) Vorschau (38 Zeilen, ISO_NEU überall gefüllt und gleich ISO3)
select trim(s.schl) kuerzel, trim(s.text4) land, trim(s.isocode) iso_alt
      ,trim(v.id) iso_neu, trim(v.iso_3166_1_alpha_3) iso3, trim(v.description) iso_land
  from t065sch s
  left join v000countries v on trim(v.iso_3166_1_alpha_2) = trim(s.isocode)
 where s.sart = 'LS'
   and nvl(length(trim(s.isocode)), 0) <> 3
 order by s.schl;

-- 5b) Änderung (38 Zeilen, AutoCommit AUS)
update t065sch s
   set s.isocode = (select trim(v.id) from v000countries v
                     where trim(v.iso_3166_1_alpha_2) = trim(s.isocode))
 where s.sart = 'LS'
   and length(trim(s.isocode)) = 2
   and exists (select 1 from v000countries v
                where trim(v.iso_3166_1_alpha_2) = trim(s.isocode)
                  and trim(v.id) is not null);

-- 5c) Kontrolle: 48 / 48 / 0 / 0 / 38 -> commit; sonst rollback;
select count(*) laender
      ,sum(case when length(trim(s.isocode)) = 3 then 1 else 0 end)                      dreistellig
      ,sum(case when v.id is null then 1 else 0 end)                                     unbekannt
      ,sum(case when trim(v.iso_3166_1_alpha_2) <> trim(s.text2) then 1 else 0 end)      falsches_land
      ,sum(case when b.schl is not null and trim(b.isocode) <> trim(s.isocode)
                then 1 else 0 end)                                                       geaendert
  from t065sch s
  left join v000countries v on trim(v.id) = trim(s.isocode)
  left join t065sch_bak_20261222 b on b.sart = s.sart and b.betr = s.betr and b.schl = s.schl
 where s.sart = 'LS';
