-- Zweck:    Machbarkeitsprüfung "Lieferantenbestellungen aus REST-API importieren + Ware zubuchen":
--           Welche Bausteine (Packages, HTTP, Jobs, Bestellarten) sind auf der Datenbank vorhanden und nutzbar?
--           Konzept: shc-aenderungen/REST_Bestellimport_Wareneingang_Konzept.md
-- Mandant:  BS (B. Schmitt, MANR 30 und 70; Artikelstamm unter 30). Ohne Schema-Präfix – im Schema BS anmelden. Abfragen auf ALL_OBJECTS/
--           ALL_SOURCE filtern mit owner = user (= angemeldetes Schema).
-- Geprüft:  Schritt 1 am 2026-12-16 ausgeführt (Schema BS): alle Packages vorhanden und VALID,
--           Ergebnis in schema/NOTES.md. Schritt 2 am 2026-12-16 ausgeführt: nichts "wrapped", alle neun Packages
--           lesbar. Schritt 4 (Spezifikationen) und 4b (Body SHC_LVS_IN) am 2026-12-16 ausgeführt
--           und gelesen. Schritt 4a am 2026-12-16 ausgeführt (T000MOD leer, T000SER 25 Module unter
--           Betrieb 30, nichts zu LVS/Einkauf/HTTP). Schritt 4a2 am 2026-12-16 ausgeführt (Prüfroutine in SHC_SESSION,
--           kein Treffer in HTTP-/EK-/LVS-Packages). Schritt 4a3 ausgeführt (kein Lizenzbezug in EK-/LVS-Packages, SHC_UTL_HTTP
--           verweist 5x auf Modul DATAEXPORT). Schritt 4a4 ausgeführt (fRequest/fRequest_T611Wsdl ohne Lizenzbezug).
--           Schritt 3 ausgeführt (nur apex.shcom.de, alle 15 Aufrufe ORA-28759).
--           Schritt 3b ausgeführt (T611WSDL bei BS leer). Spezifikationen SHC_EK001/SHC_EK001_I
--           am 2026-12-16 gelesen (Setter für alle Kopf-/Positionsfelder, Fremdreferenz S_REF).
--           Schritt 8 am 2026-12-16 ausgeführt (6 Bestellarten je Betrieb, keine ohne Druck).
--           Schritt 8b am 2026-12-16 ausgeführt (Wareneingang auch bei STAT = 2, Druck nicht nötig).
--           Schritt 4d am 2026-12-16 ausgeführt und gelesen (Signaturen Wareneingang).
--           Schritt 4e am 2026-12-16 ausgeführt und gelesen (Body SHC_EK010_3: Modi, Prüfungen, WE_Direkt).
--           Schritt 11 am 2026-12-16 ausgeführt (nur DMS_ZWANG für Betrieb 30 und EK010NAVI gesetzt).
--           Schritt 12 am 2026-12-16 ausgeführt (Betrieb 30: 76 % der Lieferscheine mit DMS-Code, Betrieb 70: keiner).
--           Schritt 9 am 2026-12-16 ausgeführt (keine Kabel-/Chargenartikel; GEKZ = 3 bei 36 % der Positionen in
--           Betrieb 30 -> Seriennummernpflicht). Arbeitsstand jetzt:
--           C#-Dienst für den Abruf + eigenes PL/SQL-Package. Übrige Schritte (4c, 5-7, 10) ENTWURF, für die Entscheidung nicht mehr nötig. Schritt für Schritt,
--           je Schritt Ergebnis zurückmelden. Nur lesend.
-- Hinweis:  Schritt 3 zeigt bewusst keine Passwort-/Schlüsselspalten.

-- 1) Sind die Packages da, gültig und wann zuletzt geändert?
select object_name, object_type, status, last_ddl_time
  from all_objects
 where owner = user
   and object_type in ('PACKAGE', 'PACKAGE BODY', 'PROCEDURE', 'FUNCTION')
   and (   object_name like 'SHC_UTL_HTTP%'
        or object_name like 'SHC_EK001%'
        or object_name like '%EK010%'
        or object_name like 'SHC_EDIFACT%'
        or object_name like 'SHC027%'
        or object_name like 'SHC043%'
        or object_name like '%LVS%'
        or object_name like '%BEVO%')
 order by object_name, object_type;

