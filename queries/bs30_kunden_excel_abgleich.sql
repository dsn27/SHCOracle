-- =====================================================================================
-- Zweck   : Kundenstamm Betrieb 30 aus der Excel „BSM_Master_final_3“ pflegen (Mail, E-Rechnungs-Adresse, Leitweg-ID,
--           USt-ID, Steuernummer, Land, ZUGFeRD)
-- Mandant : BS, NUR MANR = 30. Betrieb 70 hat dieselben Kundennummern für ANDERE Kunden -> MANR = 30 nie weglassen!
-- Status  : abgeschlossen 2026-12-23 (Endkontrolle Schritt 10 ok). Danach TMP_KD_BS30_20261223 löschen, *_BAK_20261223 einige Wochen behalten.
-- Vorlage : queries/bs70_kunden_excel_abgleich.sql (gleicher Ablauf, Betrieb 70)
-- Excel   : 32.479 Kunden (Anrede überall „Firma“), 22.708 davon ohne jede Angabe außer Name/Land. Gefüllt: EMAIL1 8.735,
--           MAIL_INVOIC 2.847, LEITWEG_ID 2.875 (2.824 '.'), UST_IDNR 6.666 (1.201 '.'), STEUERNUMMER 3.743 (2.384 '.'),
--           Z_ZUGFERD 2.850 (2.831 J, 19 N). Alle Mailadressen formal in Ordnung.
-- Regeln  : wie Betrieb 70: '.' ist ein echter Wert und wird übernommen, AUCH bei der USt-ID (Benutzer 2026-12-23);
--           vorhandene Steuernummern nie ersetzen, leere Zellen löschen nichts, KommKz immer 'E'.
--           ZUGFeRD 'J' ohne Rechnungsmail: immer EMAIL1 als INVOIC nehmen (Benutzer 2026-12-23) -> 348172, 370977.
--           Ausnahme 325910: KEINE INVOIC anlegen (EMAIL1 gehört zu fremder Domain; Benutzer 2026-12-23), ZUGFeRD bleibt J.
-- Korrigiert (Importdatei v3): 44 Länderkürzel; 9 USt-IDs: 113374, 27496, 27498, 27730, 29573 (fehlende Stelle), 28361 (BG -> GB),
--           28410 (PI -> IT), 366389 (CH -> CHE), 358715 (IE, Prüfbuchstabe J ergänzt). Prüfziffer aller 5.374 DE-Nummern ist gültig.
--           Nicht herleitbar, bleiben wie in der Excel: 28544 (FR, eine Stelle fehlt), 306444 (DK, eine Stelle zu viel).
--           EMAIL1 der Excel -> T042WKOM ART 'E-MAIL' (Benutzer 2026-12-23), nicht 'email1' wie in Betrieb 70.
--           Anrede (Excel überall „Firma“) mit übernehmen = T056AD.ANRS 'Fa' (Benutzer 2026-12-23), Schlüsseltabelle T057ANR; Schritt 4.
--           99559, 87550 NICHT übernehmen: in SHCWare steht ein anderer Kunde als in der Excel (Benutzer 2026-12-23).
--           Bestätigt nach Durchsicht der Liste (Benutzer 2026-12-23): '.' in der Excel überschreibt auch vorhandene USt-IDs (31) und Leitweg-IDs (9).
--           Anrede Herr/Frau/Dr. (183 Kunden) bleibt, nur leere und unbekannte Kürzel wurden 'Fa'.
-- Offen   : - Land leer bei 28506, 323892 (APO), 361886 (Brit. Jungferninseln), 367066 -> SHCWare unverändert
--           - Kommentare „ZU TUN“ in der Excel (14 USt-ID, 2 Name): beim Kunden/Kollegen nachfragen
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand (nur lesend)
--   Ergebnis 2026-12-23: 195.517 Kunden (1.620 inaktiv); 6/6 Stichproben-Namen gleich. LAND 147.874 leer; IDNR 2.499 gefüllt, 5 Punkte;
--   REFNR 1.032 gefüllt, 94 Punkte; LEITWEGID 49 gefüllt, 100 Punkte. INVOIC 97 (Folge 13; 4 davon mit falschem KommKz).
--   ZUGFeRD: T337INFP 'ZUG' J/N, 60 Einträge. T679ERK: 122 M, 81 XR.
--   Mail am Kunden: ART 'E-MAIL', FOLGE 6 (rund 25.000), daneben FOLGE 0 (4.090 gefüllt, 85.021 mit leerer NR).
--   'email1' (Betrieb 70) gibt es in Betrieb 30 NICHT -> 'E-MAIL' (Benutzer 2026-12-23).
-- -------------------------------------------------------------------------------------
with k as (
  select a.adrn, a.fr3, trim(a.anrs) anrs, trim(a.name) name, trim(a.land) land, trim(a.idnr) idnr
        ,trim(a.refnr) refnr, trim(a.leitwegid) leitwegid, trim(a.kuli) kuli
    from t056ad a
   where a.manr = 30 and a.sart = 'K'
), f as (
            select adrn, 'LAND'      feld, land      wert from k
  union all select adrn, 'IDNR'      feld, idnr      wert from k
  union all select adrn, 'REFNR'     feld, refnr     wert from k
  union all select adrn, 'LEITWEGID' feld, leitwegid wert from k
  union all select adrn, 'KULI'      feld, kuli      wert from k
), e as (
  select '0 Stichprobe' bereich, k.adrn merkmal, 1 anzahl, 1 kunden, k.name bsp_von, k.land bsp_bis
    from k
   where trim(k.adrn) in ('100023', '100035', '100090', '29573', '306447', '364194')
  union all
  select '1 Kunden', case when k.fr3 = 1 then 'inaktiv' else 'aktiv' end
        ,count(*), count(distinct k.adrn), min(k.adrn), max(k.adrn)
    from k
   group by case when k.fr3 = 1 then 'inaktiv' else 'aktiv' end
  union all
  select '2 Anrede', 'ANRS = ' || k.anrs
        ,count(*), count(distinct k.adrn), min(k.name), max(k.name)
    from k
   group by 'ANRS = ' || k.anrs
  union all
  select '3 T056AD', f.feld || case when f.wert is null then ': leer' when f.wert = '.' then ': Punkt' else ': gefuellt' end
        ,count(*), count(distinct f.adrn), min(f.wert), max(f.wert)
    from f
   group by f.feld || case when f.wert is null then ': leer' when f.wert = '.' then ': Punkt' else ': gefuellt' end
  union all
  select '4 T042WKOM Mail'
        ,w.art || ' / Folge ' || w.folge || ' / Kenn ' || w.kenn || ' / Kz ' || w.telkz
               || case when w.persnr = 0 then ' / Kunde' else ' / Ansprechpartner' end
               || case when trim(w.nr) is null then ' / NR leer' end
        ,count(*), count(distinct w.adrn), min(w.nr), max(w.nr)
    from t042wkom w
   where w.manr = 30 and w.sart = 'K'
     and (w.nr like '%@%' or upper(w.art) like '%MAIL%' or upper(w.art) = 'INVOIC')
   group by w.art || ' / Folge ' || w.folge || ' / Kenn ' || w.kenn || ' / Kz ' || w.telkz
               || case when w.persnr = 0 then ' / Kunde' else ' / Ansprechpartner' end
               || case when trim(w.nr) is null then ' / NR leer' end
  union all
  select '5 T337INFP', u.infokz || ' = ' || i.label
        ,count(*), count(distinct u.adrn), substr(min(u.inhalt1), 1, 60), substr(max(u.inhalt1), 1, 60)
    from t337infp u
    left join t335info i on i.sart = u.sart and i.infokz = u.infokz
   where u.manr = 30 and u.sart = 'KND' and u.sart56 = 'K'
   group by u.infokz || ' = ' || i.label
  union all
  select '6 T679ERK', 'Art ' || r.art
        ,count(*), count(distinct r.kdnr), substr(min(r.mail), 1, 60), substr(max(r.mail), 1, 60)
    from t679erk r
   where r.manr = 30
   group by 'Art ' || r.art
)
select user schema_name, e.*
  from e
 order by e.bereich, e.merkmal;


