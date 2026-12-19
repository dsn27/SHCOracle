# SHCOracle – SQL-Abfragen für das ERP SHCWare (Oracle)

Ziel dieses Repos: dem Benutzer helfen, SQL-Abfragen gegen die Oracle-Datenbank des
ERP-Systems **SHCWare** zu schreiben. Claude hat **keinen** Datenbankzugriff – der Benutzer
führt die Abfragen selbst aus und schickt Ergebnisse zurück.

## Arbeitsweise mit dem Benutzer
- Deutsch, **du**-Form. Der Benutzer möchte **Schritt für Schritt** vorgehen: eine Abfrage
  bzw. ein Schritt pro Nachricht, dann auf das Ergebnis warten.
- Tool des Benutzers: **PL/SQL Developer** (SQL-Fenster, F8; Export: Ergebnis → „Letzte Seite
  abrufen“ → Rechtsklick → Ergebnisse exportieren → CSV/Excel). SQL*Plus-Befehle (`SET`, `SPOOL`)
  dort nicht verwenden.
- Bei unsicheren Joins zuerst eine kleine **Prüfabfrage** geben (z.B. Kardinalität/Duplikate
  prüfen, `COUNT(*)` vor und nach dem Join), bevor eine große Auswertung gebaut wird.
- Vor jeder Abfrage klären: **welcher Mandant** (Schema) – oder alle zusammen (`UNION ALL`).
- Standard: nur lesende Abfragen (`SELECT`). Änderungen (DML) nur auf ausdrücklichen Wunsch des
  Benutzers und nur abgesichert nach dem Ablauf in `queries/t056ad_excel_abgleich_kunden.sql`:
  Hilfstabelle `TMP_…` → Vorschau → Sicherung `<TABELLE>_BAK_YYYYMMDD` → DML ohne AutoCommit →
  Prüfabfrage → `COMMIT`.

## Datenbank
- Ein **Schema pro Mandant**, alle mit (nahezu) gleicher Struktur:
  | Schema | Mandant |
  |---|---|
  | `HS` | Herzau und Schmitt (`MANR = 50`) |
  | `SHC` | KBS (ein Betrieb: `MANR = 46`) |
  | `SLDV` | SLDV (`MANR = 60`) |
  | `BS` | B. Schmitt (zwei Betriebe: `MANR = 30` und `70`; Artikelstamm beider unter 30!) |
  | `COCO` | unbekannt (vermutlich alter/Test-Mandant, 2.497 Tabellen) |
- Ignorieren: `APEX_*`, `ORDS_METADATA` (Oracle APEX), `ANMELDUNG` (1 Login-Tabelle).
- Tabellen **ohne** Schema-Präfix schreiben, z.B. `t081auk` (nicht `shc.t081auk`) – der Benutzer
  meldet sich direkt im Schema des Mandanten an. Präfix nur, wenn eine Abfrage mehrere Schemas
  zugleich braucht (mandantenübergreifend, `UNION ALL`).

## Schema-Dokumentation (exportiert aus Schema `SHC`)
| Datei | Inhalt | Spalten |
|---|---|---|
| `schema/tables.csv` | 3.404 Tabellen | TABLE_NAME; NUM_ROWS; COMMENTS |
| `schema/columns.csv` | 62.648 Spalten (inkl. Views) | TABLE_NAME; COLUMN_ID; COLUMN_NAME; DATA_TYPE; NULLABLE; PK; COMMENTS |
| `schema/foreign_keys.csv` | 779 Oracle-FKs | TABLE_NAME; COLUMNS; REF_TABLE; REF_COLUMNS |
| `schema/joins.csv` | 329 Join-Muster aus ~4.250 Abfragen eines anderen SHCWare-Kunden (**ungeprüft**) | TABLE_1; TABLE_2; JOIN_CONDITION; FILES_TOTAL; FILES_VARIANT; VARIANTS; HINWEIS; OTHER_VARIANTS; STATUS |
| `schema/NOTES.md` | Erkenntnisse: Namensregeln, Schlüsselspalten, Kerntabellen, Beziehungen, Fachregeln | |

Alle CSVs: UTF-8, Trennzeichen `;`. Die Kommentare sind die gepflegten Oracle-Kommentare
(ca. 2/3 der Tabellen, ca. 1/2 der Spalten haben eine Beschreibung) – **die wichtigste Quelle**.