-- 2) Quelltext lesbar? Zeile 1-3 je Package: steht dort "wrapped", ist er verschlüsselt.
select name, type, line, text
  from all_source
 where owner = user
   and name in ('SHC_UTL_HTTP', 'SHC_EK001', 'SHC_EK001_I', 'SHC_EK001V', 'SHC_EK010', 'SHC_EK010_3',
                'SHC_LVS_IN', 'SHC_LVS_AUFGABEN', 'SHC027')
   and line <= 3
 order by name, type, line;

-- 3) Wird HTTP aus der Datenbank schon benutzt? Wohin, mit welchem Ergebnis?
--    Verdichtet je Zielrechner; die URL wird auf den Rechnernamen gekürzt (keine Schlüssel in der Ausgabe).
select regexp_substr(url, '^https?://[^/?]+') as ziel,
       request_method,
       http_status_code,
       count(*)          as anzahl,
       min(request_date) as erster,
       max(request_date) as letzter,
       max(exception_message) as letzte_fehlermeldung
  from t401httpreq
 group by regexp_substr(url, '^https?://[^/?]+'), request_method, http_status_code
 order by letzter desc;

-- 3b) Eingerichtete Webservices (ohne Passwörter/Schlüssel)
select manr, sart,
       regexp_substr(baseurl, '^https?://[^/?]+') as ziel,
       walletpath,
       case when walletpass is not null then 'ja' else 'nein' end as wallet_passwort_gesetzt,
       proxy, ssl_ca_path, ssl_cert_path, wsart
  from t611wsdl
 order by manr, sart;

-- 4) Spezifikationen komplett (als CSV exportieren): HTTP-Package und LVS-Eingang/-Aufgaben
--    (SHC_LVS_IN und SHC_LVS_AUFGABEN haben Doku-Kommentare /** ... */ im Kopf).
select name, line, text
  from all_source
 where owner = user
   and name in ('SHC_UTL_HTTP', 'SHC_LVS_IN', 'SHC_LVS_AUFGABEN')
   and type = 'PACKAGE'
 order by name, line;

-- 4a) Lizenz: Welche Module sind registrierpflichtig, welche sind je Betrieb registriert?
--     SERIAL/REGCODE sind Lizenzschlüssel und werden bewusst nicht ausgegeben.
select nvl(m.modul, s.modul) as modul,
       m.bezeichnung,
       case when m.modul is not null then 'ja' else 'nein' end as registrierpflichtig,
       s.betrieb,
       case when s.serial is not null then 'ja' else 'nein' end as seriennummer_vorhanden
  from t000mod m
  full outer join t000ser s
    on s.modul = m.modul
 order by 1, 4;

-- 4a2) Wo liest der Quelltext die Modul-Registrierung? Findet die Prüffunktion (alle Packages des Schemas).
--      Danach mit dem Funktionsnamen nach Aufrufen in SHC_UTL_HTTP, SHC_EK001%, SHC_EK010%, SHC_LVS% suchen.
select name, type, line, text
  from all_source
 where owner = user
   and (   upper(text) like '%T000SER%'
        or upper(text) like '%T000MOD%')
 order by name, type, line;

-- 4a3) Name der Lizenz-Prüfroutine (SHC_SESSION, Spec um Zeile 320) und Aufrufe/Lizenzhinweise in den
--      Packages, die wir nutzen wollen.
select name, type, line, text
  from all_source
 where owner = user
   and (   (name = 'SHC_SESSION' and type = 'PACKAGE' and line between 300 and 335)
        or (    (   name = 'SHC_UTL_HTTP'
                 or name like 'SHC_EK001%'
                 or name like 'SHC_EK010%'
                 or name like 'SHC_LVS%')
            and (   upper(text) like '%LICEN%'
                 or upper(text) like '%LIZENZ%')))
 order by name, type, line;

-- 4a4) Routinen-Übersicht von SHC_UTL_HTTP (Body): in welchen Routinen liegen die DATAEXPORT-Stellen
--      (Zeilen 1967, 2025, 2095, 2170, 2889)?
select line, text
  from all_source
 where owner = user
   and name = 'SHC_UTL_HTTP'
   and type = 'PACKAGE BODY'
   and regexp_like(text, '^\s*(function|procedure)\s', 'i')
 order by line;

-- 4b) Body von SHC_LVS_IN komplett (als CSV exportieren): wie legt pAnlageBestellungSHC die Bestellung an,
--     wie bucht Wareneingang? (Nicht ins Repo legen – nur im Scratchpad auswerten.)
select line, text
  from all_source
 where owner = user
   and name = 'SHC_LVS_IN'
   and type = 'PACKAGE BODY'
 order by line;

