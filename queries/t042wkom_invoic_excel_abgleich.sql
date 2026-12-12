-- =====================================================================================
-- Zweck   : Kundenstamm aus einer Excel-Liste pflegen:
--           T056AD.ERGB (Name2), NAME3, NAME4, KULI (Lieferantennr.)
--           T042WKOM Rechnungsmail ART = 'Invoic' (nur Adresse, PERSNR = 0; keine Ansprechpartner)
--           T337INFP ZUGFeRD (INFOKZ 'S13') und LNR (INFOKZ 'LNR')
--           dazu: KommKz (TELKZ) der Kommunikationsart 'Lager' auf 'E' (e-mail)
-- Mandant : SHC / KBS (MANR = 46)
-- Geprüft : 2026-12-11 (Excel „Pflege EMAIL Invoic - 07-12-2026“ von Mario Krancher,
--           5.018 Kunden: 411 × T056AD, 1.858 Invoic neu / 3 geändert, 145 × Lager-KommKz,
--           1.799 × S13 neu / 1 gelöscht, LNR 43 gelöscht / 52 geändert / 54 neu;
--           Vorschau nach der Änderung überall 0)
--
-- ACHTUNG : Ändert Produktivdaten! Nur auf ausdrücklichen Wunsch, Schritt für Schritt,
--           AutoCommit in PL/SQL Developer AUS. Datum 20261211 jeweils ersetzen.
-- Regeln  : leere Excel-Zelle = Wert löschen (NAME4: ' ', Pflichtfeld; Invoic/S13/LNR: Zeile
--           löschen). Löschungen in Namensfeldern vorher einzeln mit dem Kunden klären (siehe
--           schema/NOTES.md, „Stolperfallen beim Excel-Import“).
-- Excel   : Zeile 1/2 = Tabelle/Spalte (T056ADK = T056AD mit SART 'K'); Spalte „KommKz.“ wird
--           nicht gebraucht (Invoic immer TELKZ 'E'). Mails vorher bereinigen (Punkt am Ende,
--           Leerzeichen, mehrere Adressen in einer Zelle → beim Kunden nachfragen).
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand Invoic / Lager (FOLGE und TELKZ je Art)
--            2026-12-11: Invoic nur FOLGE 13, Lager nur FOLGE 8
-- -------------------------------------------------------------------------------------
select w.sart, w.art, w.folge, nvl(w.telkz, '-') telkz
      ,case when regexp_like(trim(w.nr), '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
            then 'Mail ok' else 'keine/ungueltige Mail' end pruefung
      ,count(*) anzahl, min(w.adrn) bsp_adrn, min(w.nr) bsp_nr
  from t042wkom w
 where w.manr = 46 and w.persnr = 0
   and upper(w.art) in ('INVOIC', 'LAGER')
 group by w.sart, w.art, w.folge, nvl(w.telkz, '-')
         ,case when regexp_like(trim(w.nr), '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
               then 'Mail ok' else 'keine/ungueltige Mail' end
 order by 1, 2, 3, 4, 5;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle; Importdatei mit allen Zellen als Text, A2:I… per Strg+V ins Grid
--            (select t.*, t.rowid … → Schloss → erste ADRN-Zelle markieren → Strg+V → Haken → commit)
-- -------------------------------------------------------------------------------------
create table tmp_kd_invoic_20261211 (
   adrn     varchar2(8)
  ,name     varchar2(100)
  ,ergb     varchar2(35)
  ,name3    varchar2(35)
  ,name4    varchar2(35)
  ,mail     varchar2(60)
  ,kuli     varchar2(20)
  ,zugferd  varchar2(1)
  ,lnr      varchar2(1000)
);

select count(*) anzahl, count(distinct adrn) versch_adrn, count(mail) mit_mail
      ,count(kuli) mit_kuli, count(zugferd) mit_zugferd, count(lnr) mit_lnr
      ,max(length(name)) max_len_name
  from tmp_kd_invoic_20261211;


-- -------------------------------------------------------------------------------------
-- Schritt 3: Kunden vorhanden? Namen gleich? (Namen werden nicht geändert, nur Kontrolle)
-- -------------------------------------------------------------------------------------
select x.adrn, x.name name_excel, t.name name_shcware, t.fr3 inaktiv
      ,case when t.adrn is null then 'NICHT GEFUNDEN'
            when upper(trim(t.name)) <> upper(trim(x.name)) then 'Name abweichend'
            else 'inaktiv' end hinweis
  from tmp_kd_invoic_20261211 x
  left join t056ad t on t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn
 where t.adrn is null
    or upper(trim(t.name)) <> upper(trim(x.name))
    or trim(t.fr3) = '1'
 order by 5, 1;


-- -------------------------------------------------------------------------------------
-- Schritt 4: Vorschau je Feld (vor UND nach der Änderung; danach alles 0 außer unveraendert)
-- -------------------------------------------------------------------------------------
with v as (
  select x.adrn
        ,trim(x.ergb)  x_ergb,  trim(t.ergb)  d_ergb
        ,trim(x.name3) x_name3, trim(t.name3) d_name3
        ,trim(x.name4) x_name4, trim(t.name4) d_name4
        ,trim(x.kuli)  x_kuli,  trim(t.kuli)  d_kuli
        ,trim(x.mail)  x_mail
        ,(select max(trim(w.nr)) from t042wkom w
           where w.manr = 46 and w.sart = 'K' and w.adrn = x.adrn
             and w.persnr = 0 and w.art = 'Invoic')                      d_mail
        ,trim(x.zugferd) x_s13
        ,(select max(trim(u.inhalt1)) from t337infp u
           where u.manr = 46 and u.sart = 'KND' and u.sart56 = 'K'
             and u.infokz = 'S13' and u.adrn = x.adrn)                   d_s13
        ,trim(x.lnr) x_lnr
        ,(select max(trim(u.inhalt1)) from t337infp u
           where u.manr = 46 and u.sart = 'KND' and u.sart56 = 'K'
             and u.infokz = 'LNR' and u.adrn = x.adrn)                   d_lnr
    from tmp_kd_invoic_20261211 x
    join t056ad t on t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn
), w as (
            select '1 ERGB'   feld, adrn, x_ergb  x, d_ergb  d from v
  union all select '2 NAME3'  feld, adrn, x_name3 x, d_name3 d from v
  union all select '3 NAME4'  feld, adrn, x_name4 x, d_name4 d from v
  union all select '4 KULI'   feld, adrn, x_kuli  x, d_kuli  d from v
  union all select '5 INVOIC' feld, adrn, x_mail  x, d_mail  d from v
  union all select '6 S13'    feld, adrn, x_s13   x, d_s13   d from v
  union all select '7 LNR'    feld, adrn, x_lnr   x, d_lnr   d from v
)
select w.feld
      ,sum(case when w.x is null     and w.d is not null                then 1 else 0 end) wuerde_geloescht
      ,sum(case when w.x is not null and w.d is not null and w.x <> w.d then 1 else 0 end) wuerde_geaendert
      ,sum(case when w.x is not null and w.d is null                    then 1 else 0 end) neu
      ,sum(case when w.x = w.d or (w.x is null and w.d is null)         then 1 else 0 end) unveraendert
  from w
 group by w.feld
 order by w.feld;

-- Schritt 4a: Details je Kunde (alt → neu), als CSV exportieren und auswerten
--   (v wie oben, aber mit t.name und den Spalten als *_alt / *_neu)
-- select v.* from v
--  where nvl(ergb_alt ,'#') <> nvl(ergb_neu ,'#') or nvl(name3_alt,'#') <> nvl(name3_neu,'#')
--     or nvl(name4_alt,'#') <> nvl(name4_neu,'#') or nvl(kuli_alt ,'#') <> nvl(kuli_neu ,'#')
--     or nvl(lnr_alt  ,'#') <> nvl(lnr_neu  ,'#')
--     or (mail_alt is not null and nvl(mail_neu,'#') <> mail_alt)
--     or (s13_alt  is not null and nvl(s13_neu ,'#') <> s13_alt)
--  order by v.adrn;


-- -------------------------------------------------------------------------------------
-- Schritt 5: Hilfstabelle nach Rücksprache korrigieren (Beispiele aus dem Lauf 2026-12-11)
-- -------------------------------------------------------------------------------------
-- Name2 behalten, wenn Excel leer und SHCWare-Wert keine GLN-/VAT-Nummer ist (106 Kunden)
update tmp_kd_invoic_20261211 x
   set x.ergb = (select trim(t.ergb) from t056ad t
                  where t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn)
 where trim(x.ergb) is null
   and exists (select 1 from t056ad t
                where t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn
                  and trim(t.ergb) is not null
                  and not regexp_like(upper(trim(t.ergb)), '^(GLN|VAT)'));

-- Name3 bei einzelnen Kunden behalten (Liste nach Rücksprache)
-- update tmp_kd_invoic_20261211 x
--    set x.name3 = (select trim(t.name3) from t056ad t
--                    where t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn)
--  where x.adrn in ('…');

-- Sonderzeichen, die beim Einfügen verfälscht wurden: SHCWare-Wert übernehmen
-- update tmp_kd_invoic_20261211 x
--    set x.ergb = (select trim(t.ergb) from t056ad t
--                   where t.manr = 46 and t.sart = 'K' and t.adrn = x.adrn)
--  where x.adrn = '…';

-- Zahlendreher Transgourmet (47 Kunden)
update tmp_kd_invoic_20261211 x
   set x.kuli = case when trim(x.kuli) = '1014568' then '1014658' else x.kuli end
      ,x.lnr  = case when trim(x.lnr)  = '1014568' then '1014658' else x.lnr  end
 where trim(x.kuli) = '1014568' or trim(x.lnr) = '1014568';

commit;   -- nur Hilfstabelle


-- -------------------------------------------------------------------------------------
-- Schritt 6: Sicherung
-- -------------------------------------------------------------------------------------
create table t056ad_bak_20261211 as
select t.* from t056ad t
 where t.manr = 46 and t.sart = 'K'
   and t.adrn in (select adrn from tmp_kd_invoic_20261211);

create table t042wkom_bak_20261211 as
select w.* from t042wkom w
 where w.manr = 46 and (w.art = 'Invoic' or upper(w.art) = 'LAGER');

create table t337infp_bak_20261211 as
select u.* from t337infp u
 where u.manr = 46 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz in ('S13', 'LNR')
   and u.adrn in (select adrn from tmp_kd_invoic_20261211);


-- -------------------------------------------------------------------------------------
-- Schritt 7: Änderungen (AutoCommit AUS, alles im selben Fenster, danach Schritt 4 + 8)
-- -------------------------------------------------------------------------------------
-- 7a) T056AD
update t056ad t
   set (t.ergb, t.name3, t.name4, t.kuli) =
       (select trim(x.ergb), trim(x.name3), nvl(trim(x.name4), ' '), trim(x.kuli)
          from tmp_kd_invoic_20261211 x where x.adrn = t.adrn)
 where t.manr = 46 and t.sart = 'K'
   and exists (select 1 from tmp_kd_invoic_20261211 x
                where x.adrn = t.adrn
                  and (   nvl(trim(x.ergb) ,'#') <> nvl(trim(t.ergb) ,'#')
                       or nvl(trim(x.name3),'#') <> nvl(trim(t.name3),'#')
                       or nvl(trim(x.name4),'#') <> nvl(trim(t.name4),'#')
                       or nvl(trim(x.kuli) ,'#') <> nvl(trim(t.kuli) ,'#')));

-- 7b) Invoic löschen, wenn Excel leer
delete from t042wkom w
 where w.manr = 46 and w.sart = 'K' and w.persnr = 0 and w.art = 'Invoic'
   and exists (select 1 from tmp_kd_invoic_20261211 x
                where x.adrn = w.adrn and trim(x.mail) is null);

