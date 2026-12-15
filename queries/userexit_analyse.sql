-- Zweck:    User-Exits (Programm SHC471U, Tabelle T471UEXIT) analysieren: vorhandenen Code ansehen,
--           Aufrufstelle im Package-Quelltext finden, Umfeld lesen. Vorarbeit für jeden neuen Exit.
-- Mandant:  SHC (KBS). T471UEXIT hat kein MANR – gilt je Schema. Quelltext in SHC/HS/SLDV/BS gleich.
-- Geprüft:  2026-12-15 – Schritte 1, 3 und 4 so ausgeführt (Anfrage Fakturiersperre je Branche,
--           siehe shc-aenderungen/KBS_UserExit_Fakturiersperre_Branche.md). Schritt 2 lief mit
--           anderen Suchbegriffen (Exit-Namen statt CALL_USEREXIT) und ohne owner-Filter.
-- Hinweis:  Ergebnis mit langen Texten (DSQL, TEXT) als CSV exportieren.

-- 1) Alle Exits mit Code. Leeres DSQL = Exit ohne Wirkung; TEXT ist nur Bemerkung.
select user_exit,
       nvl(length(dsql), 0) as code_laenge,
       sac,
       datum,
       text,
       dsql
  from t471uexit
 order by user_exit;

-- 2) Aufrufstellen und Fundstellen im Package suchen. Zeile 1/2 mitnehmen: steht dort "wrapped",
--    ist der Quelltext verschlüsselt. Ohne owner-Filter kommen alle Schemas (Vergleich möglich).
--    Suchbegriffe anpassen: Exit-Name ohne Package (z.B. LOADAUFTRAGDEFAULTS), Spalte, ROW_<Tabelle>.
select owner, type, line, text
  from all_source
 where name = 'SHC_AB001'                       -- Package des Programms
   and owner = 'SHC'
   and (   line <= 2
        or upper(text) like '%CALL_USEREXIT%'   -- alle Exit-Aufrufe des Packages
        or upper(text) like '%KZPORTO%'         -- Feld, das der Exit setzen soll
        or upper(text) like '%ROW_T056AD%')     -- verfügbare Package-Variablen
 order by owner, type, line;

-- 3) Umfeld der Fundstellen lesen (Zeilenbereiche aus Schritt 2 eintragen).
select line, text
  from all_source
 where owner = 'SHC'
   and name  = 'SHC_AB001'
   and type  = 'PACKAGE BODY'
   and (   line between 3136 and 3152
        or line between 3246 and 3262)
 order by line;

-- 4) Beispiel Datenprüfung vor dem Einbau: Schreibweise des Vergleichsfelds (in Klammern sichtbar),
--    Vorbelegung im Kundenstamm, heutige Werte des Zielfelds je Auftragsart.
select 'Kunden' as bereich,
       '[' || kdstat || ']' as branche_roh,
       nvl(faktsp, 0) as sperre,
       count(*) as anzahl
  from t056ad
 where manr = 46
   and sart = 'K'
   and ltrim(trim(kdstat), '0') in ('22', '23', '43', '59', '64', '69')
 group by kdstat, nvl(faktsp, 0)
union all
select 'Auftraege 12 Monate',
       aart,
       nvl(kzporto, 0),
       count(*)
  from t081auk
 where manr = 46
   and adat >= add_months(trunc(sysdate), -12)
 group by aart, nvl(kzporto, 0)
 order by 1, 2, 3;