-- 4c) Ist die LVS-Schnittstelle eingerichtet? Welche Aufgaben laufen?
select manr, lvs, lvsnummer, lanr, bezeichnung, wsdl_sart, sac, prozessmodus
  from t620lvs_parameter
 order by manr, lvs, lvsnummer;

select lvs, lvsnummer, aufgabenkennung, richtung, status,
       count(*) as anzahl, min(eingangsdatum) as von, max(eingangsdatum) as bis
  from t620lvs_kopf
 group by lvs, lvsnummer, aufgabenkennung, richtung, status
 order by lvs, lvsnummer, aufgabenkennung, richtung, status;

-- 4d) Spezifikationen des Wareneingangs komplett (als CSV exportieren): Signaturen für Vorgang anlegen,
--     Mengen eintragen, buchen.
select name, line, text
  from all_source
 where owner = user
   and name in ('SHC_EK010_1', 'SHC_EK010_3')
   and type = 'PACKAGE'
 order by name, line;

-- 4e) Body des Wareneingangs komplett (als CSV exportieren): Modi von Vorgang_Buchen, Prüfung vor dem
--     Buchen, WE_Direkt, Stellen mit COMMIT.
select line, text
  from all_source
 where owner = user
   and name = 'SHC_EK010_3'
   and type = 'PACKAGE BODY'
 order by line;

-- 5) Oracle-Version (JSON_TABLE gibt es ab 12.1.0.2)
select banner from v$version;

-- 6) Öffentliche Routinen der Bestellerfassung und des Wareneingangs
select object_name as paket, procedure_name, overload
  from all_procedures
 where owner = user
   and (object_name like 'SHC_EK001%' or object_name like 'SHC_EK010%' or object_name = 'SHC_LVS_IN')
   and procedure_name is not null
 order by object_name, subprogram_id;

-- 7) Wer ruft SHC_EK001 auf? (Vorbild für einen Aufruf ohne Maske, z.B. automatischer Bestellaufbau)
select name, type, referenced_name
  from all_dependencies
 where owner = user
   and referenced_owner = user
   and referenced_name in ('SHC_EK001', 'T147ZUG', 'T628WEPO', 'T628ZWEPO', 'T130BEVO_EXTERN')
   and type in ('PACKAGE BODY', 'PROCEDURE', 'FUNCTION', 'TRIGGER')
 order by referenced_name, name;

-- 8) Bestellarten: Druck (PA01), Lagerfortschreibung (PA02), intern (PA03), Geschäftsart (PA06),
--    Bestellnr.-Eingabe (PA07), Retoure (PA15), Anfrage (PA24), WE direkt (PA30), Abruf (PA36),
--    Rückstandszuteilung (PA41), Bestellweg (PA45), Nummernkreis (PA50). Alle Betriebe des Schemas.
--    Spalte bestellungen_12m zeigt, welche Bestellarten wirklich benutzt werden.
select b.manr, b.bart, b.txtba, b.erlt,
       b.pa01, b.pa02, b.pa03, b.pa06, b.pa07, b.pa15, b.pa24, b.pa30, b.pa36, b.pa41, b.pa45, b.pa50,
       (select count(*)
          from t141bek k
         where k.manr = b.manr
           and k.bart = b.bart
           and k.bdat >= add_months(trunc(sysdate), -12)) as bestellungen_12m
  from t015bart b
 order by b.manr, b.bart;

-- 8b) Braucht ein Wareneingang eine gedruckte Bestellung? Status (1 in Erfassung, 2 erfasst, 5 gedruckt,
--     9 storniert) und Bestellweg (0 Brief, 1 Telefon, 2 Fax, 3 Mail, 5 Edifact, 6 URL) der Bestellungen
--     der letzten 12 Monate, dazu wie viele davon schon einen Zugang (T147ZUG) haben.
--     EXISTS statt Join, damit Bestellungen mit mehreren Zugängen nicht mehrfach zählen.
select manr, bart, stat, kzbw,
       count(*)    as bestellungen,
       sum(mit_we) as mit_wareneingang
  from (select k.manr, k.bart, k.stat, k.kzbw,
               case when exists (select 1
                                   from t147zug z
                                  where z.manr = k.manr
                                    and z.benr = k.benr)
                    then 1 else 0 end as mit_we
          from t141bek k
         where k.bdat >= add_months(trunc(sysdate), -12))
 group by manr, bart, stat, kzbw
 order by manr, bart, stat, kzbw;