-- -------------------------------------------------------------------------------------
-- Schritt 2: Hilfstabelle; Import der CSV (Semikolon, Windows-1252) per Text-Importer
--   Importdatei: Länderkürzel schon auf den Länderstamm umgestellt (B->BE, DK->DAN, I->IT, E->ESP, P->PO, S->SW, IRL->IE, CN->C,
--   BG->BUL, CDN->CAN; 129196 P->PL); RO, ZA, M unverändert (fehlen im Stamm). Anführungszeichen im Namen durch ' ersetzt. Sonst wie Excel.
-- -------------------------------------------------------------------------------------
create table tmp_kd_bs30_20261223 (
   adrn       varchar2(8) primary key
  ,name       varchar2(100)
  ,land       varchar2(5)
  ,mail_kd    varchar2(100)
  ,mail_rech  varchar2(100)
  ,leitwegid  varchar2(30)
  ,idnr       varchar2(40)
  ,refnr      varchar2(26)
  ,zugferd    varchar2(1)
);

-- Import 2026-12-23: 32.479 Zeilen, aber Inhalt der ursprünglichen Excel (MAIL_RECH 2847, alte Länderkürzel) -> Korrekturen nachziehen, danach = v3
-- USt-IDs (9 Zeilen)
update tmp_kd_bs30_20261223 x
   set x.idnr = decode(x.adrn, '113374', 'ATU52030001',  '27496',  'BE0418467896'
                             , '27498',  'BE0418467896', '27730',  'BE0451589141'
                             , '29573',  'BE0407651012', '28361',  'GB532400200'
                             , '28410',  'IT00227620937', '358715', 'IE4695141J'
                             , '366389', 'CHE108114748')
 where x.adrn in ('113374', '27496', '27498', '27730', '29573', '28361', '28410', '358715', '366389');

-- ZUGFeRD ohne Rechnungsmail: Adresse aus EMAIL1 (2 Zeilen)
update tmp_kd_bs30_20261223 x
   set x.mail_rech = x.mail_kd
 where x.adrn in ('348172', '370977')
   and x.mail_rech is null;

commit;

-- Länderkürzel (44 Zeilen)
update tmp_kd_bs30_20261223 x
   set x.land = case when x.adrn = '129196' then 'PL'
                     else decode(x.land, 'B', 'BE', 'DK', 'DAN', 'I', 'IT', 'E', 'ESP', 'S', 'SW'
                                       , 'P', 'PO', 'IRL', 'IE', 'CN', 'C', 'BG', 'BUL', 'CDN', 'CAN') end
 where x.land in ('B', 'DK', 'I', 'E', 'S', 'P', 'IRL', 'CN', 'BG', 'CDN');

commit;