-- 7c) Invoic ändern (Mail und KommKz gemeinsam setzen, Trigger T042WKOM_TELNR)
update t042wkom w
   set (w.nr, w.telkz) =
       (select trim(x.mail), 'E' from tmp_kd_invoic_20261211 x where x.adrn = w.adrn)
 where w.manr = 46 and w.sart = 'K' and w.persnr = 0 and w.art = 'Invoic'
   and exists (select 1 from tmp_kd_invoic_20261211 x
                where x.adrn = w.adrn and trim(x.mail) is not null
                  and (trim(x.mail) <> nvl(trim(w.nr),'#') or nvl(w.telkz,'#') <> 'E'));

-- 7d) Invoic neu (FOLGE 13, KommKz E; RECNUM setzt der Trigger)
insert into t042wkom (manr, sart, adrn, persnr, kenn, art, nr, folge, telkz, telnr)
select 46, 'K', x.adrn, 0, 'K', 'Invoic', trim(x.mail), 13, 'E', ' '
  from tmp_kd_invoic_20261211 x
 where trim(x.mail) is not null
   and not exists (select 1 from t042wkom w
                    where w.manr = 46 and w.sart = 'K' and w.adrn = x.adrn
                      and w.persnr = 0 and w.art = 'Invoic');

-- 7e) Lager / übrige Invoic: KommKz E (alle Adressen, auch Lieferanten)
update t042wkom w
   set w.telkz = 'E'
 where w.manr = 46 and w.persnr = 0
   and (upper(w.art) = 'LAGER' or w.art = 'Invoic')
   and nvl(w.telkz,'#') <> 'E';