-- 9) Sonderfälle der letzten 12 Monate: Zugangspositionen je Betrieb, Bestellart, Zugangsart und
--    Artikelkennzeichen. ARTZUG: leer = EK010E, 1 = EK009, 2 = UP147N. KATR: 1-3 Kabel (Längen/Trommel),
--    4 Varianten, 5/6 Lagerplatz, 7 Charge. GEKZ: 1/3 = Gerät mit Gerätenummer/-kartei (Seriennummer).
--    Join T147ZUG -> T141BEK über MANR, BENR (bestätigt 2026-12-16, n:1).
select z.manr, k.bart, z.artzug, z.katr, z.gekz,
       count(*)               as zugangspositionen,
       count(distinct z.benr) as bestellungen
  from t147zug z
  join t141bek k
    on k.manr = z.manr
   and k.benr = z.benr
 where z.buda >= add_months(trunc(sysdate), -12)
 group by z.manr, k.bart, z.artzug, z.katr, z.gekz
 order by z.manr, zugangspositionen desc;

-- 10) Laufende Datenbank-Jobs von SHCWare
select jobname, repeatinterval, startdate, enddate
  from shc_scheduler_jobs
 order by jobname;

-- 11) Funktionskonstanten, die laut Body SHC_EK010_3 den Wareneingang steuern, dazu alles mit EK001/EK010/WE
--     im Namen. Nicht gesetzte Konstanten erscheinen nicht (dann gilt der Standard im Programm).
--     MANR/KENNUNG leer = gilt für das ganze Schema.
select apptyp, konstante, manr, kennung, inhalt, substr(bemerkung, 1, 200) as bemerkung
  from t323fkon
 where upper(konstante) in ('POS_AKTIVIEREN', 'STATUSE', 'AUTORZ', 'AUTOVORGANG', 'BUCHEN_OHNE_CHARGE',
                            'EK010_BUDA', 'VERFNEGA', 'WENORUME', 'WELAGO', 'WELAGOWF', 'WEKALK',
                            'BEZUGUEBERL', 'DMS_ZWANG', 'DMS_ZWANG_GSART', 'DMS_ZWANG_INT', 'ST_WE_VERSION',
                            'SETSTATDL', 'SETDADL', 'ANZMVPE_WE', 'RDVPEINT', 'EK010_NOTIZ', 'BE_VORSCHLAG')
    or upper(konstante) like '%EK001%'
    or upper(konstante) like '%EK010%'
    or upper(konstante) like 'WE\_%' escape '\'
 order by konstante, manr, kennung;

-- 12) Wie wird der DMS-Code (Barcode fürs Lieferschein-Archiv) heute gefüllt? Verbuchte Wareneingänge der
--     letzten 12 Monate je Betrieb: Anzahl Lieferscheine, davon mit DMS-Code, davon mit Präfix BSM-.
--     Join T627LSNR -> T625WEK über VORGANG (Oracle-FK, n:1).
select k.manr,
       count(*)                                           as lieferscheine,
       count(l.dmscode)                                   as mit_dmscode,
       count(case when l.dmscode like 'BSM-%' then 1 end) as mit_bsm_praefix,
       min(length(l.dmscode))                             as laenge_min,
       max(length(l.dmscode))                             as laenge_max
  from t625wek k
  join t627lsnr l
    on l.vorgang = k.vorgang
 where k.status = '2'
   and k.buda >= add_months(trunc(sysdate), -12)
 group by k.manr
 order by k.manr;

-- 13) Funktionsparameter aus der Kundenspezifikation (19.12.2026): Beschreibung laut SHC (T322DKON) und
--     aktiver Wert bei BS (T323FKON). Ohne Zeile in T323FKON gilt der Programmstandard.
--     Zuerst nur die aktiven Werte:
select apptyp, konstante, manr, kennung, inhalt, substr(bemerkung, 1, 300) as bemerkung
  from t323fkon
 where upper(konstante) in ('DMSWE', 'DMS_ARCHIVDRU', 'RZNACHBU', 'EK010BPROZ', 'EK010INTERN', 'BMEDIUM',
                            'UMRFAK27', 'DMS_ZWANG_INT', 'DMS_ZWANG', 'DMSWE_DUP')
 order by konstante, manr, kennung;