-- Kontrolle (Importdatei v3): 32479 / 32475 / 8735 / 2849 / 2875 / 6666 / 3743 / 2850 / 1201 / 0 / ? / 3
select count(*) zeilen, count(x.land) land, count(x.mail_kd) mail_kd, count(x.mail_rech) mail_rech
      ,count(x.leitwegid) leitweg, count(x.idnr) ustid, count(x.refnr) steuernr, count(x.zugferd) zugferd
      ,sum(case when x.idnr = '.' then 1 else 0 end) ustid_punkt
      ,sum(case when t.adrn is null then 1 else 0 end) nicht_in_shcware
      ,sum(case when upper(trim(replace(t.name, '"', ''''))) <> upper(trim(x.name)) then 1 else 0 end) name_abweichend
      ,sum(case when l.schl is null and x.land is not null then 1 else 0 end) land_nicht_im_stamm
  from tmp_kd_bs30_20261223 x
  left join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
  left join (select distinct trim(s.schl) schl from t065sch s where s.sart = 'LS') l on l.schl = x.land;
--   Ergebnis 2026-12-23 (vor der Länderkorrektur): 32479/32475/8735/2849/2875/6666/3743/2850/1201/0, NAME_ABWEICHEND 33, LAND_NICHT_IM_STAMM 47

-- Abweichende Namen und unklare Länder (nur lesend; erwartet ca. 30 Zeilen)
select x.adrn, x.name name_excel, trim(t.name) name_shcware
      ,trim(t.plz) plz, trim(t.ort) ort, x.land land_excel, trim(t.land) land_shcware
      ,case when trim(x.mail_kd || x.mail_rech || x.leitwegid || x.idnr || x.refnr || x.zugferd) is null
            then 'nein' else 'ja' end hat_daten
  from tmp_kd_bs30_20261223 x
  join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
 where upper(trim(replace(t.name, '"', ''''))) <> upper(trim(replace(x.name, '"', '''')))
    or x.land in ('RO', 'ZA', 'M')
    or x.land is null
 order by x.adrn;
--   Ergebnis 2026-12-23: 28 Zeilen; abweichende Namen meist nur Zeichensatz (´), echte Abweichung nur 99559 und 87550.
--   115702 M = Malta (Swieqi), 27701 RO = Rumänien, 152975 ZA = Südafrika -> Länder im Stamm anlegen:

-- Länder M, RO, ZA anlegen (3 Zeilen, AutoCommit AUS; Prüfung Vorlage: bs_laenderstamm_pruefen.sql Schritt 2)
insert into t065sch (sart, betr, schl, text1, text2, text3, text4
                    ,zahl1, zahl2, zahl3, schalt1, schalt2, schalt3, schalt4
                    ,datum1, datum2, datum3, frei, isocode)
select p.sart, p.betr, n.schl, n.schl, n.iso2, p.text3, n.name
      ,p.zahl1, p.zahl2, p.zahl3, p.schalt1, p.schalt2, p.schalt3, p.schalt4
      ,p.datum1, p.datum2, p.datum3, p.frei, trim(v.id)
  from (          select 'M' schl, 'MT' iso2, 'Malta' name from dual
        union all select 'RO',     'RO',      'Rumänien'   from dual
        union all select 'ZA',     'ZA',      'Südafrika'  from dual) n
  join t065sch p on p.sart = 'LS' and p.betr = 0 and trim(p.schl) = 'PL'
  join v000countries v on trim(v.iso_3166_1_alpha_2) = n.iso2
 where not exists (select 1 from t065sch s
                    where s.sart = 'LS' and s.betr = 0 and trim(s.schl) = n.schl);

-- Kontrolle: M=MT, RO=RO, ZA=ZA -> commit; sonst rollback;
select s.recnum, s.schl, s.text2, s.text4, s.isocode, v.iso_3166_1_alpha_2 in_rechnung, v.description iso_land
  from t065sch s
  left join v000countries v on trim(v.id) = trim(s.isocode)
 where s.sart = 'LS' and trim(s.schl) in ('M', 'RO', 'ZA')
 order by s.schl;

-- 99559 und 87550 herausnehmen (2 Zeilen); danach 32477 Zeilen, LAND 32473, MAIL_KD 8734, USTID 6665, übrige Zahlen gleich
delete from tmp_kd_bs30_20261223 where adrn in ('99559', '87550');
commit;

-- Länder prüfen: Excel weicht von SHCWare ab, Ausland neu, Land fehlt oder USt-ID passt nicht zu D (nur lesend)
select x.adrn, x.name, x.land land_excel, trim(t.land) land_shcware
      ,trim(t.plz) plz, trim(t.ort) ort, substr(x.idnr, 1, 2) ustid_land
  from tmp_kd_bs30_20261223 x
  join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
 where (trim(t.land) is not null and nvl(x.land, '#') <> decode(trim(t.land), 'DE', 'D', trim(t.land)))
    or (trim(t.land) is null and nvl(x.land, '#') <> 'D')
    or nvl(x.land, '#') in ('RO', 'ZA', 'M')
    or (x.idnr <> '.' and x.land = 'D' and substr(x.idnr, 1, 2) <> 'DE')
 order by x.land, x.adrn;


-- -------------------------------------------------------------------------------------
-- Schritt 3: In welcher FOLGE steht die Kundenmail 'E-MAIL' heute? (nur lesend; FOLGE gehört zum PK, 0 und 6 kommen vor)
--   Ergebnis 2026-12-23 (FOLGE 6 / FOLGE 0): gleich/fehlt 3913, fehlt/fehlt 3443 (davon 1 mit anderer Folge), anders/fehlt 607, fehlt/gleich 380,
--   fehlt/leer 349, fehlt/anders 41, leer/fehlt 1 = 8734. Niemand hat beide Folgen -> vorhandene Zeile ändern (Folge bleibt), sonst FOLGE 6 neu.
-- -------------------------------------------------------------------------------------
with m as (
  select w.adrn
        ,max(case when w.folge = 6 then nvl(trim(w.nr), '(leer)') end)            nr6
        ,max(case when w.folge = 0 then nvl(trim(w.nr), '(leer)') end)            nr0
        ,max(case when w.folge not in (0, 6) then nvl(trim(w.nr), '(leer)') end)  nr_sonst
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K' and w.art = 'E-MAIL'
   group by w.adrn
), v as (
  select x.adrn, lower(trim(x.mail_kd)) neu, lower(m.nr6) nr6, lower(m.nr0) nr0, m.nr_sonst
    from tmp_kd_bs30_20261223 x
    left join m on m.adrn = x.adrn
   where x.mail_kd is not null
)
select case when v.nr6 is null then 'fehlt' when v.nr6 = '(leer)' then 'leer'
            when v.nr6 = v.neu then 'gleich' else 'anders' end folge_6
      ,case when v.nr0 is null then 'fehlt' when v.nr0 = '(leer)' then 'leer'
            when v.nr0 = v.neu then 'gleich' else 'anders' end folge_0
      ,count(*) kunden, count(v.nr_sonst) andere_folge, min(v.adrn) bsp_kunde
  from v
 group by case when v.nr6 is null then 'fehlt' when v.nr6 = '(leer)' then 'leer'
               when v.nr6 = v.neu then 'gleich' else 'anders' end
         ,case when v.nr0 is null then 'fehlt' when v.nr0 = '(leer)' then 'leer'
               when v.nr0 = v.neu then 'gleich' else 'anders' end
 order by 3 desc;


-- -------------------------------------------------------------------------------------
-- Schritt 4: Welche Anrede haben die Excel-Kunden heute? (nur lesend)
--   Ergebnis 2026-12-23: Fa 28.070; ohne Bedenken auf 'Fa' (4.224): leer 3.837, AH 212, Fi 122, FA 39, AU 5, F 3, fa 3, 12 2, Me 1
--   (alle ohne Eintrag in T057ANR). Personen (185): He 113, Fr 35, HD 16, FD 10, Hr 5, FR 3, HE 2, FH 1 -> Entscheidung Benutzer offen.
-- -------------------------------------------------------------------------------------
with a as (
  select trim(t.anrs) anrs, x.name
        ,case when x.mail_rech is not null or x.idnr is not null then 1 else 0 end wichtig
    from tmp_kd_bs30_20261223 x
    join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
), r as (
  select trim(s.anrs) anrs, max(trim(s.anrd)) anrd
    from t057anr s
   group by trim(s.anrs)
)
select a.anrs anrede_heute, r.anrd bedeutung
      ,count(*) kunden, sum(a.wichtig) mit_ustid_o_rechmail
      ,min(a.name) bsp_name_1, max(a.name) bsp_name_2
  from a
  left join r on r.anrs = a.anrs
 group by a.anrs, r.anrd
 order by 3 desc;


-- -------------------------------------------------------------------------------------
-- Schritt 5: Vorschau je Feld (nur lesend)
-- -------------------------------------------------------------------------------------
with em as (
  select w.adrn, count(*) anz, max(trim(w.nr)) nr
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K' and w.art = 'E-MAIL'
   group by w.adrn
), iv as (
  select w.adrn, count(*) anz, max(trim(w.nr)) nr
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K' and upper(w.art) = 'INVOIC'
   group by w.adrn
), v as (
  select x.adrn
        ,trim(x.mail_kd)   x_em,   em.nr             d_em
        ,trim(x.mail_rech) x_iv,   iv.nr             d_iv
        ,trim(x.leitwegid) x_leit, trim(t.leitwegid) d_leit
        ,trim(x.idnr)      x_idnr, trim(t.idnr)      d_idnr
        ,trim(x.refnr)     x_ref,  trim(t.refnr)     d_ref
        ,trim(x.zugferd)   x_zug,  trim(u.inhalt1)   d_zug
        ,trim(x.land)      x_land, trim(t.land)      d_land
        ,case when upper(trim(t.anrs)) in ('HE', 'HR', 'FR', 'HD', 'FD', 'FH', 'HF') then null
              else 'Fa' end x_anr, trim(t.anrs) d_anr
    from tmp_kd_bs30_20261223 x
    join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
    left join em on em.adrn = x.adrn
    left join iv on iv.adrn = x.adrn
    left join t337infp u on u.manr = 30 and u.sart = 'KND' and u.sart56 = 'K'
                        and u.infokz = 'ZUG' and u.adrn = x.adrn
), w as (
            select '1 E-MAIL'       feld, x_em   x, d_em   d from v
  union all select '2 INVOIC'       feld, x_iv   x, d_iv   d from v
  union all select '3 ZUGFERD'      feld, x_zug  x, d_zug  d from v
  union all select '4 LEITWEGID'    feld, x_leit x, d_leit d from v
  union all select '5 USTID'        feld, x_idnr x, d_idnr d from v
  union all select '6 STEUERNUMMER' feld, x_ref  x, d_ref  d from v
  union all select '7 LAND'         feld, x_land x, d_land d from v
  union all select '8 ANREDE'       feld, x_anr  x, d_anr  d from v
)
select w.feld
      ,sum(case when w.x is not null and w.d is null then 1 else 0 end)                      neu
      ,sum(case when w.x = '.' and w.d is null then 1 else 0 end)                            davon_punkt
      ,sum(case when w.x <> w.d then 1 else 0 end)                                           geaendert
      ,sum(case when w.x = '.' and w.d <> '.' then 1 else 0 end)                             punkt_statt_wert
      ,sum(case when w.x <> w.d and w.d = '.' then 1 else 0 end)                             wert_statt_punkt
      ,sum(case when w.x is null and w.d is not null then 1 else 0 end)                      excel_leer_bleibt
      ,sum(case when w.x = w.d or (w.x is null and w.d is null) then 1 else 0 end)           unveraendert
  from w
 group by w.feld
union all
select '9 LAND nur DE -> D', 0, 0, count(*), 0, 0, 0, 0
  from v where v.x_land = 'D' and v.d_land = 'DE'
union all
select '9 T056AD ohne LAND/ANREDE', 0, 0, count(*), 0, 0, 0, 0
  from v
 where v.x_leit <> nvl(v.d_leit, '#') or v.x_idnr <> nvl(v.d_idnr, '#')
    or (v.x_ref is not null and nvl(v.d_ref, '.') = '.' and v.x_ref <> nvl(v.d_ref, '#'))
union all
select '9 T056AD gesamt', 0, 0, count(*), 0, 0, 0, 0
  from v
 where v.x_leit <> nvl(v.d_leit, '#') or v.x_idnr <> nvl(v.d_idnr, '#')
    or (v.x_ref is not null and nvl(v.d_ref, '.') = '.' and v.x_ref <> nvl(v.d_ref, '#'))
    or v.x_land <> nvl(v.d_land, '#') or v.x_anr <> nvl(v.d_anr, '#')
 order by 1;
--   Ergebnis 2026-12-23 (neu / geändert): E-MAIL 3792/860, INVOIC 2755/25, ZUGFERD 2793/1, LEITWEGID 2735/12 (9x Punkt statt Wert),
--   USTID 4193/1064 (31x Punkt statt Wert), STEUERNUMMER 2632/352 (nur leer oder '.' wird gefüllt), LAND 29195/178, ANREDE 3837/387.
--   T056AD zu ändern: 30.149 Kunden, ohne LAND/ANREDE nur 5.698 (jede Änderung wird für DATEV vorgemerkt).
--   E-MAIL: 860 statt 648 (Schritt 3), weil hier Groß/Klein zählt -> 212 nur andere Schreibweise, beim UPDATE auslassen (lower vergleichen).


-- -------------------------------------------------------------------------------------
-- Schritt 6: Was genau ändert sich? a) Art der Änderung je Feld, b) Punkt statt Wert und geänderte Leitweg-IDs (nur lesend)
-- -------------------------------------------------------------------------------------
with k as (
  select w.adrn
        ,max(case when w.art = 'E-MAIL' then trim(w.nr) end)          em
        ,max(case when upper(w.art) = 'INVOIC' then trim(w.nr) end)   iv
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K'
   group by w.adrn
), v as (
            select 'USTID' feld, trim(x.idnr) x, trim(t.idnr) d, x.adrn
              from tmp_kd_bs30_20261223 x
              join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
  union all select 'LEITWEGID', trim(x.leitwegid), trim(t.leitwegid), x.adrn
              from tmp_kd_bs30_20261223 x
              join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
  union all select 'E-MAIL', trim(x.mail_kd), k.em, x.adrn
              from tmp_kd_bs30_20261223 x join k on k.adrn = x.adrn
  union all select 'INVOIC', trim(x.mail_rech), k.iv, x.adrn
              from tmp_kd_bs30_20261223 x join k on k.adrn = x.adrn
), a as (
  select v.feld, v.adrn
        ,case when v.x = '.' then '1 Punkt ersetzt echten Wert'
              when v.d = '.' then '2 echter Wert ersetzt Punkt'
              when upper(v.x) = upper(v.d) then '3 nur Gross/Klein'
              when upper(replace(replace(replace(replace(v.x, ' '), '.'), '-'), '/'))
                 = upper(replace(replace(replace(replace(v.d, ' '), '.'), '-'), '/')) then '4 nur Leer-/Trennzeichen'
              when v.feld = 'USTID' and upper(v.x) = 'DE' || upper(replace(replace(v.d, ' '), '.')) then '5 heute ohne DE'
              else '6 wirklich anders' end art
    from v
   where v.x <> v.d
)
select a.feld, a.art, count(*) kunden, min(a.adrn) bsp_1, max(a.adrn) bsp_2
  from a
 group by a.feld, a.art
 order by a.feld, a.art;

select x.adrn, x.name, 'USTID' feld, trim(t.idnr) heute, trim(x.idnr) excel
  from tmp_kd_bs30_20261223 x
  join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
 where trim(x.idnr) = '.' and trim(t.idnr) <> '.'
union all
select x.adrn, x.name, 'LEITWEGID', trim(t.leitwegid), trim(x.leitwegid)
  from tmp_kd_bs30_20261223 x
  join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
 where trim(x.leitwegid) <> trim(t.leitwegid)
 order by 3, 1;
--   Ergebnis a) 2026-12-23: USTID 939 nur Leer-/Trennzeichen, 2 Groß/Klein, 2 ohne DE, 2 Wert statt Punkt, 31 Punkt statt Wert, 88 wirklich anders;
--   LEITWEGID 9 Punkt statt Wert, 1 Groß/Klein, 2 anders; INVOIC 9 Groß/Klein, 16 anders; E-MAIL 212 Groß/Klein, 648 anders.

-- c) Liste der wirklich abweichenden Werte, ersetzt b) (nur lesend; erwartet 147 Zeilen: USTID 119, LEITWEGID 12, INVOIC 16)
with iv as (
  select w.adrn, max(trim(w.nr)) nr
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K' and upper(w.art) = 'INVOIC'
   group by w.adrn
), v as (
  select x.adrn, x.name
        ,trim(x.idnr)      x_id, trim(t.idnr)      d_id
        ,trim(x.leitwegid) x_lw, trim(t.leitwegid) d_lw
        ,trim(x.mail_rech) x_iv, iv.nr             d_iv
        ,upper(replace(replace(replace(replace(trim(x.idnr), ' '), '.'), '-'), '/')) x_kurz
        ,upper(replace(replace(replace(replace(trim(t.idnr), ' '), '.'), '-'), '/')) d_kurz
    from tmp_kd_bs30_20261223 x
    join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
    left join iv on iv.adrn = x.adrn
)
select 'USTID' feld, v.adrn, v.name, v.d_id heute, v.x_id excel
  from v
 where (v.x_id = '.' and v.d_id <> '.')
    or (v.x_kurz <> v.d_kurz and v.x_kurz <> 'DE' || v.d_kurz)