Suchen statt komplett lesen (Dateien sind groß), z.B.:
```bash
grep -i 'rechnung' schema/tables.csv                 # Tabellen zu einem Thema
grep '^T081AUK;' schema/columns.csv                  # alle Spalten einer Tabelle
grep -i 'skonto' schema/columns.csv                 # Spalten nach Name/Beschreibung
grep -E '(^|;)T056AD;' schema/foreign_keys.csv       # FKs von/zu einer Tabelle
grep -E '(^|;)T086AUP;' schema/joins.csv              # bewährte Joins von/zu einer Tabelle
```
**Für Joins zuerst `schema/joins.csv` nachsehen** (Spalte HINWEIS beachten: fehlendes MANR,
Freifelder, SART-Filter). Einträge mit STATUS „ungeprueft“ vor Verwendung mit einer
Prüfabfrage bestätigen; danach STATUS auf „bestaetigt (Datum)“ setzen.

## Wichtigste Fakten (Details in `schema/NOTES.md`)
- Kerntabellen heißen `T<Nummer><Kürzel>`. Sicherungskopien ignorieren
  (`_YYYYMMDD`, `_SIC…`, `_BAK…`, `_HD<Ticket>`, `_AID…`, Präfix `TMP`) – ca. 300 Stück.
- `NUM_ROWS` ist ein Statistik-Schätzwert; nur ~777 Tabellen haben laut Statistik Daten.
- **`MANR`** (Mandant/Betrieb) ist fast überall Teil des PK → bei Joins immer mitjoinen.
  In FiBu-Tabellen (T7xx/T8xx) heißt dieselbe Spalte oft `BETRIEB`.
- Kunden **und** Lieferanten liegen in `T056AD` (PK `MANR, SART, ADRN`):
  Kunde `SART='K'` (`ADRN` = `KDNR`), Lieferant `SART='L'` (`ADRN` = `KRNR`).
- Aufträge: `T081AUK` Kopf (PK `MANR, AINR`) → `T086AUP` Positionen (PK `MANR, AINR, PONR`).
- Die Kern-Belegtabellen (Aufträge, Lieferungen, Rechnungen, Artikel, Adressen) haben
  **keine Oracle-FKs** → Joins aus gleichnamigen Schlüsselspalten + Kommentaren herleiten
  und mit Prüfabfrage absichern.
- Status-/Kennzeichenfelder sind in den Spaltenkommentaren erklärt (z.B. `T081AUK.STAT`).
- Artikelstamm liegt unter `T070BETR.BETART` (Betrieb für Artikelstamm), nicht zwingend
  unter dem Beleg-Mandanten; Kennzeichen-Felder enthalten oft `' '` statt NULL;
  Werte = Menge × Preis / `T051ART.PREIVK`. Details und Statistik-Tabellen in `NOTES.md`.
- **LogiCAL (Blechverwaltung, HS):** Tabellen `DIP_*` (unqualifiziert), Charge `T036MENG`
  (`LTYP='T'`) ↔ `DIP_BLECHE.EXREF1 = LAGO`. Bereinigung abgeschlossen: 179 MAN-Chargen am
  2026-11-25 ausgebucht (inkl. Artikel-Abgleich). Ursache der MAN-Chargen geklärt (2026-11-26): Rechnungen von
  LogiCAL-Aufträgen (`LM`) buchen das Blech ein zweites Mal ab, HS sperrt negative Bestände; Lösungsvorschlag
  Konstante `LAGERFORTSONDER` wartet auf Kunde/SHC – Details in `NOTES.md`, Abschnitt „LogiCAL“.
- Excel-Pflegelisten der KBS: Kopfzeile 1/2 = Tabelle/Spalte (`T056ADK` = `T056AD` mit `SART='K'`);
  Abläufe in `queries/t056ad_excel_abgleich_kunden.sql` und `queries/t042wkom_invoic_excel_abgleich.sql`,
  Stolperfallen beim Excel-Import in `NOTES.md`.