-- 7f/g) ZUGFeRD (S13): löschen bzw. ändern/anlegen  –  7h/i) LNR genauso mit INFOKZ 'LNR', x.lnr
delete from t337infp u
 where u.manr = 46 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'S13'
   and exists (select 1 from tmp_kd_invoic_20261211 x
                where x.adrn = u.adrn and trim(x.zugferd) is null);

merge into t337infp u
using (select adrn, trim(zugferd) wert from tmp_kd_invoic_20261211
        where trim(zugferd) is not null) x
   on (u.sart = 'KND' and u.infokz = 'S13' and u.manr = 46 and u.sart56 = 'K' and u.adrn = x.adrn)
 when matched then
      update set u.inhalt1 = x.wert where nvl(trim(u.inhalt1),'#') <> x.wert
 when not matched then
      insert (sart, infokz, manr, sart56, adrn, inhalt1)
      values ('KND', 'S13', 46, 'K', x.adrn, x.wert);

delete from t337infp u
 where u.manr = 46 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'LNR'
   and exists (select 1 from tmp_kd_invoic_20261211 x
                where x.adrn = u.adrn and trim(x.lnr) is null);

merge into t337infp u
using (select adrn, trim(lnr) wert from tmp_kd_invoic_20261211
        where trim(lnr) is not null) x
   on (u.sart = 'KND' and u.infokz = 'LNR' and u.manr = 46 and u.sart56 = 'K' and u.adrn = x.adrn)
 when matched then
      update set u.inhalt1 = x.wert where nvl(trim(u.inhalt1),'#') <> x.wert
 when not matched then
      insert (sart, infokz, manr, sart56, adrn, inhalt1)
      values ('KND', 'LNR', 46, 'K', x.adrn, x.wert);


-- -------------------------------------------------------------------------------------
-- Schritt 8: Prüfung (zusätzlich zu Schritt 4) → nur TELKZ 'E' erwartet; dann commit;
--            sonst rollback;  Danach 1–2 Kunden im SHCWare kontrollieren.
--            Hilfstabelle danach löschen, Sicherungen einige Wochen behalten.
-- -------------------------------------------------------------------------------------
select w.sart, w.art, nvl(w.telkz, '-') telkz, count(*) anzahl
  from t042wkom w
 where w.manr = 46 and w.persnr = 0
   and (w.art = 'Invoic' or upper(w.art) = 'LAGER')
 group by w.sart, w.art, nvl(w.telkz, '-')
 order by 1, 2, 3;