union all
select 'LEITWEGID', v.adrn, v.name, v.d_lw, v.x_lw
  from v where v.x_lw <> v.d_lw
union all
select 'INVOIC', v.adrn, v.name, v.d_iv, v.x_iv
  from v where lower(v.x_iv) <> lower(v.d_iv)
 order by 1, 5, 2;
--   Ergebnis c) 2026-12-23: 147 Zeilen. Prüfziffern: von 78 abweichenden DE-Nummern sind alle Excel-Werte gültig, die heutigen bei 25 ungültig,
--   bei 53 beide gültig (anderer Firmen-/Nummernstand). Punkt ersetzt 8 gültige und 23 ungültige Nummern sowie die Leitweg-ID
--   von 8 Kunden der TU Darmstadt (andere TU-Kunden haben sie in der Excel) -> vom Benutzer so gewollt.


-- -------------------------------------------------------------------------------------
-- Schritt 7: Sicherung (nur die Kunden aus der Excel)
-- -------------------------------------------------------------------------------------
create table t056ad_bak_20261223 as
select t.* from t056ad t
 where t.manr = 30 and t.sart = 'K'
   and exists (select 1 from tmp_kd_bs30_20261223 x where x.adrn = t.adrn);

create table t042wkom_bak_20261223 as
select w.* from t042wkom w
 where w.manr = 30 and w.sart = 'K' and w.persnr = 0
   and upper(w.art) in ('E-MAIL', 'INVOIC')
   and exists (select 1 from tmp_kd_bs30_20261223 x where x.adrn = w.adrn);