- **User-Exits** (Programm SHC471U): Tabelle `T471UEXIT` (PL/SQL je Exit, ohne `MANR`), Code greift auf
  Package-Variablen wie `shc_ab001.row_t081auk` zu; der Package-Quelltext ist über `ALL_SOURCE` lesbar.
  Vorgehen in `queries/userexit_analyse.sql`, Details in `NOTES.md`, Abschnitt „User-Exits“.
- **Auftragsbezogen bestellen / Bestellvorschlag:** Rückstände in `T088RUE`; `BENR = -2` heißt „genug bestellt“
  (`T075LAG.BEME − RUME − Positionsrückstand > 0`), dann kein Vorschlagssatz und Meldung „Keine weiteren Sätze zum
  Auflösen vorhanden“. Diagnose: `queries/kbs_rueckstand_nicht_bestellbar_analyse.sql`, Logik und Ausnahmen
  (u.a. Konstante `BE_VORSCHLAG`) in `NOTES.md`, Abschnitt „Auf eigener DB bestätigt“.
- **REST-Bestellimport + Warenzubuchung (BS, Anfrage 2026-12-16, Entwurf):** Bausteine `SHC_UTL_HTTP`/`T401HTTPREQ`,
  `T130BEVO_EXTERN`, Wareneingang `T625WEK`/`T628WEPO`; Konzept in
  `shc-aenderungen/REST_Bestellimport_Wareneingang_Konzept.md`, Prüfschritte in
  `queries/rest_bestellimport_machbarkeit.sql` (**Vorgabe: keine lizenzpflichtigen Module.** Arbeitsstand: C#-Dienst für REST-Abruf + eigenes Package direkt auf
  `SHC_EK001`/`SHC_EK010_x`; HTTPS aus der DB bei BS nicht eingerichtet; Dienst läuft auf eigenem Windows-Server und meldet
  sich als `BS` an; Aufrufmuster aus `SHC_LVS_IN` und Felder/Setter aus `SHC_EK001_I` in `NOTES.md` –
  noch nicht selbst ausgeführt; Entwurf Zwischentabellen/Package in Abschnitt 8 des Konzepts; **BS hat weder
  Testdatenbank noch Testschema** → stufenweiser Test im Echtsystem, Abschnitt 8.5; Ergebnis der Machbarkeitsprüfung
  in Abschnitt 2; Fragenkatalog für den Kunden in `shc-aenderungen/REST_Bestellimport_Fragen_an_Kunden.md` –
  Prüfung am Quelltext abgeschlossen. **Kundenspezifikation vom 2026-12-19 („EKA → SHCware“) ändert Richtung und
  Umfang** – Hub des Kunden liefert an SHCware, Vollstand mit Version, Ändern/Storno, WE-Korrektur, interne
  Umbuchung; Abgleich und offene Punkte in Abschnitt 10, Aufwandsschätzung in Abschnitt 9 überholt).
- **Eigene Datenbankobjekte** (Tabellen, Packages, Sequenzen) beginnen mit **`HCC_`** (Vorgabe 2026-12-16), z.B.
  `HCC_REST_BESTELLUNG`, `HCC_REST_IMPORT`. Sie bleiben bei SHCWare-Updates erhalten.
- Fremde Abfragesammlungen: nur im Scratchpad auswerten (`tools/fremdanalyse/`), keine
  Originale/Kundendaten ins Repo.
- Der Oracle-Discoverer-Katalog (`EUL4_*`) enthält nur die aus den FKs generierten Joins –
  keine Zusatzinfo.
- `T045DEF` ist ein Feldkatalog des alten dateibasierten Systems – normalerweise nicht nötig.

## Erkenntnisse festhalten
Neue, bestätigte Erkenntnisse (z.B. ein geprüfter Join, Bedeutung eines Kennzeichens,
Unterschiede zwischen Mandanten) in `schema/NOTES.md` ergänzen. Bewährte Abfragen als
`.sql`-Datei unter `queries/` ablegen (Dateikopf: Zweck, Mandant, Datum der Prüfung).

## Weitere Dateien
- `sql/` – SQL*Plus-Skripte für den Schema-Export (für PL/SQL Developer nicht nötig).
- `shc-aenderungen/` – ausgearbeitete Änderungsvorschläge (Code, Einbau, Test) je Kundenanfrage,
  z.B. Package-Änderung für SHC oder User-Exit; im Dateikopf steht der Status (Entwurf/eingebaut).