create table t337infp_bak_20261223 as
select u.* from t337infp u
 where u.manr = 30 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'ZUG';

-- Kontrolle: T056AD 32477, T337INFP ca. 60, Länder 3, keine Zeile mit 5 (doppelte Mailzeilen)
select '1 T056AD gesichert' was, count(*) anzahl from t056ad_bak_20261223
union all select '2 T042WKOM gesichert', count(*) from t042wkom_bak_20261223
union all select '3 T337INFP gesichert', count(*) from t337infp_bak_20261223
union all select '4 Laender M, RO, ZA vorhanden', count(*)
            from t065sch s
           where s.sart = 'LS' and trim(s.schl) in ('M', 'RO', 'ZA') and length(trim(s.isocode)) = 3
union all select '5 Kunden mit mehreren ' || d.art, count(*)
            from (select w.adrn, upper(w.art) art
                    from t042wkom_bak_20261223 w
                   where w.kenn = 'K'
                   group by w.adrn, upper(w.art)
                  having count(*) > 1) d
           group by d.art
 order by 1;
--   Ergebnis 2026-12-23: T056AD 32477, T042WKOM 8358, T337INFP 60, Länder 3, keine doppelten Mailzeilen


-- -------------------------------------------------------------------------------------
-- Schritt 8: Kundenstamm T056AD schreiben (AutoCommit AUS; erwartet 30149 Zeilen). Ein UPDATE für alle Felder (Trigger, DATEV).
--   Leere Excel-Zellen ändern nichts; Steuernummer nur wenn leer oder '.'; Anrede 'Fa' außer bei Herr/Frau/Dr.
-- -------------------------------------------------------------------------------------
update t056ad t
   set (t.leitwegid, t.idnr, t.refnr, t.land, t.anrs) =
       (select nvl(trim(x.leitwegid), t.leitwegid)
              ,nvl(trim(x.idnr), t.idnr)
              ,case when nvl(trim(t.refnr), '.') = '.' then nvl(trim(x.refnr), t.refnr) else t.refnr end
              ,nvl(trim(x.land), t.land)
              ,case when upper(trim(t.anrs)) in ('HE', 'HR', 'FR', 'HD', 'FD', 'FH', 'HF') then t.anrs else 'Fa' end
          from tmp_kd_bs30_20261223 x
         where x.adrn = t.adrn)
 where t.manr = 30 and t.sart = 'K'
   and exists (select 1 from tmp_kd_bs30_20261223 x
                where x.adrn = t.adrn
                  and (   trim(x.leitwegid) <> nvl(trim(t.leitwegid), '#')
                       or trim(x.idnr)      <> nvl(trim(t.idnr), '#')
                       or (nvl(trim(t.refnr), '.') = '.' and trim(x.refnr) <> nvl(trim(t.refnr), '#'))
                       or trim(x.land)      <> nvl(trim(t.land), '#')
                       or (nvl(upper(trim(t.anrs)), '#') not in ('HE', 'HR', 'FR', 'HD', 'FD', 'FH', 'HF')
                           and nvl(trim(t.anrs), '#') <> 'Fa')));

-- Kontrolle: 32477 / 30149 / 0 / 0 / 0 / 0 / 0 / 183 / 0 -> commit; sonst rollback;
select count(*) kunden
      ,sum(case when nvl(trim(t.leitwegid), '#') <> nvl(trim(b.leitwegid), '#')
                  or nvl(trim(t.idnr), '#')      <> nvl(trim(b.idnr), '#')
                  or nvl(trim(t.refnr), '#')     <> nvl(trim(b.refnr), '#')
                  or nvl(trim(t.land), '#')      <> nvl(trim(b.land), '#')
                  or nvl(trim(t.anrs), '#')      <> nvl(trim(b.anrs), '#') then 1 else 0 end)       geaendert
      ,sum(case when trim(x.leitwegid) <> nvl(trim(t.leitwegid), '#') then 1 else 0 end)            leitweg_abw
      ,sum(case when trim(x.idnr)      <> nvl(trim(t.idnr), '#')      then 1 else 0 end)            ustid_abw
      ,sum(case when trim(x.refnr) is not null and trim(t.refnr) is null then 1 else 0 end)         steuernr_fehlt
      ,sum(case when trim(b.refnr) <> '.' and trim(b.refnr) <> nvl(trim(t.refnr), '#') then 1 else 0 end) steuernr_ersetzt
      ,sum(case when trim(x.land)      <> nvl(trim(t.land), '#')      then 1 else 0 end)            land_abw
      ,sum(case when nvl(trim(t.anrs), '#') <> 'Fa' then 1 else 0 end)                              anrede_nicht_fa
      ,sum(case when (trim(x.leitwegid) is null and trim(b.leitwegid) <> nvl(trim(t.leitwegid), '#'))
                  or (trim(x.idnr) is null and trim(b.idnr) <> nvl(trim(t.idnr), '#')) then 1 else 0 end) wert_verloren
  from tmp_kd_bs30_20261223 x
  join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
  join t056ad_bak_20261223 b on b.manr = t.manr and b.sart = t.sart and b.adrn = t.adrn;
--   Ergebnis 2026-12-23: 32477 / 30149 / 0 / 0 / 0 / 0 / 0 / 183 / 0 -> wie erwartet (COMMIT noch vom Benutzer bestätigen lassen)


-- -------------------------------------------------------------------------------------
-- Schritt 9: Mail (E-MAIL, INVOIC) in T042WKOM und ZUGFeRD in T337INFP schreiben (AutoCommit AUS)
--   Nur Groß/Klein verschieden -> Adresse bleibt. Vorhandene Folge bleibt; neu: E-MAIL Folge 6, INVOIC Folge 13. T042WKOM hat in BS keinen DATEV-Trigger.
-- -------------------------------------------------------------------------------------
-- 9a) vorhandene Einträge ändern, KommKz E (mindestens 1014 Zeilen)
update t042wkom w
   set (w.nr, w.telkz) =
       (select case when lower(trim(w.nr)) = lower(trim(decode(w.art, 'E-MAIL', x.mail_kd, x.mail_rech)))
                    then w.nr else trim(decode(w.art, 'E-MAIL', x.mail_kd, x.mail_rech)) end
              ,'E'
          from tmp_kd_bs30_20261223 x
         where x.adrn = w.adrn)
 where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K'
   and w.art in ('E-MAIL', 'INVOIC')
   and exists (select 1 from tmp_kd_bs30_20261223 x
                where x.adrn = w.adrn
                  and trim(decode(w.art, 'E-MAIL', x.mail_kd, x.mail_rech)) is not null
                  and (   nvl(lower(trim(w.nr)), '#') <> lower(trim(decode(w.art, 'E-MAIL', x.mail_kd, x.mail_rech)))
                       or nvl(w.telkz, '#') <> 'E'));

-- 9b) E-MAIL neu anlegen (rund 3442 Zeilen)
insert into t042wkom (manr, sart, adrn, persnr, kenn, art, nr, folge, telkz, telnr)
select 30, 'K', x.adrn, 0, 'K', 'E-MAIL', trim(x.mail_kd), 6, 'E', ' '
  from tmp_kd_bs30_20261223 x
 where trim(x.mail_kd) is not null
   and not exists (select 1 from t042wkom w
                    where w.manr = 30 and w.sart = 'K' and w.adrn = x.adrn
                      and w.persnr = 0 and w.kenn = 'K' and w.art = 'E-MAIL');

-- 9c) INVOIC neu anlegen (rund 2755 Zeilen)
insert into t042wkom (manr, sart, adrn, persnr, kenn, art, nr, folge, telkz, telnr)
select 30, 'K', x.adrn, 0, 'K', 'INVOIC', trim(x.mail_rech), 13, 'E', ' '
  from tmp_kd_bs30_20261223 x
 where trim(x.mail_rech) is not null
   and not exists (select 1 from t042wkom w
                    where w.manr = 30 and w.sart = 'K' and w.adrn = x.adrn
                      and w.persnr = 0 and w.kenn = 'K' and w.art = 'INVOIC');

-- 9d) ZUGFeRD-Kennzeichen (2794 Zeilen)
merge into t337infp u
using (select x.adrn, trim(x.zugferd) wert from tmp_kd_bs30_20261223 x
        where trim(x.zugferd) is not null) q
   on (u.sart = 'KND' and u.infokz = 'ZUG' and u.manr = 30 and u.sart56 = 'K' and u.adrn = q.adrn)
 when matched then
      update set u.inhalt1 = q.wert where nvl(trim(u.inhalt1), '#') <> q.wert
 when not matched then
      insert (sart, infokz, manr, sart56, adrn, inhalt1)
      values ('KND', 'ZUG', 30, 'K', q.adrn, q.wert);

-- Kontrolle: E-MAIL 8734/8734, INVOIC 2849/2849, ZUG 2850/2850, sonst 0 -> commit; sonst rollback;
with m as (
  select w.adrn, w.art, count(*) anz, max(trim(w.nr)) nr
        ,sum(case when w.telkz = 'E' then 0 else 1 end) ohne_e
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K' and w.art in ('E-MAIL', 'INVOIC')
   group by w.adrn, w.art
  union all
  select u.adrn, 'ZUG', count(*), max(trim(u.inhalt1)), 0
    from t337infp u
   where u.manr = 30 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'ZUG'
   group by u.adrn
), e as (
            select x.adrn, 'E-MAIL' art, trim(x.mail_kd) wert from tmp_kd_bs30_20261223 x
  union all select x.adrn, 'INVOIC', trim(x.mail_rech) from tmp_kd_bs30_20261223 x
  union all select x.adrn, 'ZUG',    trim(x.zugferd)   from tmp_kd_bs30_20261223 x
)
select e.art, count(*) soll
      ,sum(case when lower(e.wert) = lower(m.nr) then 1 else 0 end)            gleich
      ,sum(case when lower(e.wert) = lower(m.nr) then 0 else 1 end)            abweichend
      ,sum(case when m.anz > 1 then 1 else 0 end)                              doppelt
      ,sum(nvl(m.ohne_e, 0))                                                   kommkz_fehlt
  from e
  left join m on m.adrn = e.adrn and m.art = e.art
 where e.wert is not null
 group by e.art
 order by e.art;
--   Ergebnis 2026-12-23: 8734/8734, 2849/2849, 2850/2850, sonst 0 -> wie erwartet


-- -------------------------------------------------------------------------------------
-- Schritt 10: Endkontrolle in einem NEUEN SQL-Fenster (eigene Sitzung = sieht nur bestätigte Daten)
--   erwartet: 30149 / 8734 / 2849 / 2850 / 4 / 0 / 1 (325910, so gewollt)
-- -------------------------------------------------------------------------------------
with x as (
  select h.adrn, trim(h.mail_kd) em, trim(h.mail_rech) iv, trim(h.zugferd) zug
        ,trim(t.land) land, trim(t.leitwegid) leit, trim(t.idnr) idnr, trim(t.refnr) ref, trim(t.anrs) anrs
        ,trim(b.land) b_land, trim(b.leitwegid) b_leit, trim(b.idnr) b_idnr, trim(b.refnr) b_ref, trim(b.anrs) b_anrs
    from tmp_kd_bs30_20261223 h
    join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = h.adrn
    join t056ad_bak_20261223 b on b.manr = t.manr and b.sart = t.sart and b.adrn = t.adrn
), m as (
  select w.adrn, max(decode(w.art, 'E-MAIL', trim(w.nr))) em, max(decode(w.art, 'INVOIC', trim(w.nr))) iv
    from t042wkom w
   where w.manr = 30 and w.sart = 'K' and w.persnr = 0 and w.kenn = 'K' and w.art in ('E-MAIL', 'INVOIC')
   group by w.adrn
), u as (
  select i.adrn, trim(i.inhalt1) zug
    from t337infp i
   where i.manr = 30 and i.sart = 'KND' and i.sart56 = 'K' and i.infokz = 'ZUG'
), l as (
  select distinct trim(s.schl) schl
    from t065sch s
    join v000countries v on trim(v.id) = trim(s.isocode)
   where s.sart = 'LS'
)
select sum(case when nvl(x.land, '#') <> nvl(x.b_land, '#') or nvl(x.leit, '#') <> nvl(x.b_leit, '#')
                  or nvl(x.idnr, '#') <> nvl(x.b_idnr, '#') or nvl(x.ref, '#')  <> nvl(x.b_ref, '#')
                  or nvl(x.anrs, '#') <> nvl(x.b_anrs, '#') then 1 else 0 end)                 stamm_geaendert
      ,sum(case when lower(x.em) = lower(m.em) then 1 else 0 end)                              e_mail
      ,sum(case when lower(x.iv) = lower(m.iv) then 1 else 0 end)                              invoic
      ,sum(case when x.zug = u.zug then 1 else 0 end)                                          zugferd
      ,sum(case when x.land is null then 1 else 0 end)                                         ohne_land
      ,sum(case when x.land is not null and l.schl is null then 1 else 0 end)                  land_ungueltig
      ,sum(case when u.zug = 'J' and m.iv is null then 1 else 0 end)                           zugferd_ohne_rechmail
  from x
  left join m on m.adrn = x.adrn
  left join u on u.adrn = x.adrn
  left join l on l.schl = x.land;
--   Ergebnis 2026-12-23: 30149 / 8734 / 2849 / 2850 / 4 / 0 / 2 -> wie erwartet, nur ein ZUGFeRD-Kunde mehr ohne Rechnungsmail:

-- Wer hat ZUGFeRD J, aber keine Rechnungsmail? (nur lesend; erwartet 2 Zeilen, eine davon 325910)
select t.adrn, trim(t.name) name, trim(u.inhalt1) zugferd, trim(x.zugferd) zugferd_excel
      ,trim(x.mail_kd) mail_excel, trim(x.mail_rech) rechmail_excel
  from tmp_kd_bs30_20261223 x
  join t056ad t on t.manr = 30 and t.sart = 'K' and t.adrn = x.adrn
  join t337infp u on u.manr = 30 and u.sart = 'KND' and u.sart56 = 'K' and u.infokz = 'ZUG' and u.adrn = x.adrn
 where trim(u.inhalt1) = 'J'
   and not exists (select 1 from t042wkom w
                    where w.manr = 30 and w.sart = 'K' and w.adrn = x.adrn and w.persnr = 0
                      and w.kenn = 'K' and w.art = 'INVOIC' and trim(w.nr) is not null)
 order by t.adrn;
--   Ergebnis 2026-12-23: 325910 (so gewollt) und 28096 (ZUGFeRD J stand schon vorher in SHCWare, Excel ohne Angaben)
--   -> für 28096 Rechnungsmail nachfragen
