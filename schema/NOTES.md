# SHCWare – Erkenntnisse zum Schema

Quelle: Oracle-Kommentare aus Schema `SHC` (Mandant KBS). Die Schemata
`HS`, `SHC`, `SLDV`, `BS` (und vermutlich `COCO`) haben dieselbe Struktur –
je Mandant ein Schema.

## Namenskonventionen
- Kerntabellen: `T` + Nummer + Kürzel, z.B. `T051ART`, `T081AUK`.
- Sicherungskopien ignorieren: Suffixe `_YYYYMMDD`, `_SIC…`, `_BAK…`, `_HD<Ticket>`, `_AID<nr>`, Präfix `TMP`.
- `num_rows` stammt aus den Oracle-Statistiken (Schätzwert).

## Häufige Schlüsselspalten
| Spalte | Bedeutung |
|---|---|
| MANR | Mandant/Betrieb – fast überall Teil des PK, bei Joins immer mitnehmen |
| LANR | Lagernummer |
| ARNR | Artikelnummer |
| KDNR | Kundennummer (= `T056AD.ADRN` mit `SART='K'`) |
| KRNR | Lieferantennummer (= `T056AD.ADRN` mit `SART='L'`) |
| AINR | Interne Auftragsnummer |
| PONR | Positionsnummer |
| SAC | Sachbearbeiter |
| RENR / BENR | Rechnungs- / Bestellnummer |
| WABE / HWGR / UWGR | Warenbereich / Hauptwarengruppe / Unterwarengruppe |
| SART | Satzart (Bedeutung je Tabelle verschieden!) |

## Kerntabellen
| Tabelle | Inhalt | PK |
|---|---|---|
| T056AD | Adressen: Kunden (SART='K'), Lieferanten ('L'), Adressen ('AD') | MANR, SART, ADRN |
| T051ART | Artikelstamm | |
| T052PRDAT | Preise | |
| T055WG | Warengruppen | |
| T081AUK | Auftragskopf | MANR, AINR |
| T086AUP | Auftragspositionen | MANR, AINR, PONR |
| T082AULI | Lieferscheinköpfe | |
| T087POLI | Lieferpositionen | |
| T084RESU | Rechnungssummen | |
| T078ERL | Erlöse | |
| T092EP | Lager-Einzelposten | |
| T096STAT | Statistik, SART: V=Verkauf, E=Einkauf, R=Reparatur | |
| T007SAC | Sachbearbeiter | |
| T012AART | Auftragsarten | |
| T045DEF | „Dateidefinitionen“ – evtl. SHCWare-eigener Feldkatalog (prüfen) | |

## Beziehungen
- `foreign_keys.csv`: 779 echte Oracle-FKs in 612 Tabellen – aber die Kern-Belegtabellen
  (Aufträge, Lieferungen, Rechnungen, Artikel) haben **keine** FKs. Dort Joins über
  gleichnamige Schlüsselspalten (MANR + AINR/PONR/KDNR/ARNR …) herleiten.
- Meist referenziert: `T070BETR` (Betriebstamm), `T800KONT` (Kontenplan).
- `EUL4_*` = Oracle-Discoverer End User Layer (597 Join-Definitionen in `EUL4_KEY_CONS`).
  Geprüft: die Joins wurden aus den Oracle-FKs generiert (Stichproben 1:1 identisch) und
  enthalten ebenfalls keine Kern-Belegtabellen → keine zusätzliche Information.
- `T045DEF` = Feldkatalog des alten dateibasierten Systems (DATEI/FELD, 8-stellige Dateinamen),
  vermutlich nicht nötig, da Oracle-Kommentare vorhanden.
- **Pakete/Stücklisten – Bestand** (geprüft 2026-11-19, `SHC`, Artikel 947207, Lager 72):
  Paketartikel (`T051ART.KZSL = 'P'`) haben **keinen eigenen Satz in `T075LAG`**. SHCWare
  (Artikelinfo UP012) zeigt als „verfügbar“ die Anzahl kompletter Pakete aus den Komponenten:
  `MIN(TRUNC(T075LAG.VERF der Komponente / T060STL.MENUA))` über alle Zeilen von
  `T060STL` mit `HARNR = Paketartikel`, `SATZART = 'STUELI'` (Join `T060STL.MANR, UARNR` →
  `T075LAG.MANR, ARNR` + Lager). Abfragen, die nur `T075LAG` zum Artikel lesen, liefern für
  Pakete Bestand 0. `KZSL` `S` (Stückliste) / `K` (Konfiguration) noch nicht geprüft.
- **EANs `T080EAN`** (2026-11-19, `SHC`): Ein Artikel darf laut Fachbereich **mehrere EANs**
  haben (PK ist `EAN, MANR`, nicht `ARNR`). In `SHC`/`MANR = 46` betrifft das 13 Artikel
  (je 2 EANs); `ART` und `VEREVK` sind dort leer, `T051ART` hat kein EAN-Feld → es gibt kein
  Kennzeichen für eine „Haupt-EAN“. Ein Join `T051ART` → `T080EAN` vervielfacht also Zeilen;
  für „eine GTIN pro Artikel“ eine Regel festlegen (z.B. `ROW_NUMBER() … ORDER BY RECNUM`).
  Änderungsprotokoll für Stammdaten: `T310CP1` (Kopf: `DATUM`, `SAC`, `TABELLE`, `KEYINHALT`)
  → `T310CP3` (Felder alt/neu) über `CID, TABELLE`.
- **Zusatzinfos `T336INFA`** (2026-11-19, `SHC`): je `MANR, ARNR, INFOKZ` eine Zeile für `A44` und `A38`
  (keine Dubletten trotz fehlendem `SART`-Filter). Bedeutung von A44/A38 noch unbekannt (Feldkatalog `T335INFO`).
- **Lieferanten-Zusatzinfos:** `KBS_Helper.get_T337InfP_AsNumber('LIE', '<INFOKZ>', KRNR)` liest `T337INFP`
  (z.B. `A20`, `A21` = Vorlaufzeiten in Tagen in der Bestandsdatei). Geprüfte Abfrage:
  `queries/kbs_bestandsdatei_lager72.sql`.

## Auf eigener DB bestätigt
- **Zusatzinfos `T337INFP`** (bestätigt 2026-11-19, SHC/MANR 46): PK `SART, INFOKZ, MANR, SART56, ADRN`,
  einzige Datenspalte `INHALT1` (VARCHAR2(1000)), keine weiteren Pflichtfelder.
  Kunden-Zusatzinfo: `SART = 'KND'`, `SART56 = 'K'` (= `T056AD.SART`), `INFOKZ` = Infoschlüssel,
  z.B. `'LNR'`. Join: `u.manr = t.manr AND u.adrn = t.adrn AND u.sart56 = t.sart AND u.sart = 'KND'
  AND u.infokz = '…'`. Nicht jeder Kunde hat eine Zeile → `LEFT JOIN`. Per SQL neu angelegte Zeilen
  (nur PK + `INHALT1`) werden im SHCWare korrekt angezeigt.
  **Immer `SART` und `SART56` mitfiltern** (geprüft 2026-12-08): unter `SART = 'KND'` gibt es neben
  `SART56 = 'K'` auch `SART56 = 'AD'` (z.B. `INFOKZ = 'M3'`: 1.942 × `K`, 113 × `AD`). Ohne den Filter
  liefert eine skalare Unterabfrage auf `MANR, INFOKZ, ADRN` zwei Zeilen → ORA-01427.
  Kunden-Infoschlüssel bei KBS u.a.: `U6M` (Umsatz letzte 6 Monate), `ABCK` (ABC-Kunde), `M3`–`M15`,
  `S1`–`S16` (Vertriebsmerkmale; Labels im Feldkatalog `T335INFO`).
- **`T056AD` EDI-/Lieferantenfelder:** `ILN_RECHNUNG`, `ILN_LIEFERANT` (VARCHAR2(23), ILN 13-stellig),
  `KULI` (eigene Kundennr. beim Lieferanten), `VERB` (Verbandsnummer). Leere Werte sind bei MANR 46
  überwiegend NULL (~8.000–8.500 je Spalte), nur ~670 je Spalte `' '` → beim Löschen NULL setzen.
- **`BS` Betrieb 70 („MHC“, MEGAHERTZCOM) – Kundenstamm** (geprüft und aus Excel gepflegt 2026-12-22,
  `queries/bs70_kunden_excel_abgleich.sql`): 2.768 Kunden (9 inaktiv), davon 2.766 in der Excel.
  **Betrieb 30 vergibt dieselben Kundennummern an andere Kunden** (4 von 5 Stichproben) → `MANR` immer filtern.
  Abweichungen zur KBS (`SHC`):
  - ZUGFeRD: `T337INFP` `INFOKZ = 'ZUG'` mit **`J`/`N`** (KBS: `S13` mit `1`/`0`).
  - Mail Ansprechpartner: `T042WKOM` `ART = 'email1'` (Schreibweise genau so), `PERSNR` 0, `KENN` `K`, `FOLGE` 6. Daneben
    ältere Einträge `E-MAIL` (422), bewusst stehen gelassen. Ansprechpartner-Einträge: `e-Mail`, `FOLGE` 0.
  - Rechnungsmail: `ART = 'INVOIC'` (Großschreibung, KBS: `Invoic`), `PERSNR` 0, `KENN` `K`, `FOLGE` 13.
  - KommKz `TELKZ = 'E'` bei `email1` und `INVOIC` immer setzen (war bei `email1` durchgehend leer).
  - Es gibt `email1`-Zeilen mit leerer `NR` (rund 340) → vorhandene Zeile per `UPDATE` füllen, nur fehlende `INSERT`en.
  - Kreditorennummer der Excel = `T056AD.KULI`. Regeln des Benutzers: vorhandene Steuernummern (`REFNR`) nie ersetzen, führende
    Nullen behalten, Deutschland = `D`; `.` ist überall ein gewollter Wert und wird übernommen,
    **auch bei der USt-ID** (Benutzer 2026-12-22, bestätigt 2026-12-23). In Betrieb 70 wurden 1.521 Punkte bei `IDNR` auf
    Vorschlag von Claude trotzdem geleert (Schritt 9a); Nachtrag = Schritt 12 in `queries/bs70_kunden_excel_abgleich.sql`,
    am 2026-12-23 beauftragt, Ergebnis/`COMMIT` noch nicht bestätigt.
  - `IDNR` enthielt vereinzelt Werte mit führendem Tabulator (`trim()` entfernt ihn nicht).
- **`BS` Betrieb 30 – Kundenstamm** (geprüft 2026-12-23): 195.517 Kunden (1.620 inaktiv), überwiegend Privatkunden; Firmen meist
  `ANRS = 'Fa'` (rund 29.000). Kundenmail = `ART = 'E-MAIL'`, `FOLGE` 6 (rund 25.000), daneben 85.021 leere Zeilen mit `FOLGE` 0; die Art
  `email1` gibt es hier nicht. Rechnungsmail `INVOIC` (`FOLGE` 13) und ZUGFeRD (`ZUG`, `J`/`N`) wie Betrieb 70.
  - Gepflegt 2026-12-23 aus der Excel (32.477 Kunden, 30.149 im Stamm geändert), Ablauf in `queries/bs30_kunden_excel_abgleich.sql`.
    `FOLGE` gehört zum PK von `T042WKOM` → vorhandene Zeile ändern (Folge 0, 3, 6, 7 kommen vor), sonst entsteht ein zweiter Eintrag.
  - Mailadressen ohne Groß/Klein vergleichen (`lower`), USt-IDs ohne Leer-/Trennzeichen: 939 von 1.064 Abweichungen waren nur Schreibweise.
  - Anrede: `T056AD.ANRS` → `T057ANR.ANRS` (geprüft; `Fa` Firma, `He` Herr, `Fr` Frau, `HD`/`FD` Herr/Frau Dr., `FH` Frau und Herr).
    Viele Kürzel im Bestand (`AH`, `Fi`, `FA`, `AU` …) stehen nicht in `T057ANR`. Groß/Klein zählt.
  - Regel des Benutzers (2026-12-23): `.` in der Excel überschreibt auch **vorhandene** USt-IDs und Leitweg-IDs; leere Zellen ändern nichts;
    ZUGFeRD `J` ohne Rechnungsmail → Kundenmail (`EMAIL1`) als `INVOIC` nehmen.
  - Folge davon: 8 Kunden der TU Darmstadt (z.B. 21529) haben seitdem `.` statt der Leitweg-ID `06411000-6570111608628-83` → bei abgelehnten
    E-Rechnungen hier zuerst nachsehen; alte Werte in `T056AD_BAK_20261223`.
  - USt-ID prüfen: Prüfziffer deckt Tippfehler auf (DE: 9 Stellen, ISO 7064 Mod 11,10); häufige Fehler: `AT` statt `ATU`, belgische Nummer
    ohne führende `0`, `CH` statt `CHE`, Steuernummer im USt-Feld. Ob die Nummer zur Firma gehört, zeigt nur VIES/BZSt.
  - Import kontrollieren: nach dem Laden immer Zeilen **und** gefüllte Werte je Spalte mit der Datei vergleichen (hier war eine ältere Fassung
    geladen) und den Namen gegen `T056AD.NAME` prüfen (fand 2 falsch zugeordnete Kundennummern: 99559, 87550).
  - Offen: Test-E-Rechnungen (USt-ID `.`, TU Darmstadt ohne Leitweg-ID); USt-ID klären bei 28544, 306444, 358715; Rechnungsmail für 28096
    (ZUGFeRD `J`); Land bei 28506, 323892, 361886, 367066.
  - `T042WKOM` hat in `BS` keinen DATEV-Trigger (anders als `SHC`): Mailänderungen werden nicht für DATEV vorgemerkt.
- **Länderstamm `T065SCH`, `SART = 'LS'`** (`BS`, geprüft und bereinigt 2026-12-22, `queries/bs_laenderstamm_pruefen.sql`):
  `SCHL` = Kürzel in `T056AD.LAND`, `TEXT4` = Name, `TEXT2` = zweistelliger ISO-Code, `ISOCODE` = **dreistelliger** ISO-Code
  (`V000COUNTRIES.ID`, z.B. `BEL`; Vorgabe Benutzer). Steht nur unter `BETR = 0`, gilt also für alle Betriebe des Schemas.
  - Kürzel sind nicht durchgehend ISO: `A`, `L`, `F`, `H`, `G` (Griechenland), `C` (China), `SW` (Schweden), `DAN`, `FIN`, `PO`
    (Portugal), `ESP`, `ID` (Indien), `SL` (Slowenien, ISO `SI`), `USA`. `D` und `DE` sind gleich hinterlegt.
  - 2026-12-22: `LT`, `HR`, `EE`, `SL`, `IRAN`, `KAZ` angelegt (2026-12-23 auch `M`, `RO`, `ZA`, jetzt 51), `ISOCODE` aller Länder dreistellig, 193 falsche Kürzel in
    Betrieb 30 berichtigt (`De`, `d`, `009`, `Polen` …). `T056AD.LAND` ist ein Freitextfeld ohne Prüfung gegen den Stamm
    → Prüfabfrage (Schritt 1/3) bei Bedarf wiederholen. **`HS`, `SHC`, `SLDV` noch nicht geprüft.**
  - Beim Zuordnen nicht nur nach dem Kürzel gehen, sondern PLZ/Ort ansehen (`P` war Polen, `S` zweimal Deutschland, `Austr` Wien).
- **E-Rechnung: Land und USt-ID** (Quelltext `BS` gelesen 2026-12-22: `SHC_RAMAIL`, `SHC_UTL_ISOCODES`; Testrechnung steht noch aus):
  - Land: `fGetIso_Country` sucht das Kürzel in `T065SCH` (`LS`), Groß/Klein zählt (`De` ≠ `DE`), und übersetzt `ISOCODE` über
    `V000COUNTRIES` in den zweistelligen Code. Zweistelliger `ISOCODE` wird ersatzweise direkt genommen (mit Warnung im Log).
    Kürzel fehlt oder `ISOCODE` ungültig → **kein Land in der Rechnung**. Land leer → Betriebsstamm `T070BETR.FR11`.
  - USt-ID des Käufers (`T653ZRAK.USTIDNR56`) wird ausgegeben, sobald sie nicht leer ist → `.` als Platzhalter landet in der Datei.
  - Leitweg-ID: `T056AD.LEITWEGID` → BuyerReference.
- **E-Rechnungsversand je Kunde `T679ERK`** (Programm SHC679K; `BS`, Werte gesehen 2026-12-28, `queries/bs_shc679k_xrechnung_import.sql`):
  - PK `MANR, KDNR, ART`: ein Wechsel von `M` (eMail) auf `XR` (XRechnung) ist ein **neuer Satz**, der alte `M`-Satz bleibt stehen.
  - Kennzeichen `J`/`N`; `AUSGABEDATEIEN` bei `XR` `XML`/`ALL`, bei `M` in der Regel leer (= alles); `XML_VERSION` = Spalte `VERSION`
    aus `VSHC679K_XML_VERSION` (z.B. `SHC_XR_3.0`), bei `M` leer. Leere Felder sind NULL, nicht `' '`.
  - Grundeinstellungen je Betrieb in `T679ERS` (Oracle-FK über `MANR`), bei `BS` für 30 und 70 vorhanden. Keine Trigger auf `T679ERK`.
  - Betrieb 30: `M` immer an die Kundenadresse, `XR` immer an die eigene Adresse `rechnungsversand@…` plus Ausdruck auf `BS1`.
    Gewollt: die XRechnungen werden dort nachbearbeitet, bevor sie zum Kunden gehen (Benutzer 2026-12-28).
  - Quelltext gelesen 2026-12-28 (`SHC_RAMAIL`, `SHC_FAKT`):
    - `Add_Rechnungsnummer` (Z. 1245) legt **je `T679ERK`-Eintrag** eine Versandposition in `T679ERP` an; mehrere Arten je Kunde sind
      vorgesehen, `M` und `XR` nebeneinander heißt also beides wird versendet.
    - Einträge des Musterkunden (`T070BETR.DEFK`, `BS`: 100000) gelten für alle Kunden ohne eigenen Eintrag derselben Art.
    - Vorrang vor `T679ERK.MAIL` hat die Rechnungsmail am Auftrag (`T381ZUSA.RECHNUNGSMAIL`), dann `R-MAIL` (`T042WKOM`, `SART = 'AN'`)
      der Lieferanschrift (`T071LBAN.ANSNR`).
    - Beim Versand nimmt Z. 4021 die Adresse aus dem **aktuellen** `T679ERK`-Eintrag, nicht aus der Position → Einträge erst löschen, wenn
      keine offenen Positionen (`STATUS` unter 4) dieser Art mehr da sind.
    - `Update_Mail_Adresse` (Aufruf aus SHC679) filtert nicht nach `ART` → bei Kunden mit mehreren Arten falsche Adresse möglich.
    - `SHC_FAKT.isLaufWechsel`: Kunden mit `XR` (oder `ZF` außer EXTENDED) bekommen nur eine Lieferung je Rechnung.
    - `T679ERP` = Versandpositionen je Rechnung, `STATUS`: 0 neu, 1 gedruckt, 2 übertragen, 3 abgeholt, 4 versendet, 9 gelöscht.
  - Nachtlauf (`BS`, geprüft 2026-12-31): Stapeljobs stehen in `T380JSEL` (`PROG`, `JOBNR`, `MAND`, `VERARB` = letzte Ausführung), nicht als
    Oracle-Job. Betrieb 30 ab 23:00 Uhr mit Faktura (`AB010`) **und** Versand (`SEL679`, je ein Job für `M` und `XR`); Betrieb 70 ab 20:45 Uhr
    nur Faktura, der E-Rechnungsversand läuft dort von Hand über SHC679.
- **Lastschriftkunden** (`BS`, geprüft 2026-12-31): maßgeblich ist `T056AD.KZBK` 7/8 (SEPA). 1 (Abbuchungsauftrag) und 2 (Einzugsermächtigung) sind
  Altbestand ohne Mandat und ohne Rechnungen 2025/2026; `T081AUK.BKEZ` und die Lastschriftläufe in `T770ZAVW` werden nicht genutzt.
- **Trigger auf den Stammdatentabellen** (`BS`, Code gelesen 2026-12-22):
  - Jedes `UPDATE` auf `T056AD` ruft `shc_Datev.Merke_Adressnummer` auf (auch ohne echte Änderung), die Adresse wird für DATEV
    vorgemerkt → nur wirklich geänderte Zeilen und alle Felder in einem `UPDATE` schreiben, Buchhaltung vorher informieren.
  - Änderungen an `T056AD` protokolliert SHCWare in `T310CP1`/`T310CP3` (nicht `LEITWEGID`).
  - `T056AD_PLZ_ORT_LISTE` schreibt PLZ/Ort in `T065SCH` (`SART = 'ORT'`), läuft nur bei Änderung von `PLZ`/`ORT`/`PLZPSF`/`PSFORT`.
  - `T051ART` (Code gelesen 2026-12-31): Änderungen werden in `T310CP1`/`T310CP3` protokolliert, an die LVS-Schnittstelle
    (`UH_T051ART_LVS_001`) übergeben und bei aktiver Kasse zur Replikation vorgemerkt. Matchcode nur bei `ARB1`/`ARBE`/`ARNR`/`FRA21`;
    neue `KRNR` bucht die Statistik `T158ARST` um; `KAGR`/`SCAL`/`FONR`/`KRNR`/`PRGR` ziehen `T051KALK` nach.
  - `WECO` darf nicht geändert werden, wenn Buchungssätze (`T742BUPO`) existieren → ORA-20001.
  - `T042WKOM`: `RECNUM` kommt aus der Sequenz, `TELNR` leer → `' '`; Telefonumwandlung nur bei `TELKZ` `T`/`F`.
    `T065SCH`: `RECNUM` ebenfalls per Trigger (`_ORAFLEX`).
- **Stammdaten aus Excel aktualisieren:** bewährter Ablauf in `queries/t056ad_excel_abgleich_kunden.sql`
  (Hilfstabelle `TMP_…` → Vorschau → Sicherung `<TABELLE>_BAK_YYYYMMDD` → UPDATE/MERGE ohne
  AutoCommit → Prüfung → COMMIT). Excel-Spalten mit ILN/Nummern vorher als Text formatieren.
  Excel-Spalten im Kundenexport: `LIEFERANTNR` = `T056AD.KULI`, `VERBAND_KDNR` = `T056AD.VERB`,
  `LNR` = `T337INFP` (`INFOKZ = 'LNR'`, bisher immer gleich `KULI`); `VERB` kann auf eine andere
  Kundennummer zeigen (Zentrale, z.B. 29280 → 17285).
  Vor dem Update **Vorschau je Feld** (Schritt 2b: gelöscht/geändert/neu/unverändert) und
  Namensprüfung ausführen; Regel „leere Excel-Zelle = Wert löschen“ jedes Mal mit dem Benutzer
  bestätigen (2026-12-02 bestätigt).
  Läufe: 2026-11-19 (413 Kunden), 2026-12-02 (665 Kunden: 225 × T056AD, 223 × LNR; dabei
  `KULI`/`LNR` bei 104 Kunden laut Excel von `693634` auf `69363` korrigiert),
  2026-12-11 (5.018 Kunden, Rechnungsmail `Invoic` + Namen + ZUGFeRD, siehe
  `queries/t042wkom_invoic_excel_abgleich.sql`).
  **Excel-Kopfzeilen der KBS** (Mario Krancher): Zeile 1 = Tabelle, Zeile 2 = Spalte, z.B.
  `T056ADK` = `T056AD` mit `SART = 'K'`, `T337INFP_1` / `INHALT1_S13` = `T337INFP.INHALT1` mit
  `INFOKZ = 'S13'`. Spalte `Name2` = `T056AD.ERGB` (Name3/Name4 heißen gleich).
  **Stolperfallen beim Excel-Import (2026-12-11):**
  - Hyperlink-Bereiche in der Excel (z.B. `F3078:F3178`) tragen einen Anzeigetext; Werkzeuge wie
    openpyxl (normaler Lesemodus) füllen damit **leere** Zellen → nur Zellwerte lesen
    (openpyxl `read_only=True`) und Auffälligkeiten mit dem Benutzer gegenprüfen.
  - Einfügen per Zwischenablage ins Grid verfälscht Zeichen außerhalb Latin-1 bzw. Windows-1252-
    Sonderzeichen (– ´ ‘), in der DB als Bytes 0x96/0x91 gespeichert → in Namensfeldern den
    DB-Wert übernehmen statt den Excel-Wert (Prüfung mit `dump(spalte)`).
  - `trim()` entfernt keine geschützten Leerzeichen (0xA0) → solche Werte erscheinen in der
    Vorschau als „geändert“, obwohl sie gleich aussehen.
  - Exporte, die aus SHCWare stammen, können Felder leer zeigen, die in SHCWare gefüllt sind
    (2026-12-11: 106 × `ERGB`) → Löschungen in Namensfeldern immer einzeln vorlegen; gewollt war nur das
    Entfernen von Nummern (GLN/ILN/VAT, „ZR-NR. … Abrechnung Gilde“, „Kreditor …“) und Einzelfälle.
  - Während des Abgleichs kann parallel in SHCWare gepflegt werden → Detailabfrage (alt → neu)
    direkt vor dem Update wiederholen und mit dem ersten Export vergleichen.
- **Automatischer Datenversand `T499ISEL7`** (geprüft 2026-11-22, SHC): PK `AUSART` (Name der
  Ausgabeart, **kein** `MANR`), Abfrage in `LSQL` (CLOB). Keine Historie, keine Sicherungskopie in
  irgendeinem Schema. Der Versandjob läuft um ca. **05:00** und erzeugt je Ausgabeart mehrere
  Abfragen um den `LSQL`-Text herum: `Begin DECLARE Cursor c1 is <LSQL> …`,
  `select count(*) from (<LSQL>)`, `select * from (<LSQL>)` und eine großgeschriebene Fassung
  ohne Zeilenumbrüche. `PERIODE` kennt neben den kommentierten Werten (T/M/W/X/Q/J) auch **`'A'`**
  (Bedeutung unbekannt, z.B. `BESTAND KBS WEB`).
- **Alten Wert einer Spalte wiederfinden** (z.B. überschriebenes `LSQL`): Flashback
  (`AS OF TIMESTAMP`) reicht nur Stunden zurück; nach 2 Tagen kam `ORA-01555`. Den Text einer
  dynamisch ausgeführten Abfrage findet man in **`V$SQL` / `V$SQLAREA`** (Benutzer hat Leserechte;
  Text war nach 2 Tagen noch da): Filter auf `LAST_ACTIVE_TIME` vor der Änderung, Kandidaten mit
  aktuellen Texten vergleichen (Leerzeichen per `REGEXP_REPLACE(…, '\s', '')` entfernen,
  `DBMS_LOB.INSTR`). Ablauf: `queries/t499isel7_alten_lsql_wiederfinden.sql`.
- **Seriennummern `T093NR`** (bestätigt 2026-11-23/24, SHC/MANR 46): eine Zeile je Seriennummer,
  Bezug zum Auftrag über `MANR, AIBENR (= AINR), PONR (= Auftragspos.), LAUF (= Lieferungslauf)`.
  `RECNUM` setzt der Trigger `T093NR_ORAFLEX` bei jedem INSERT aus der Sequence `T093NR_DFSEQ`
  (mitgegebener Wert wird überschrieben; Quelltext gelesen).
  Beobachtete Befüllung durch SHCWare (Zeilen Sep.–Nov. 2026): `BLNR = 0` (auch bei längst gedruckten/
  berechneten Lieferscheinen), `BEDA` = Datum der Erfassung (kann nach dem Lieferdatum liegen),
  `KONT` = Kundennr., `MENGE = 1`, `PREIS`/`RENR`/`REDA` fast immer NULL, `FRN1_LG` = Lagernummer
  (KBS: 72). Bei Teillieferungen steht die Seriennummer im `LAUF` der jeweiligen Lieferung (2, 3, 4 …).
  Für Artikel 110784 bzw. die Seriennummern `…020195…` gibt es keine Zeilen im Gerätestamm `T036SN`.
- **SHCWare-Anzeige der Seriennummern** (bestätigt 2026-11-24): Die Suche über die Auftragsnummer zeigt
  nur Seriennummern aus Lauf 1 (Gegenprobe 1619098: `P` aus Lauf 1 sichtbar, `P1929438` aus Lauf 2 nicht).
  Per SQL nachgetragene Nummern in Lauf 1 werden dort angezeigt.
- **Rechnungsdruck und Seriennummern – OFFEN** (Stand 2026-11-24):
  - Nachträglich (nach dem Rechnungsdruck) per SQL in `T093NR` erfasste Nummern erscheinen auf dem
    Rechnungs-Duplikat **nicht** (Rechnungen 506133, 505980). Auch zusätzliche Zeilen in `T487KOM4` ändern
    daran nichts (505980).
  - Rechnung 504576 (1617025 Lauf 2, Nummern von SHCWare vor der Rechnung erfasst) zeigt die Nummern im
    Duplikat.
  - Ursache **unbekannt**. Kein Unterschied gefunden in `T093NR`, `T487KOM4`, `T087POLI.GERE/STAT/FSTAT`,
    `T089KTXT` (keine Kurztexte bei beiden Aufträgen).
  - `T487KOM4` wird laut `ALL_DEPENDENCIES` von keinem Druck-Package gelesen (nur `SHC_ONLKOM*`,
    `SHC_T056AEN`, `SHC_T056L`).
  - `T093NR` lesen u.a. `REP_REPORTCURSOR_PKG`, `NET_REPORT_PKG`, `SHC_FAKT`, `SHC_FAK1`,
    `SHC_DRUCKVK_ST`, `SHC_LE_DRUCK` (vollständige Liste über `ALL_DEPENDENCIES`). Nächster belastbarer
    Schritt: deren Quelltext (`ALL_SOURCE`) an den `T093NR`-Stellen lesen oder SHCWare-Support fragen.
- **Rechnungsdruck-Zwischentabellen** (bestätigt 2026-11-24): Jeder Druck einer Rechnung, auch ein Duplikat,
  erzeugt eine neue `DRUCKID` in `T653ZRAK` (Kopf) / `T655ZRAP` (Positionen); ältere Drucke bleiben stehen.
  `T653ZRAK.AUSDRUCK` ist nicht der Druckzeitpunkt (bei allen Drucken einer Rechnung gleich, 00:00).
  Seriennummern stehen weder in `T655ZRAP.SP41–SP100` noch in `KTEXT1_VOR`/`KTEXT2_NACH` (geprüft an 504576).
- **Kommissionierung `T487KOM1/3/4`** (bestätigt 2026-11-24): `T487KOM3` = kommissionierte Position
  (`AINR, LAUF, POS`, kein `MANR`; Mandant über `T487KOM1.MANR` via `KOM3.IDKOM1 = KOM1.ID`).
  `T487KOM4` = Seriennummern dazu (`IDKOM3` → `KOM3.ID`, Oracle-FK; `IDKOM1`), von der Kommissionierung
  gleichzeitig mit `T093NR` geschrieben. Befüllung: `BLNR = 1`, `BEDA` NULL, `KDNR`, `ARNR`, `MENGE = 1`.
  `ID` aus Sequence `T487KOM4_SEQ`, kein Trigger. Nicht jeder Auftrag ist kommissioniert (1620725 hat
  keine `T487KOM3`-Zeile).
- **Kennzeichen `T087POLI.GERE`** („Gerätenr. erfasst J/N“) passt nicht zu vorhandenen Seriennummern: von
  ~4.060 Lieferpositionen mit Seriennummern (AINR ≥ 1615000) haben 514 `J`, 3.343 `N`, 205 `' '`.
- Kunden schreiben „Auftrag/01“, „/02“ = Lieferschein-Lauf. Seriennummern teils mit Leerzeichen
  („FR 020195922“); in `T093NR` stehen sie ohne.
- Nacherfassung per SQL: `queries/t093nr_seriennummern_nachpflegen.sql` (inkl. Änderungsprotokoll).
- **`ALL_DEPENDENCIES`**: zeigt, welche Packages/Trigger/Views eine Tabelle verwenden – belastbarer
  Einstieg, um Programmlogik zu finden, statt zu raten.
- **Dictionary-Abfragen:** `ALL_TAB_COLUMNS.DATA_DEFAULT` und `ALL_TRIGGERS.TRIGGER_BODY` sind `LONG`
  → nicht in `UNION ALL` verwenden (ORA-01790); Trigger-Quelltext über `ALL_SOURCE`.
- **Auftragsbezogen bestellen / Rückstände `T088RUE`** (SHC/MANR 46, 2026-12-16, Anfrage „Keine weiteren Sätze
  zum Auflösen vorhanden“ bei Artikel 23501153):
  - `T088RUE.BENR` steuert, ob ein Rückstand noch bestellbar ist: `0` = offen (Annahme, nicht im Bestand gesehen),
    `> 0` = Bestellnummer, `-2` = bei Auftragserfassung war schon eine offene Bestellung da, `-1` = anderweitig
    bestellt (Kommentar). Im Bestand gesehen: `> 0` und `-2`.
  - Befund: 3 Rückstände (je 1 Stück, 3 Aufträge), 1 × echte Bestellung (1 Stück, auftragsbezogen für den ersten
    Auftrag), 2 × `-2` → kein Satz mit `BENR = 0`; auch ein neuer Testauftrag erscheint nicht im Bestellvorschlag.
  - **Code gelesen (2026-12-16, `ALL_SOURCE`, Owner `SHC`):**
    - Meldung = Fehlercode 1050 in `SHC_EK001` (Z. 657, als „nur Hinweis“ eingeordnet); kommt, wenn
      `SHC_EK001.Aufloesung` schon im ersten Durchlauf nichts findet (Z. 21166–21169).
    - `SHC_AB001.SaveRueckstandPosition` (Z. 9579 ff.) schreibt `T088RUE.BENR`: Standard `0`, Hauptkomponente
      Stückliste/Paket `-1`, sonst Ergebnis von `SHC_AB001_L.CheckIsBenrChange` (Z. 7478–7700).
    - **`-2` = „genug bestellt“** (Z. 7669–7677): `T075LAG.BEME − T075LAG.RUME − Rückstand der neuen Position > 0`
      (Lagerstamm von Betrieb/Lager/Artikel der Position). Es zählt also der **Bestellbestand des Lagerstamms**,
      nicht die einzelne Bestellung – offene Lagerbestellungen oder ein falscher `BEME` lösen die `-2` aus.
    - Prüfung entfällt (Vorschlag wird immer gebildet, Z. 7630–7644) bei: Sammelartikel, Geschäftsart
      Direktlieferung (`T065SCH` `SART='GA'`, `SCHALT2='D'`), Einkaufs-Hinweistext an der Position
      (`T088RUE.HTEXT` / `T386POS_ZUSI.EK_HTEXT`), `T051ART.KZAF='1'`, `T086AUP.KZFL='N'`, `NEGA='2'`,
      **Konstante `BE_VORSCHLAG = 'J'`** (Programmparameter, HD 237035), Kollegenlager, Positionslieferant ≠
      `T051ART.KRNR`, Kundenwunschtermin > heute + 14 Tage, EDI-Angebotsnr., Satz in `T088KL`, Bauprodukt mit
      Hersteller, Auftragsart `T012AART.PA100 = 'M'` (Abruf). Ein aus der Dispo gesetztes `-1` bleibt stehen.
    - Lagerstamm geprüft (Lager 72): `BEME = 5`, `RUME = 3` (= Summe `T088RUE.MENGE`), 4 offene `T146BEP`-Positionen
      (6 Stück): 1 auftragsbezogen, 2 Lagerbestellungen (`AINR = 0`; 3 Stück vom 03.12., 1 Stück vom 16.12.),
      1 Reparaturbestellung (`BART = 'BP'`, anderer Lieferant). Formel ergibt bei jedem neuen Auftrag > 0 →
      die `-2` ist **programmgemäß**: die Lagerbestellung deckt die Rückstände. Kein Fehler, kein DML nötig.
      „Offen“ = `T146BEP.STAT` nicht `E`/`L` (Annahme). Welche Position nicht im `BEME` zählt (5 ↔ 6) und der
      Wert von `BE_VORSCHLAG` sind nicht geklärt.
    - Vorgehen für solche Anfragen: `queries/kbs_rueckstand_nicht_bestellbar_analyse.sql`.
    - **Abgeschlossen 2026-12-16:** Kunde mit der Erklärung zufrieden; keine Änderung an Daten oder Einstellungen.
  - Join Rückstand → Bestellung (an 1 Zeile bestätigt): `T141BEK` über `MANR, BENR`; `T146BEP` über
    `MANR, BENR, PONR = T088RUE.BPOS`. Rückbezug stimmt: `T146BEP.AINR/APOS` = `T088RUE.AINR/AUFPOS`.
  - Artikelstamm war unauffällig (`BEWC = 'B'`, `FRN8` Einkaufssperre 0, Lieferant gefüllt) – erst Rückstände
    prüfen, dann Stammdaten.

## User-Exits (Programm SHC471U, Tabelle `T471UEXIT`) – SHC/KBS, Inhalt gesichtet 2026-12-15
- Eine Zeile je Exit (`USER_EXIT` = PK, **ohne `MANR`** → gilt für das ganze Schema), `DSQL` = anonymer
  PL/SQL-Block (mit oder ohne `Declare/Begin/End`), `TEXT` = nur Bemerkung (wird nicht ausgeführt),
  `SAC`/`DATUM` = letzter Bearbeiter. Leeres `DSQL` = Exit ohne Wirkung.
- Der Code greift direkt auf die **Package-Variablen** des Programms zu, z.B. Auftragserfassung:
  `shc_ab001.row_t081auk.<spalte>` (Kopf), `shc_ab001.row_t082auli`, `shc_ab001.row_t086aup`,
  `shc_ab001.row_t381zusa`; Einkauf: `shc_ek001.row_t141bek`. Zuweisung ändert den Wert, der gespeichert wird.
- Neuer Auftrag erkennbar an `nvl(shc_ab001.row_t081auk.ainr, 0) = 0` (so in `SHC_AB001.INITAUFTRAG` verwendet).
- Rückmeldung an das Programm: `SHC_UTIL.gvDynErrMsg := '<Text>'` plus `SHC_UTIL.gvDynContent := 'FALSE'`
  (Abbruch) bzw. `'TRUE'` (nur Hinweis). Weitere Helfer: `shc_current_sac`, `shc_session.get_betr`,
  `shc_util.get_parameter('<NAME>')`, Protokoll `shc_protokoll('UEX_PROT', '<Exit>', '<Text>', shc_session.get_betr, 0)`.
- Bei KBS belegte Exits (11 Zeilen): `SHC_AB001.INITAUFTRAG`, `.LOADAUFTRAGDEFAULTS` (löscht bei `AART = 'RR'`
  Versandart/Tour; seit 2026-12-16 zusätzlich Fakturiersperre je Branche; läuft nach dem Laden der
  Kundenvorgaben, siehe unten), `.SAVEKOPF`, `.VALIDATE_KOPF`,
  `AB003.PRINT_AB` (Pentagast-XML), `SHC_EK001.SAVEKOPF`, `SHC_REPORT_DB.BUILD_10G_URL`, `SHC401EM.SET_VARIANTE`,
  `SHC690VVG.PRUEF_FERTIG`; leer: `AB003.ABSCHLUSS_AUFTRAG`, `SHC_AB001.SAVE_VALIDATE` (Code steht nur in `TEXT`).
- **Quelltext lesbar** (nicht `wrapped`): `ALL_SOURCE`, Package `SHC_AB001` (Body ~38.000 Zeilen). Stichprobe über
  266 Trefferzeilen 2026-12-15: `SHC`, `HS`, `SLDV`, `BS` zeilengleich; `COCO` = älterer Stand.
  Aufruf im Code: `SHC_UTIL.Call_UserExit('<Name>')`.
- Aufrufstellen in `SHC_AB001` (Zeilennummern Body, Stand 2026-12-15): `LOADAUFTRAGDEFAULTS` am Ende von
  `LoadAuftragDefaults` (3257), `INITAUFTRAG` am Ende von `InitAuftrag` (4852), `VALIDATE_KOPF` (5195) und
  `SAVEKOPF` (5287, 5436) in `SaveKopf`. `SaveKopf` läuft sehr oft (auch aus Druck/Storno/Positionsteil).
- Der Kundensatz liegt als öffentliche Package-Variable `shc_ab001.row_t056ad` vor (Spec Zeile 86) → im Exit
  kein eigener `SELECT` auf `T056AD` nötig.
- **Fakturiersperre:** `LoadAuftragDefaults` belegt `row_t081auk.kzporto := row_t056ad.faktsp` (3144) und kopiert
  den Wert nach `row_t082auli.kzporto` (3146) – **vor** dem Exit-Aufruf. Wer `KZPORTO` im Exit setzt, muss
  deshalb Kopf (`T081AUK`) **und** Lieferscheinkopf (`T082AULI`) setzen. Weitere Stellen, die `KZPORTO` setzen:
  `SaveKopf` (5229: `:= 1` nur bei **Vorkasse**-Vertrag, Auftragsart ≠ Anzahlungsart, Lieferschein-Status ≤ 4);
  16919: `:= 2` plus `PORTO`, wenn `SHC_Anfuhr.Anfuhrkosten_Springer` > 0 liefert (Status ≤ 2, Lauf 1) – würde eine
  `1` überschreiben; Übernahme aus Gutschriftsgrund (`T065SCH` `SART = 'GGRUND'`, `ZAHL2`, Zeile 24649) ist auskommentiert.
- **Fakturierung und Sperre** (Quelltextsuche `USER_SOURCE` KBS, 2026-12-31): Die Faktura prüft nur `T082AULI.KZPORTO = 1`
  (`SHC_FAKT` 12324 „Ausstieg 11 - Fakturiersperre (Kzporto = 1) ist gesetzt“, `SHC_FAK1` 8742 `Not In (1)`). `T056AD.FAKTSP`
  liest sie nicht; gelesen wird es fachlich nur bei der Neuanlage (`SHC_AB001` 3144), sonst nur in Adresspflege-/Übernahme-Packages und
  Triggern. → Sperre im Kundenstamm wirkt nicht auf schon vorhandene Lieferungen. Nur Trefferzeilen gelesen, nicht mit Testlauf geprüft.
  Herkunft bei weiteren Lieferungen: Rückstandszuteilung nimmt `KZPORTO` aus dem Auftragskopf (`SHC_EK010_4` 1302), Split beim Druck aus
  der bisherigen Lieferung (`SHC_LE_DRUCK` 15573). Daten passen dazu: vorige Lieferung 0, Auftrag 1 → neue 1 in 65 Fällen (0 in 35).
  SHCWare setzt/löscht die Sperre an anderer Stelle selbst per `UPDATE T082AULI SET KZPORTO = 1/0` (`SHC_KIB_ABFRAGEN.doClearing`,
  982–996, nur Lieferung, nicht Auftragskopf). Auftragsarten KBS: `AL` Lieferangebot, `GA` Rücksendung, `GD` Gutschrift Preisdifferenz,
  `LE` Lieferschein, `LG` Garantie, `LR` LS Reparatur, `RR` Reparaturauftrag.
- `LoadAuftragDefaults` läuft bei der **Neuanlage** (in `InitAuftrag`, Zeile 4702, auch beim Belegimport über
  `row670`) und beim **Kundenwechsel** im Auftrag (Zeile 31314) – nicht beim Laden/Speichern bestehender Aufträge.
  Der Rückgabewert des Exits `LOADAUFTRAGDEFAULTS` wird nicht ausgewertet (keine Meldung/kein Abbruch möglich).
- Meldungslogik bei `VALIDATE_KOPF` (Zeile 5195 ff.): gefülltes `gvDynContent` → Fehler 1018 mit `gvDynErrMsg`
  (max. 300 Zeichen); `'TRUE'` = Abbruch, anderer Wert = nur Hinweis (umgekehrt zu `SHC690VVG.PRUEF_FERTIG`).
- Beim Wandeln eines Belegs wird `LoadAuftragDefaults` laut Kommentar (23272) **nicht** aufgerufen.
- **Daten KBS (MANR 46, geprüft 2026-12-15):** `T056AD.KDSTAT` steht ohne Leerzeichen/Vornullen (`'43'`).
  Branchen 22/23/43/59/64/69 = 287 Kunden (29/5/104/63/19/67), alle mit `FAKTSP = 0`. `T081AUK.KZPORTO` der
  letzten 12 Monate: fast nur 0; `1` bei 55 Aufträgen (`LE` 36, `LV` 16, `LG` 3 – wird also schon von Hand
  gesetzt); `4` bei 5 Aufträgen (Bedeutung unbekannt, nicht im Spaltenkommentar); `2` kommt nicht vor
  (Anfuhrkosten-Automatik also nicht aktiv).
- **Anfrage KBS 2026-12-11** (Fakturiersperre je Branche): Lösung = Zusatzblock im Exit
  `SHC_AB001.LOADAUFTRAGDEFAULTS`, der bei `KDSTAT` in der Liste und `KZPORTO = 0` Kopf und Lieferscheinkopf auf 1
  setzt. **Eingebaut und mit Mario Krancher (KBS) getestet am 2026-12-16** (laut Benutzer erfolgreich): Branchen
  22/43/59/64/69 (282 Kunden; 23 gestrichen), nur Fakturiersperre, alle Benutzer und Auftragsarten.
  Damit bestätigt: Zuweisung an `shc_ab001.row_t081auk`/`row_t082auli` im Exit `LOADAUFTRAGDEFAULTS` wirkt,
  Zugriff auf `shc_ab001.row_t056ad` funktioniert. Nicht festgehalten: Verhalten beim Wandeln.
  Code, Einbau, Testfälle: `shc-aenderungen/KBS_UserExit_Fakturiersperre_Branche.md`.
- **Freigabesperre** (AB001, Block „Änderungspositionen“): `T081AUK.ANTX` (`J` = Lieferungen dürfen nicht
  freigegeben werden), Grund = `T081AUK.FRA5` (Textschlüssel); Vorbelegung aus der Auftragsart
  (`T012AART.PA64` in `S`/`J`, `LoadAuftragDefaults` Z. 3138). Aus Kommentar/Quelltext, mit Daten noch ungeprüft.
  Geprüft wird sie in `SHC_PRUEFUNGEN` (`PruefFreigabesperre`, Prüfmodi 94/98; `FehlerAus` macht daraus je
  Einstellung Fehler 2000–2999 oder Hinweis 3000–3999); gesetzt außerdem beim Wandeln (`SHC_AB001` Z. 23457)
  und von der Schnittstelle `SHC_ASSTEC`. Feldzugriffe der Maske laufen über `SHC_AB001_I.Set_/Get_t081auk_<spalte>`.
  KBS wollte sie am 2026-12-15 zusätzlich zur Fakturiersperre, hat das am 16.12. wieder gestrichen.
- **Maskenfelder ↔ Spalten:** Die Feldhilfe (F1) nennt Programm und Feld als `<Tabelle>_<Spalte>`, z.B.
  SHC056K „Branche“ = `T056ADK_KDSTAT`, AB001K „Fakturiersperre“ = `T081AUK_KZPORTO` → schnellster Weg von der
  Maske zur Spalte.
- SHC471U bietet in der Auswahl mehr Exits an, als Zeilen in `T471UEXIT` stehen (z.B. `AB001K.PRUEFUNG_FREIGABE`
  „Steuerung Freigabe aus dem Auftragskopf“, `AB001K.VALIDIERE_FREIGABE`, `AB001K.VALIDIERE_WERTE`,
  `AB001POS.FREI_INFO`, `AB001POS.MODI_MENGEN`); eine Zeile entsteht erst mit dem Speichern. Wo der Katalog
  der möglichen Exits liegt, ist ungeprüft.
- **Vorgehen bei einer Exit-Anfrage** (bewährt 2026-12-15): `queries/userexit_analyse.sql` – vorhandene Exits
  lesen → Aufrufstelle und Zielfeld in `ALL_SOURCE` suchen → Umfeld lesen (wann läuft der Exit, wer setzt das
  Feld sonst noch) → Datenprüfung → Code + Testvariante je Sachbearbeiter (`shc_current_sac`).

## Fremdbestand (Abfragen eines anderen SHCWare-Kunden)
Nur abgeleitetes, neutrales Wissen – Originale werden nicht im Repo gespeichert.
Alles hier gilt als **ungeprüft**, bis es auf der eigenen DB bestätigt ist.

- Paket 1 (122 Dateien, Migrationsskripte ca. 2001–2003): fast nur `INSERT … SELECT` 1:1 von
  einem Alt-Schema ins neue Schema → **kein Abfrage-/Join-Wissen**. Erkenntnisse:
  - Die alte FIBU (Tabellen `T1xx`, z.B. `T133EPOS`, `T132KONT`) existiert im aktuellen Schema
    nicht mehr; die FIBU liegt heute in `T7xx`/`T8xx` (z.B. `T741BUDA`, `T742BUPO`, `T800KONT`).
    Fremde Abfragen auf `T1xx`-FIBU-Tabellen sind daher nicht übertragbar.
  - `T083LAE` (Schnittlängen) mit `SART='E'`: `AINR` enthält die Bestellnummer
    → Join auf `T141BEK` (Bestell-Kopf) über `MANR` + `T141BEK.BENR = T083LAE.AINR`.

- Paket 2 (ca. 12.000 Dateien → 4.609 eindeutige `.sql`, davon 4.253 reine Auswertungen,
  überwiegend aktuelle SHCWare-Version, Schema `SHC`): 306 der 381 referenzierten
  T-Tabellen existieren auch bei uns. Daraus abgeleitet: **`schema/joins.csv`**
  (329 Tabellenpaare, je Paar die umfassendste häufige Join-Variante + Alternativen + Hinweise).

### Regeln aus Paket 2 (ungeprüft, aber vielfach verwendet)
- **Artikelstamm-Betrieb:** `T051ART.MANR` ist nicht zwingend der Mandant des Belegs, sondern
  `T070BETR.BETART` („Betriebsnummer für Artikelstamm“). Darum joinen viele Abfragen
  `T051ART` nur über `ARNR`. Sicher: `T051ART.MANR = (SELECT BETART FROM T070BETR WHERE MANR = <Beleg-MANR>)`.
  → **Geprüft 2026-11-19 (`T070BETR` aller Mandanten):**
  | Schema | MANR | BETART |
  |---|---|---|
  | `SHC` | 46 | 46 |
  | `HS` | 50 | 50 |
  | `SLDV` | 60 | 60 |
  | `BS` | 30 | 30 |
  | `BS` | **70** | **30** |
  → In `SHC`, `HS`, `SLDV` Artikel normal über `MANR + ARNR` joinen.
  → In **`BS`** hat Betrieb 70 keinen eigenen Artikelstamm: für Belege mit `MANR = 70`
    Artikel über `T051ART.MANR = 30` lesen. Allgemein gültige Form:
    ```sql
    JOIN bs.t070betr b  ON b.manr = p.manr
    JOIN bs.t051art  a  ON a.manr = b.betart AND a.arnr = p.arnr
    ```
    Gilt vermutlich auch für andere artikelbezogene Stammdaten (Warengruppen, Preise) – je Tabelle prüfen.
- **Geschäftsjahr (Wirtschaftsjahr) `T070BETR.ABWIJ`** – laut SHCWare-Doku (SHC070):
  `0` = Kalenderjahr; `1..12` = Startmonat, GJ heißt wie das Kalenderjahr des Starts;
  `13..24` = Startmonat `ABWIJ - 12`, GJ heißt wie das **folgende** Kalenderjahr.
  Achtung: Spaltenkommentar nennt nur 0–12 und ist damit unvollständig.
  → **Geprüft 2026-11-22:** `SHC` (`MANR = 46`): `ABWIJ = 22` → GJ beginnt am **01.10.**,
  GJ 24/25 (= GJ 2025) = 01.10.2024–30.09.2025. Andere Mandanten noch nicht geprüft.
  FiBu-Perioden je Wirtschaftsjahr stehen zusätzlich in `T729BPER` (`BETRIEB, JAHR, PERIODE,
  DATUM_VON, DATUM_BIS`) – laut Statistik leer, nicht geprüft.
- **Kundenstamm / Umsatz (aus Spaltenkommentaren, 2026-11-22, noch nicht mit Daten geprüft):**
  - `T056AD.FR3` = Kennzeichen inaktiv: `1` = inaktiv, sonst aktiv → aktive Kunden: `NVL(FR3,0) <> 1`.
  - `T056AD.KDSTAT` = Kundenbranche, Klartext in `T065SCH` mit `SART = 'BRANCHE'`, `SCHL = KDSTAT`.
  - Kundenumsatz je Zeitraum: `T096STAT` mit `SART = 'V'`, Datum `REDA` (Rechnungsdatum),
    Wert `VKWERT`, Kunde `KDNR` (= `T056AD.ADRN`). **Erst pro Kunde verdichten, dann joinen.**
  - Mögliche Duplikate pro Kunde (PK enthält mehr als `MANR, SART, ADRN`):
    `T042WKOM` (PK + `PERSNR, KENN, FOLGE, ART`; Firmen-Mail: `ART = 'email1'`, `PERSNR = 0`),
    `T679ERK` (E-Rechnung, PK `MANR, KDNR, ART` – mehrere Versandarten je Kunde möglich),
    `T337INFP` (Zusatzinfos, PK `SART, INFOKZ, MANR, SART56, ADRN`).
- **Blank statt NULL:** Kennzeichen-/Freifelder enthalten oft `' '` (ein Leerzeichen) statt NULL
  (z.B. `T155PRGR.FREI = ' '`, `T064WGTX.UWGR = ' '`). Robust filtern mit `TRIM(spalte) IS NULL`.
- **Preiseinheit:** Werte = Menge × Preis / `T051ART.PREIVK` (Preisfaktor 1/10/12/100/1000), z.B.
  Lagerwert `SUM(NVL(T075LAG.EFFB,0) * NVL(T075LAG.DUPR,0) / NVL(T051ART.PREIVK,1))`
  (`EFFB` = effektiver Bestand, `DUPR` = Durchschnittspreis). Analog Inventur `T688BEW.IST * PREISINV`.
- **Warengruppentexte `T064WGTX`** (PK `MANR, WABE, HWGR, UWGR`): Text der Hauptwarengruppe =
  Satz mit `UWGR = ' '`.
- **Adressen `T056AD`:** `SART = 'K'` Kunden (am häufigsten), `'L'` Lieferanten, `'AN'`, `'AD'` selten.
  Nebentabellen mit `MANR, SART, ADRN`: `T042WKOM` (Kommunikation, `ART` z.B. TEL1/FAX/MHS/WWW),
  `T058ASP` (Ansprechpartner), `T355VERT` (Vertreter je Kunde, `SART='K'`, `LFDNR=1` = Hauptvertreter).
- **Kommunikation `T042WKOM`** (geprüft 2026-12-02, SHC/MANR 46):
  - PK `MANR, SART, ADRN, PERSNR, KENN, ART, FOLGE`; `PERSNR = 0` = Adresse selbst, `> 0` =
    Ansprechpartner (Join `T058ASP` über `MANR, SART, ADRN, PERSNR`). `KENN` praktisch immer `'K'`.
    `FOLGE` = Anzeigereihenfolge (nur die ersten 4 sichtbar), Lücken unkritisch.
  - `ART` max. 6 Zeichen, **Groß-/Kleinschreibung uneinheitlich** → exakt vergleichen bzw. `upper()`:
    Mail `email`, `email1`, `email2`, `E-MAIL`, `M-MAIL` (alle per `upper(art) like '%MAIL%'`);
    Rechnungsmail **`Invoic`** (genau so geschrieben, Teil des PK); Web `WWW` (24 × klein `www`); Telefon `TEL1`, `TEL2`, `FAX`, `Mobil`
    (selten `MOBIL`), daneben `DIRW`, `PRIVAT`, `CSERV`, `FAX-DW`, `TEL-DW`, `AVISE`, `MHS`.
  - `TELKZ` = Typ-Kennzeichen: `E` E-Mail, `T` Telefon, `F` Fax, `I` Internet (`X`, `K`, `W`
    vereinzelt, unbekannt). Bei NULL ermittelt `SHC_TelNr_bearbeiten.get_schalt1065(kenn, persnr,
    art)` den Typ (vermutlich `T065SCH.SCHALT1`). Seit 2026-12-02: alle Mail-Arten `E`, `WWW` `I`.
  - `BEMERK = 'T056AD.FAX'` o.ä. = Herkunftsvermerk der Datenübernahme.
  - Mail-Prüfmuster: `regexp_like(nr, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')`
    (streng: Umlaut-Domains/Sonderzeichen gelten als ungültig). `trim()` entfernt nur Leerzeichen,
    nicht CR/LF/Tab → Randzeichen mit `regexp_replace(nr, '^[[:space:]]+|[[:space:]]+$', '')`.
  - **Trigger** (alle FOR EACH ROW):
    `T042WKOM_TELNR` (BEFORE INSERT/UPDATE **OF NR**: `TELNR` = Nummer ohne Sonderzeichen, nur
    bei `TELKZ` in `T`/`F` → bei Telefon `NR = trim(NR)` mitsetzen; bei Mail `TELKZ = 'E'` setzen,
    sonst Risiko leeres Pflichtfeld `TELNR`), `T042WKOM_NULLTRIG` (NULL → `' '`/0 in
    Schlüsselfeldern und `TELNR`), `T042WKOM_ORAFLEX` (`RECNUM` beim Insert),
    `T042WKOM_DATEV` (`shc_Datev.Merke_Adressnummer`, nur `SART` K/L: setzt in `T469DATEV2`
    (PK `MANR56, SART, ADRN`) `MELDEKZ = '0'` (0 neu/1 in Arbeit/2 beendet), `DATUM`, `SAC` bzw.
    legt die Zeile an → Adresse geht beim nächsten DATEV-Personenexport erneut raus; bei SHC
    2026-12-02 waren ohnehin alle ~9.400 Kunden mit `MELDEKZ = '0'` vorgemerkt, kein `1`/`2`),
    `T042WKOM_LVS` (AFTER inkl. DELETE, UserHook `uh_T042WKOM_lvs_001` – bei SHC leer → ohne Wirkung).
  - **Bereinigung 2026-12-02** (Skripte unter `queries/`, Reihenfolge siehe `queries/README.md`):
    105 × `/` statt `@`, 6 Webadressen und 3 Telefonnummern unter Mail-Arten umgeschlüsselt,
    55 leere Mail-Einträge gelöscht, 9 × Hochkomma entfernt, Rand-Leer-/Steuerzeichen getrimmt,
    übrige ungültige Mail-Einträge gelöscht (Liste: `SHC.TMP_WKOM_UNGUELTIG_20261202`),
    `TELKZ` für 11.484 Zeilen gesetzt, 21 Ausreißer unter `WWW` bereinigt.
    Sicherungen: `SHC.T042WKOM_BAK_20261202` (alle Mail-Zeilen vorher), `SHC.T042WKOM_BAK_WWW_20261202`,
    Hilfstabellen `SHC.TMP_WKOM_*_20261202` (alt/neu je Schritt).
  - **Dieselbe `ART` mehrfach je Adresse** (geprüft 2026-12-08, MANR 46): nur `FOLGE` verschieden
    (3 Kunden 2 × `WWW`, 1 Kunde 2 × `Mobil`) → in skalaren Unterabfragen
    `min(nr) keep (dense_rank first order by folge)` verwenden (sonst ORA-01427), `upper(art)`
    vergleichen. Beispiel: `queries/kbs_kundenliste_kontaktdaten.sql`.
  - **Rechnungsmail `Invoic` / Art `Lager`** (geprüft 2026-12-11, MANR 46): `FOLGE` ist je Art fest
    (`Invoic` immer 13, `Lager` immer 8) → neue Einträge mit dieser `FOLGE` anlegen. Das Feld
    **„KommKz.“** der SHCWare-Maske ist `TELKZ` („e-mail“ = `E`). Neu anlegen per SQL funktioniert mit
    `MANR, SART, ADRN, PERSNR = 0, KENN = 'K', ART, NR, FOLGE, TELKZ = 'E', TELNR = ' '`
    (`RECNUM` setzt der Trigger). Stand nach dem Lauf 2026-12-11: 1.871 × `Invoic`, 243 × `Lager`
    (241 Kunden, 2 Lieferanten), alle `TELKZ = 'E'`. Kunde 33000 „Krancher“ = Marios eigene
    Adresse (Test), auch 15952/33982 hatten seine Mail als Platzhalter unter `Invoic`.
  - Offen: 24 × `www` klein → `WWW`; Webadressen unter `TEL2`/`AVISE`/`DIRW` (je 2); Kunde 30705
    leerer `Mobil`-Eintrag; Kunde 15348 vermutlich Tippfehler `dagmarm.ueller@t-online.de`.
    Andere Mandanten (HS, SLDV, BS) noch nicht geprüft.
- **Inaktiv-Kennzeichen:** `T056AD.FR3 = '1'` = Kunde/Lieferant inaktiv; `T058ASP.AUTOTEL = '1'` =
  Ansprechpartner inaktiv (Feldname historisch, laut Kommentar).
- **ZUGFeRD:** `T337INFP` mit `SART = 'KND'`, `SART56 = 'K'`, `INFOKZ = 'S13'`, `INHALT1` = `'0'`/`'1'`
  (geprüft 2026-12-11; bei den 1.802 Kunden der Liste gesetzt). ZUGFeRD ohne Rechnungsmail ist laut KBS in Ordnung.
  2026-12-16: für alle 104 Kunden der Branche 43 auf `'1'` gesetzt (vorher 99 × `'0'`, 3 × `'1'`, 2 ohne Zeile);
  Ablauf `queries/t337infp_zugferd_je_branche.sql`, Sicherung `SHC.T337INFP_BAK_20261216`. Der Wert `'0'` kommt
  also als echte Zeile vor – „kein ZUGFeRD“ heißt `'0'` **oder** keine Zeile.
- **`T056AD.NAME4`** ist Pflichtfeld (leer = `' '`) und dient bei KBS als Gruppen-/Verbandskürzel
  (z.B. `REWE`, `EDE`, `CIT` = Chefs Culinar, `ZEN` = Gilde-Zentrale, `BAN` = BÄKO, `Media`, `HAS`).
- **Transgourmet-Lieferantennummer** (`KULI`/`LNR`) ist `1014658`; bis 2026-12-11 stand bei 47 Kunden
  der Zahlendreher `1014568`.
- **E-Rechnung (ungeprüft, aus Kundenabfrage 2026-12-02):** `T679ERK` (PK `MANR, KDNR, ART`;
  `ART` M = eMail, XR …; mehrere Arten je Kunde möglich → Duplikate beim Join), Zusatzinfos
  `T337INFP` `INFOKZ` `S10` = Rechnungskennzeichen, `S13` = ZUGFeRD, `LNR`, `REUST`;
  Branche = `T065SCH` `SART = 'BRANCHE'`, `SCHL = T056AD.KDSTAT`, Text in `TEXT4`.
  Geprüft 2026-12-28 (KBS, MANR 46): 2.058 Sätze in `T679ERK`, **kein Kunde mit mehreren Arten**: 262 × `M`, 1.796 × `XR`.
  `XML_VERSION` ist bei allen `XR` gefüllt (bei `M` leer), `DRUCK` immer; `AUSGABEDATEIEN` bei `XR` fast immer leer (= alles).
  Seit dem Import am 2026-12-31 (KBS): nur noch `XR`, 1.755 Sätze, Versand an die eigene Adresse der KBS (Ausnahmen siehe Abfragedatei).
  Trigger `T679ERK_PROT_TRIGGER` (Code gelesen, `SHC`): schreibt nur das Änderungsprotokoll `T310CP1`/`T310CP3`, ohne
  `AUSGABEDATEIEN`, `XML_VERSION`, `SAMMELMAIL`, `MVERSAND`; Fehler werden abgefangen. Bei `BS` gibt es keinen Trigger.
- **Statistik-Tabellen** (fertig verdichtet, für Umsatzauswertungen bevorzugt genutzt):
  | Tabelle | Inhalt | typische Kennzahlen / Filter |
  |---|---|---|
  | `T096STAT` | Statistik-Einzelsätze je Belegposition | `SART='V'` Verkauf / `'E'` Einkauf; `VKWERT`, `EKWERT`, `MENGE`, `KG`; Rohertrag = `VKWERT-EKWERT`; `GSART` L/S/B = Lager/Strecke/Besorgung; oft `WABE <> '99'` |
  | `T155PRGR` | Kunde × Produktgruppe × Jahr | `VKGES`, `EKGES`, `MGGES`, Monatsfelder `MG01..`; Filter `TRIM(FREI) IS NULL` |
  | `T156KUST` | Kunden-Statistik je Jahr | `VKGES`; Filter `TRIM(FREI) IS NULL` |
  | `T153VEST` | Vertreter × Produktgruppe | Monatsumsätze `VK01..VK12`, `VTRN` |
  | `T075STAT` | Bestands-Statistik je Stichtag | `EFFB`, `VKMENGE`, `WERT_DUPR` |
  | `T688ZL` / `T688BEW` | Inventur Zählliste / Bewertung | `SOLL`, `IST`, `PREISDUPR`, `PREISINV`, `DATUM` |
- **Lieferscheine `T082AULI`:** Join zu Positionen `T087POLI` über `MANR, AINR, LAUF`;
  `T087POLI.AUFPOS` = Auftragsposition (`T086AUP.PONR`). Häufige Filter `STAT = 3` bzw. `8`
  (Bedeutung laut Kommentar: 3 = Entnahmeschein gedruckt …). Rechnung: `T084RESU` über `MANR, KDNR, RENR`.
- **Bestellungen:** `T141BEK` Kopf → `T146BEP` Positionen über `MANR, BENR`; Lieferant = `T056AD` mit `SART='L'`, `ADRN = KRNR`.
- **Lagerbewegungen `T092EP.VORG`:** E Eingang, A Abgang, ID Inventurdifferenz, B Berichtigung, V Vortrag.
- **Schlüsseldatei `T065SCH`:** generische Nachschlagetabelle (`SART` = Schlüsselart, `SCHL` = Schlüssel,
  `BETR` = Betrieb, 0 = alle). Für Klartexte zu Codes (Versandarten, Gutschriftgründe, Touren …).
- **Installationsabhängig – nie blind übernehmen:** Auftragsarten (`AART`), Lager-, Vertreter-,
  Warenbereichsnummern, Freifelder (`FRA*`, `FRN*`, `FREI`, `IND*`) und deren Bedeutung.
- `T052PR` (alte Preisdatei, 123 Verwendungen): steht nicht in `tables.csv`, aber in `columns.csv` →
  bei uns vermutlich ein **View** (auf `T052PRDAT`). `shc.t052pr` ist abfragbar (2026-11-19);
  mit `KZPR = ' ' AND WAEC = ' '` eine Zeile je Artikel (`SHC`, `MANR = 46`). Tabelle: `T052PRDAT`.
- **Oracle: Leerstring = NULL.** `x = ''` und `NVL(x, '') = ''` sind nie wahr →
  `TRIM(x) IS NULL` verwenden (Fehler steckte in alten LogiCAL-Skripten).
- **ORA-01799:** keine Unterabfrage im `ON` eines Outer Joins (z.B. `T051ART.MANR = (SELECT BETART …)`)
  → Wert vorher in eine CTE holen und `CROSS JOIN`en.

## LogiCAL (Blechverwaltung) ↔ SHCWare – HS (`MANR = 50`), geprüft 2026-11-22

### Tabellen und Joins
- LogiCAL-Tabellen `DIP_BLECHE`, `DIP_MATERIAL`, `DIP_LAGER` (DevExpress XPO: Schlüssel `OID`,
  `GCRECORD IS NOT NULL` = gelöscht) sind aus der HS-Sitzung **unqualifiziert** erreichbar
  (Besitzer-Schema / Synonym noch nicht geklärt: `all_tables`/`all_synonyms` prüfen).
- SHCWare-Charge = `T036MENG` mit `LTYP = 'T'` (PK `MANR, LANR, LTYP, LAGO`; `LAGO` = Zugangsnummer).
- Join Charge ↔ Blech: `DIP_BLECHE.EXREF1 = T036MENG.LAGO`
  und `DIP_MATERIAL.OID = DIP_BLECHE.MATERIAL AND DIP_MATERIAL.ARTIKELNR = T036MENG.ARNR`.
- Aktives Blech: `GCRECORD IS NULL AND VERBRAUCHT = 0 AND AUSGEBUCHT = 0`.
  Eine Charge hat oft **mehrere** aktive Bleche (528 von 1.179) → vor Mengen-Joins aggregieren.
- Lagerplatz: `DIP_BLECHE.LAGER` → `DIP_LAGER.OID`; `DIP_LAGER.VALUE` = `T036MENG.LGORT`
  (`VALUE` nicht eindeutig → altes Skript nimmt `MIN(OID)` je `VALUE`).
- View **`V036CH`** = Chargenübersicht mit WE-Daten: `CHARGE` (Lieferanten-Charge), `LSDA`
  (Eingang), `KRNR`, `LIEFNAME`, `WE_NUMMER`, Schmelz-/Zeugnis-Nr., `DICKE`, `BREITE`, `KG`.
  Eindeutig je `MANR, LANR, LTYP, LAGO`.

### Kennzeichen
- `T036MENG.IDENT` (LTYP 'T'): Chargen aus der LogiCAL-Schnittstelle haben eine Zahl mit
  Sternchen-Auffüllung (z.B. `**1378.00`) – alle 1.179 aktiven Chargen haben dieses Format.
- `IDENT = 'MAN'` = **von Hand eingebuchte Charge** → existiert nie in LogiCAL, wird darum nie
  über LogiCAL verbraucht. Es entstehen laufend neue (letzte 19.11.2026). `LSDA` hat dann eine Uhrzeit.
- `V036CH.CHARGE = '00000'` ist **kein** sicheres Leichen-Kennzeichen (96 davon sind in LogiCAL aktiv).
  Altes Skript `… charge = '00000' and lsda < '01.01.2025'` daher nicht verwenden.
- `T036MENG.DLAB` wird seit 11/2020 nicht mehr gepflegt; verbrauchte Chargen stehen auf `VERF = 0`
  (9.321 Stück, `FR3` bleibt leer; nur 9 Chargen mit `FR3 = 'I'`).

### Befund (Stand 2026-11-22)
| | Chargen mit Bestand |
|---|---|
| aktiv in LogiCAL | 1.179 |
| nicht aktiv in LogiCAL (= Leichen) | **215** |
| davon `MAN` (von Hand) | 179 |
| davon Sternchen, in LogiCAL fehlt/verbraucht/ausgebucht/gelöscht | 22 |
| davon `IDENT` leer (LAGO 4-stellig 8989/8990/98xx, 2023–2024) | 12 |
| davon sonstige (`4711`, `003153`, 2017) | 2 |
| davon in LogiCAL unter **anderem Artikel** (Teilmenge der obigen) | 7 |
Alle Artikel der 215 existieren in `DIP_MATERIAL`.
- **Artikelbestand ≠ Chargenbestand ist bei HS der Normalfall:** `T075LAG.EFFB` = Summe
  `T036MENG.VERF` nur bei 81 von 217 Artikel/Lager ohne Leichen. Einheit beidseitig kg, kein fester
  Faktor. Teils negativer Artikelbestand (Lager 66), teils Artikel 0 bei Chargen mit Bestand
  (Lager 69, Lochbleche – laut LogiCAL aktiv!). Abgang wird am Artikel gebucht, Chargen nicht
  (vollständig) abgebaut → Chargen sind kein verlässlicher Spiegel des Artikelbestands.

### Alte Skripte (vom Benutzer gefunden)
- `MERGE INTO dip_bleche … SET lager = …`: überträgt `T036MENG.LGORT` → `DIP_BLECHE.LAGER`
  (Richtung SHCWare → LogiCAL), dazu ein Vorschau-SELECT. Schwächen: `NVL(TRIM(lgort),'') = ''`
  nie wahr; Vorschau joint `dip_lager` inner → Bleche ohne Lager fehlen in der Vorschau.

### Trigger auf `HS.T036MENG` (Code geprüft 2026-11-25)
- `T036MENG_ORAFLEX` (BEFORE ROW, I/U): setzt nur bei INSERT `RECNUM` aus `T036MENG_DFSEQ`.
- `T036MENG_NULLTRIG` (BEFORE ROW, I/U/D): ersetzt NULL in `LAGO/IDENT` (→ `' '`),
  `KAPAZ/VERF/ANZAHL` (→ 0), `DLZU` (→ 01.01.0001); entfernt `FR3 = 'I'`, wenn `VERF` auf > 0
  geändert wird; schreibt **jede** Änderung als Historie über `SHC_BESTAND.PROTOKOLL36(Hist)`
  (→ `T036HIST`, Aktion I/U/D, `VERF_OLD/NEW` …). Ein SQL-`UPDATE` wird also protokolliert.
- `T036MENG_HOCHREGALLAGER` (AFTER ROW, I/U/D): bei `LTYP = 'T'` und `LGORT` ≠ `' '` →
  `SHC_KABELANLAGE.INSERT_T036LGORT(manr, lanr, arnr, lgort)` (Lagerort zum Artikel anlegen);
  bei `LTYP = 'R'` zusätzlich `T069LGORT`. Fehler werden nur über `SHC_PROTOKOLL('FM', …)`
  protokolliert, die Exception wird geschluckt (kein Abbruch).
- Keiner der Trigger ändert direkt `T075LAG`.
- `SHC_BESTAND.PROTOKOLL36` schreibt nur `T036HIST` (bei Änderung von VERF/ANZAHL/SOLL/IST/FR3/4/5
  oder INSERT); `PROG`, `VART`, `VORGANG` … kommen aus Package-Globals (`pProg` …), sonst leer.
  Fehler beim Insert → `RAISE` (DML bricht ab). Keine weiteren Seiteneffekte.
  Setzen: `SHC_BESTAND.SET_INFOS(prog, vart, manr, vorgang, lauf, ponr)` (2 Overloads, Spec Z. 8/17),
  z.B. `SHC_Bestand.Set_Infos('UEB_ALTCHG_AUSBUCH','DP',50,null,null,null)` in Prozedur
  `HS.UEBERNAHME_ALT_AUSBUCHEN` (Altchargen-Bereinigung 17.01.2026). **Achtung:** `PROTOKOLL36`
  ruft nach jedem Satz `Init_Globals` → Globals gelten nur für **eine** Zeile → `SET_INFOS` vor
  jedem Einzel-UPDATE aufrufen (Schleife), sonst bleibt `PROG` ab der 2. Zeile leer.

### Wie SHCWare Chargen ausbucht (`T036HIST`, HS, LTYP 'T', 12/2025–11/2026)
| PROG | VART | Anzahl | Muster |
|---|---|---|---|
| `UEB_DIP_CHARGENBEST` | DP | 2.963 | LogiCAL-Schnittstelle (laufend) |
| `UEB_ALTCHG_AUSBUCH` | DP | 262 | einmalige Altchargen-Bereinigung am 17.01.2026 (16:53–17:14) |
| (leer) | | 24 + 8 | SQL von Hand (8× zusätzlich `ANZAHL 1 → 0`) |
| `SHC036LCV` | K | 5 | Programm SHC036 |
In allen Fällen: `VERF → 0`, **`FR3` unverändert**, `ANZAHL` unverändert (meist 1).

### Prozedur `HS.UEBERNAHME_ALT_AUSBUCHEN` (Altchargen-Bereinigung 17.01.2026)
- Auswahl: `V036CH` mit `CHARGE = '00000' AND LSDA < c_cutoff_date` (ohne LogiCAL-Prüfung! –
  `00000` ist kein sicheres Kriterium, siehe oben).
- Je Charge: `UPDATE t036meng SET verf = 0, anzahl = 1, frn2 = -3` (über `RECNUM`);
  `FRN2 = -3` = Markierung dieser Bereinigung (wird zu Beginn auf 0 zurückgesetzt).
- `SET_INFOS('UEB_ALTCHG_AUSBUCH','DP',50,…)` wird **nach** dem UPDATE aufgerufen → wirkt erst auf
  die nächste Zeile (Fehler; richtig: vorher aufrufen).
- Stichtag `c_cutoff_date = DATE '2022-01-01'` (nur `00000`-Chargen mit Eingang vor 2022).
- Danach je Artikel/Lager mit `FRN2 = -3`: lokale Funktion `Abgleich(50, lanr, arnr, 'DIP', 'DIP')`:
  - `Summe_t036`: Summe der Chargen (`LTYP IN ('T','K')`, `VERF > 0`, `FR3 <> 'I'`), umgerechnet
    nach `T051ART.BERKZ` (bei `FORMATV = 'J'` wie `'4'`): `'3'/'4'` → `VERF`; `'1'` → × `THHGW`;
    `'2'` → `VERF` bzw. `ANZAHL × KAPAZ`; `'5'` → über `T636MENG` (`DICKE`, `BREITE`; Join
    `T636MENG.ZUNR = T036MENG.LAGO`); gerundet mit `SHC_STAHL.STAHL_RUNDEN`.
  - `T075LAG.VERF := Summe Chargen`, `EFFB := Summe + (EFFB_alt − VERF_alt)`, `EPZAE := max EPNR + 1`.
  - Bewegung in `T092EP`: `VORG = 'B'` (Berichtigung), `MENGE` = neu − alt, `EIPR = 0`,
    `TEXT = 'DIP'`; vorher `SET_INFOS(prog, 'K', manr, 0, 0, 0)`.
  - **D.h. der Artikelbestand wird komplett auf die Chargensumme gesetzt** (nimmt auch alle
    anderen Differenzen mit), nicht nur um die ausgebuchte Menge reduziert.

### Warum der Kunde vor der Rechnung nachbuchen muss (Analyse 2026-11-26)
**Ergebnis in Kürze:** Blech wird doppelt abgebucht – (1) der DIP-Lauf (`UEB_DIP_CHARGENBEST`) bucht die in LogiCAL
verbrauchte Tafel an der Charge aus und setzt den Artikel auf die Chargensumme, (2) die Rechnung des LogiCAL-Auftrags
(Auftragsart `LM`) bucht die Blechkomponente (`T086AUP.NEGA` leer = mit Lagerführung) noch einmal ab. HS lässt keine
negativen Bestände zu (`T070BETR.LAGF = 1`) → Rechnung gesperrt → Kunde legt MAN-Charge an (`SHC036LCV`) → der nächste
DIP-Lauf nimmt den Artikelzugang zurück, die MAN-Charge bleibt als Leiche. 85 MAN-Chargen (~20 t) 07/2025–26.11.2026.
Lösung (entschieden 2026-12-22): `SHC043` legt die Blechkomponente ohne Lagerführung an (`NEGA = 2`), Details unten.
Abfragen: `queries/hs_rechnungssperre_blech_analyse.sql`. Kundenunterlage (Claude Docs, 2026-11-26):
https://claude.ai/artifact/XGGS3mMvb6ZmLWTX1x9W45

Zeitstrahl `T092EP` + `T036HIST` für 103802 (1.4539) Lager 66 seit Reorganisation 08.07.2025:
- **`IDENT` der LogiCAL-Charge = Tafelgewicht aus LogiCAL** (`**3416.00`, `**2342.40`). Die
  Schnittstelle setzt die Charge auf dieses Gewicht: WE 3.562 (29.10.2026) → DIP −146 → 3.416.
- **Der DIP-Abgleich setzt den Artikel bei jedem Lauf, in dem sich eine Charge des Artikels ändert,
  auf die Chargensumme** (`T092EP VORG 'B' TEXT 'DIP'`). Abgänge aus Rechnungen (`VORG 'A'`) seit dem
  letzten Lauf werden dabei **zurückgegeben**: 30.10.2026 −138,32 = Charge −146 + Abgang 7,68;
  12.12.2025 +3.904 = Abgänge 390,4 + 3.562,4 − Charge 48,8; 25.11.2026 +4.151,2 = Abgang 4.831,2 − MAN 680.
  → Der Artikelbestand folgt LogiCAL (Tafelverbrauch); Rechnungsabgänge wirken nur bis zum nächsten Lauf.
- **Ablauf, der zur Sperre führt:** Tafel in LogiCAL verbraucht (09.11.2026: Charge 011381 −3.416,
  Artikel −3.416) → danach Lieferung/Rechnung desselben Materials (LS 430392, 4.831,2 kg) zieht den
  Artikel ein zweites Mal ab → verfügbarer Bestand −2.687,2 → Rechnung gesperrt (`T070BETR.LAGF = 1`,
  keine negativen Bestände, bestätigt) → Nachbuchung von Hand.
- **Die Nachbuchung erzeugt die Leichen:** 23.11.2026 `SHC036LCV` (forconi) legt MAN-Charge 011438
  (2.700) an **und** bucht den Artikel +2.700 (EP 27, ohne Text); erst danach die Rechnung (EP 28,
  `DATWZ` = Lieferscheindatum 12.11.). Der nächste Abgleich nimmt den Artikelzugang wieder zurück,
  die MAN-Charge bleibt dauerhaft → Chargensumme und Artikel zu hoch. Gleiches Muster am 30.07.2025
  (Artikel +8.927,2, MAN 010289 680). Erklärt die laufend neuen MAN-Chargen.
- `T092EP.EPNR` ist die Buchungsreihenfolge; `DATWZ` kann davor liegen (Lieferscheindatum).
  `T092EP.MENGE` ist bei `A` positiv gespeichert (EK192 zeigt negativ).
- LogiCAL übergibt mit dem Auftrag (`T620LP`, `KALK2`) Materialartikel und Gewicht der Position
  und je verwendeter Tafel einen Satz 4 (Chargenteil, `feld3` = Charge, `feld8` = Gewicht).

- **Bestätigt über alle MAN-Chargen (Abfrage 2026-11-26, `T036HIST` I/MAN seit 07/2025):** 85 MAN-Chargen
  (rund 20 t) in 16 Monaten, fast alle `SHC036LCV` (v.a. forconi, ebleuel, henkel). Bei praktisch allen folgt
  direkt danach (`EPNR` +1 bis +2) der Rechnungsabgang `VORG 'A'` desselben Artikels/Lagers, mit
  Lieferscheindatum vor der Nachbuchung → MAN-Charge = Behelf, um die Rechnung freizubekommen.
  Ausnahmen: Umbuchung 69 → 66 (101001, ±4), eine Gutschrift (`GL-`, Menge negativ), zwei MAN-Chargen
  vom 26.11.2026 ohne Rechnung (noch offen).
- Die Artikelbuchung beim Anlegen einer MAN-Charge (`VORG 'B'`, ohne Text) ist meist **größer als die
  Charge** (z.B. MAN 26 → Artikel +2.756): `SHC036LCV` setzt den Artikel offenbar ebenfalls auf die
  Chargensumme und gibt dabei die Rechnungsabgänge seit dem letzten DIP-Lauf zurück.
- 8 Fälle mit Rechnungsabgang **0,01 kg**: LogiCAL übergibt bei `OhneMaterialKosten` (Kundenmaterial)
  den Materialartikel mit Gewicht 0,01 (`SHCWareExportHelper`, `feld4 = "0,01"`); auch das sperrt die
  Rechnung, wenn der Artikel ≤ 0 steht.
- Mögliche Stellschrauben (Kommentare, ungeprüft): `T070BETR.LAGF` (1 = keine negativen Bestände,
  ganzer Betrieb), `T069BLAG.RES09` (Lagerführung je Lager), `T051ART.NEGA` / `T086AUP.NEGA`
  (0/1 = mit Lagerführung, 2 = ohne Lagerführung, je Artikel bzw. Auftragsposition).
- **Stand HS (geprüft 2026-11-26):** `T070BETR.LAGF = 1` für MANR 50 → negative Bestände gesperrt (Ursache der
  Rechnungssperre bestätigt). `T069BLAG.RES09` für Lager 66/69 leer. `T051ART.NEGA` der Artikel mit Lager 66/69:
  meist leer (15.804), `0` 846, `1` 16, `2` 74. `T086AUP.NEGA` Lager 66: `2` 1,41 Mio., leer 0,90 Mio., `0` 0,32 Mio.
  (Lager 69 ähnlich) → Positionen ohne Lagerführung sind gängig.
- Lieferschein → Auftrag: `T082AULI` (PK `MANR, AINR, LAUF`, `BLNR` = Lieferscheinnr. = `T092EP.BLNR`).
- **Aufbau eines LogiCAL-Auftrags in `T086AUP`** (5 Lieferscheine geprüft 2026-11-26, HS): je Teil ein
  Paket-Hauptartikel `800…` (`KZSL = 1`, `NEGA` meist `0`), darunter Komponenten (`KZSL = 2`): der
  **Blechartikel mit `NEGA` NULL** (= mit Lagerführung, bucht Abgang und prüft Bestand), Verschnitt/Schrott
  `80019000` mit negativer Menge und Anarbeitung `444`, `105`, `333` (`KZMA = 1`) jeweils mit `NEGA = 2`.
  `T086AUP.NEGA` entspricht in allen Fällen `T051ART.NEGA` → wird offenbar beim Anlegen aus dem Artikel übernommen.
  Kundenmaterial: Blechkomponente mit Menge 0,01.
- **Code mit `T620LP` (Owner HS, `all_source`, 2026-11-26):** Import der LogiCAL-Aufträge = Package
  **`SHC043`**, Funktion `kalk2_verarbeite_auftrag` (Z. ~6423–9148) mit `kalk2_pruef_auftrag` (Auftragsart aus
  Konstante `DIAS/KALK2_AART`, Lager aus `feld19`/`feld12`), `kalk2_aufbau_83` (Längen `T083LAE`),
  `kalk2_aufbau_charge` (Satz 4 Chargenteil, Verweis Satz 2 `feld17` → Satz 4 `feld6`, WE-Nr. `feld10` = `T036MENG.LAGO`),
  `kalk2_charge_verbraucht` (`feld3 = 'V'`, `T034TRZU`). `SHC043` setzt **kein** `NEGA` – die Position übernimmt es in
  `SHC_AB001` aus dem Artikel (`row_t086aup.nega := LTRIM(row_t051art.nega)`, Z. 6239/35704; Z. 35708: bei Geschäftsart
  ohne Lagerführung wird `NEGA` auf 2 gesetzt). `SHC_FAKT` Z. ~4437 hat eine Sonderbehandlung für Artikel aus
  `T620LP` mit `satzart = 'KALK2'`; `SHC_AB001A` Z. ~13843 liest Bestands-/Schrottkonto aus `T620LP`.
  Fehlermeldung bei Sperre: `SHC_AB001` Z. 12144 „Negative Bestände nicht erlaubt. Bitte ändern Sie die Liefermenge!“.
  Weitere Konstante: `DIAS/VERFNEGA` (`SHC_EK010_3`).
- **`SHC043.kalk2_aufbau_charge`** (Code gelesen 2026-11-26): je Chargensatz aus LogiCAL sucht der Import die Charge
  direkt über `LAGO` (Parameter WE-Nr., `feld10` – im KALK2-Pfad fest `'0'`, siehe „SHC043 (Package-Export …)“) oder über `T034TRZU.FREI_6 = Charge`
  (erst mit `VERF > 0`, dann ohne) → `T036MENG.IDENT = T034TRZU.TRNR`, `LAGO = ZUNR`. Gefunden: `UPDATE t036meng SET verf =
  verf − Menge` (Anzahl bleibt) und Auftragslängensatz `T037APKL`/`T637APKL` (`LTYP 'T'`, `AIBENR` = Auftrag). Nicht gefunden:
  nur `shc_protokoll('FM','SHC043','Keine Chargenzuordnung möglich! …')`, Import läuft weiter. Kein Zugriff auf `T075LAG`.
  `kalk2_charge_verbraucht` (Satz 5, `feld3 = 'V'`): Charge `VERF = 0, ANZAHL = 0`.
- `SHC_FAKT.pruef_158_sonder` („Sonderfunktion für Fa. Drösser“): TRUE, wenn `T620LP` (`MANR, AINR, PONR`) zur
  Position einen Satz `KALK2` mit `feld3 = ARNR` hat. Aufrufer noch nicht gelesen.
- `SHC_AB001A.storno_umbuchung` liest nur `satzart = 'KALKH'` („nur für Herzau“, 2011) – LogiCAL schreibt heute `KALK2`.
- `SHC_FAKT.pruef_158_sonder` wird nur in der Statistik (`T096STAT`, `arnr_96`/`menge_96`, Pakete `verb_stl = 'H'`) genutzt –
  keine Wirkung auf Bestand oder Bestandsprüfung.
- **`SHC_AB001_L.CheckIsLagerfuehrung`** (gelesen 2026-11-26) – Position **ohne** Lagerführung, wenn (in dieser Reihenfolge):
  0 `T069BLAG.RES09 = 'N'` (Positionslager) · 1 Sammelartikel (`SAMM > 0`) · 2 Auftragsart `T012AART.PA06 < 1` ·
  3 `T081AUK.WERTKZ = 'J'` · 4 Paket-Hauptartikel (`KZSL = '1'`) · 5 `NEGA = '2'` oder `SUBSTR(T086AUP.REST,18,1) = '2'` ·
  6 Geschäftsart `SUBSTR(T086AUP.REST,10,1)` mit `T065SCH SART='GA' ZAHL2 = 1` (setzt `NEGA := '2'`) · 7 Lieferung `STAT = '9'` ·
  8 `T012AART.PA111` 1–7 (innerbetriebliche Verrechnung) · **9 Konstante `DIAS/LAGERFORTSONDER`** (seit 08/2025, MA:443130):
  `shc_get_konstante('DIAS','LAGERFORTSONDER', MANR, AART, '-1')` = Liste von Lagernummern; liegt die Position in einem
  dieser Lager → ohne Lagerführung. Aktive Konstanten: `T323FKON` (`APPTYP, KONSTANTE, MANR, KENNUNG, INHALT`),
  Doku: `T322DKON`.
- **Stand HS (2026-11-26):** `KALK2_AART`, `LAGERFORTSONDER`, `VERFNEGA` sind in `T323FKON` **nicht gesetzt**. Doku
  (`T322DKON`): `KALK2_AART` = Auftragsart für Aufträge aus der KALK2-Schnittstelle (je Betrieb, Kennung = Kunde);
  `LAGERFORTSONDER` Inhalt = Lager ohne Lagerführung (Komma getrennt), Betrieb, **Kennung = Auftragsart**;
  `VERFNEGA` = beim Zubuchen negativen Bestand auf 0 heben (Kennung = Lager, Default N).
  Die 5 geprüften LogiCAL-Aufträge haben `AART = 'LM'`. `T092EP.TEXT` bei Abgängen = `AART-Kundenname` (`LM-…`, `LE-…`, `GL-…`).
  `T012AART` PK `MANR, AART06`, Text `TEXT06`. `T620LP.MANR/AINR/PONR` = angelegter Auftrag (Kennzeichnung nach Import).
- **Auftragsarten HS seit 07/2025 vs. LogiCAL** (`EXISTS T620LP satzart 'KALK2'`, 2026-11-26): `LM` „Lieferschein (ST.3)“
  **nur LogiCAL** (9.380 Aufträge); `AM` „Lieferangebot“ fast nur LogiCAL (Angebote); `LE` gemischt (25 LogiCAL, 1.066 andere,
  davon 256 mit Blechkomponente); `LS`, `AL`, `GL`, `GD`, `BV`, `AB` (fast) nur ohne LogiCAL. In `LM`-Aufträgen 199 Aufträge /
  226 Positionen „Einzelposition mit Lagerführung“ in Lager 66/69 (würden mit `LAGERFORTSONDER` LM/66,69 keinen Bestand mehr
  buchen): 71 Artikel, davon `295151` „Laserdummy“ 141 Positionen mit Menge 0; Rest je 1–9 Positionen Handelsware/Zukauf
  (Hebelschlösser, Schrauben, Gitterroste, Rohre, Flachstahl 3.477 kg, Dübelmörtel, Lohnleistungen wie lackieren/beizen).
  Geprüft: alle außer `100902` (ALMg3) **ohne Chargen und ohne Tafeln in LogiCAL** = echte Handelsware/Zukauf (68 Artikel,
  ~85 Positionen in 16 Monaten). LogiCAL übergibt das Lager nur im Kopf (`T620LP` Kopfsatz `feld19`), nicht je Position.
- **Lösungsvorschläge (Stand 2026-11-26; entschieden 2026-12-22: Weg C):** A) `T323FKON` `DIAS/LAGERFORTSONDER`, MANR 50, Kennung `LM`,
  Inhalt `66,69` → Positionen von LogiCAL-Aufträgen in 66/69 ohne Lagerführung (Nebenwirkung: Handelsware oben bucht keinen
  Abgang mehr); B) Handelsware aus anderem Lager (braucht Lager je Position in LogiCAL/`SHC043`); C) `SHC043` setzt `NEGA = 2`
  nur an Blechkomponenten (`KZSL = 2`) – SHC-Code. Statistik/Rohertrag ohne Lagerführung mit SHC klären.
- `DIP_MATERIAL` enthält **nicht nur Bleche**, sondern auch Handelsware/Zukaufteile, die LogiCAL verkauft → „Artikel in
  `DIP_MATERIAL`“ ist kein Kriterium für Blech. Blech = Artikel mit Chargen `T036MENG LTYP 'T'` / Tafeln in `DIP_BLECHE`.

### Bereinigung – Stand und nächste Schritte
- Entscheidung Benutzer: zuerst nur die 215 Chargen in SHCWare abbauen (LogiCAL führend für
  Chargen); Artikelbestand bleibt, Korrektur später per Inventur.
- 2026-11-22: Kundenliste (215 Zeilen) exportiert → `queries/hs_blechchargen_ausbuchliste_kunde.sql`.
  **Warten auf Freigabe des Kunden** (bes. die 7 Chargen „unter anderem Artikel“).
- 2026-11-25: **Kunde hat entschieden:** alle Chargen mit Grund „Von Hand eingebucht, in LogiCAL
  nicht vorhanden“ (`IDENT = 'MAN'`, kein Blech in LogiCAL) werden ausgebucht. Die übrigen
  (Sternchen, leer, sonstige, anderer Artikel) bleiben vorerst stehen.
  Abgrenzung auf den Stand der Kundenliste: `V036CH.LSDA < DATE '2026-11-23'`.
- Methode bestätigt (T036HIST): `VERF = 0`, `FR3`/`ANZAHL` unverändert.
- Hilfstabelle `HS.TMP_BLECH_MAN_20261125` (179 Chargen, 28.579,86 kg), Vorschau ok (2026-11-25).
- Auswirkung auf Artikelbestand (135 Artikel/Lager, alle `FORMATV = 'J'` → Chargensumme = `VERF`):
  nur 34× gilt Artikel = übrige Chargen + MAN. Variante „Artikel − MAN“ → 64 Artikel negativ
  (−2.821,69 kg). Variante `Abgleich` (Artikel = Chargensumme) → netto −19.316,63 kg, davon
  12 Erhöhungen (+4.663,74 kg; v.a. 103802 1.4539 Lager 66: +4.151,2 kg). 28 Artikel schon ≤ 0.
  → Die MAN-Mengen sind am Artikel oft schon (teilweise) abgebucht.
- **2026-11-25 ausgeführt (Variante B, wie Januar), commit ok:** 179 MAN-Chargen `VERF = 0`
  (`T036HIST.PROG = 'UEB_MANCHG_AUSBUCH'`), 135 Artikel/Lager per Abgleich auf Chargensumme
  (`T092EP` `VORG 'B'`, `TEXT 'MANCHG AUSBUCH'`, −19.316,63 kg). Alle Prüfwerte exakt wie erwartet;
  SHCWare-Kontrolle 100060 ok. Skript: `queries/hs_blechchargen_man_ausbuchen.sql`.
  Sicherungen `HS.T036MENG_BAK_20261125`, `HS.T075LAG_BAK_20261125`.
- Danach: Trigger-Code prüfen → `TMP_`-Hilfstabelle mit freigegebenen Chargen → Vorschau →
  `T036MENG_BAK_YYYYMMDD` → `UPDATE` ohne AutoCommit → Prüfabfrage → `COMMIT`.
- **Projekt abgeschlossen (2026-11-25):** Kunde wollte nur die MAN-Chargen ausbuchen; keine
  weiteren Änderungen. Die folgenden Punkte sind **nicht beauftragt**, nur zur Info:
- Nicht bereinigt: übrige 36 Leichen (22 Sternchen, 12 IDENT leer, 2 sonstige – inkl. 7 „anderer Artikel“).
- ~~Ungeklärt: Warum werden `MAN`-Chargen angelegt?~~ **Geklärt 2026-11-26:** Behelf, um gesperrte Rechnungen von
  LogiCAL-Aufträgen freizubekommen – siehe „Warum der Kunde vor der Rechnung nachbuchen muss“.
- **`SHC043` (Package-Export vom Benutzer, gelesen 2026-11-26, Code nicht im Repo; Zeilen = Package-Datei):**
  - Kundenweiche `gshc043_anw` aus Konstante `DIAS/SHC043_ANW` (je Betrieb); leer → in `kalk2_pruef_auftrag` `'DROESSER'`,
    in `kalkH_pruef_auftrag` `'HERZAU'`. Im KALK2-Pfad gibt es Sonderzweige für `'HERZAU'` (Z. 8027, 8137).
    **HS (geprüft 2026-11-26): `T323FKON` `SHC043_ANW` = `HERZAU`** (MANR und Kennung leer = gilt für das ganze Schema).
  - Unterkomponenten-Schleife in `kalk2_verarbeite_auftrag` Z. ~7986–8353: Cursor `ct620lp_uk` = alle Sätze `feld1 = '3'`
    mit `feld11` = Verknüpfung der Hauptposition (`feld15`) – Blech **und** Anarbeitung. Je UK: `shc_ab001.initposition`
    (Z. 8038/8040) → Setter `SHC_AB001_I.Set_t086aup_beme/vkpr/eipr`, `Set_t087poli_menge` → `SHC_AB001.SavePosition(FALSE)`
    (Z. 8220) → Chargen (`ct620lp_ch`, Satz 4 mit `feld6` = UK-`feld12`) → `kalk2_aufbau_charge(..., inLago => '0')`.
  - **Korrektur:** Im KALK2-Pfad übergibt `SHC043` `inLago` fest `'0'` → Charge wird immer über `T034TRZU.FREI_6` gesucht;
    `feld10` von LogiCAL spielt dort keine Rolle (nur im KALKH-Pfad, Z. ~10469). Menge = `feld8` (+ `feld11`).
  - `eipr` wird nur gesetzt, wenn `feld9 != 0`; LogiCAL schickt `feld9 = "0"` → Einstandspreis kommt aus SHCWare.
  - **Weg C konkret:** in der UK-Schleife zwischen `initposition` und `SavePosition` `NEGA` auf `'2'` setzen
    (`SHC_AB001_I.Set_t086aup_nega`, wie `SHC_AB001A` Z. 8192), z.B. nur bei `gshc043_anw = 'HERZAU'` oder hinter neuer
    Konstante. Alle UKs (auch Anarbeitung, die ohnehin `NEGA = 2` hat) – Handelsware kommt als Satz 2 ohne UK, bleibt mit
    Lagerführung. Wirkt nur für neu eingegliederte Aufträge.
- **Setter (gelesen 2026-11-26):** `SHC_AB001_I.Set_t086aup_nega(inoutValue IN OUT t086aup.nega%TYPE)` prüft
  `SHC_AB001_L.CheckAenderungen(0,'T086AUP','NEGA',…)` (sonst `raise_application_error -20001`); bei Wechsel `0 → 2` und
  `GetStatusPosition() in (0,2)` (laut Kommentar nicht in Erfassung) und `CheckIsLagerfuehrung` →
  `shc_ab001.SaveLagerbestand(manr, lanr, arnr, -meng, -rume, 0, 0, …)` = Bestand der Position zurückbuchen; danach
  `row_t086aup.nega := inoutValue; UpdateStatusPosition`. → Im Import direkt nach `initposition` setzen (Menge/Rückstand 0).
  `Set_t086aup_rest_nega` setzt `REST` Stelle 18. `SavePosition2` setzt `NEGA` aus dem Artikel nur im Sammelartikel-Zweig;
  sonst nur `LoadPositionDefaults` (Z. 6239) und „Kaputt“-Geräte.
- Änderungsvorschlag für SHC (Code, Fragen, Test): `shc-aenderungen/SHC043_HERZAU_UK_ohne_Lagerfuehrung.md`.
- Weiter offen: Was ist Lager 69? Mengenabgleich der aktiven Chargen gegen LogiCAL (Gewicht der Tafeln).

### Anarbeitungen in LogiCAL (`DIP_ANARBEITUNG`) – Zuordnung der Kunden-Auftragsliste (2026-12-21)
- `DIP_ANARBEITUNG.POSITION` → `DIP_POSITION.OID`, `DIP_POSITION.ROOTORDER` → `DIP_AUFTRAG.OID`,
  `DIP_AUFTRAG.AUFTRAGSNR` = `AINR`. Art der Anarbeitung = `ANARBEITUNGSARTIKEL` → `DIP_ANARBEITUNGSARTIKEL.OID`
  (`NAME`); Mengen `ANZAHL`, `ANZAHLFERTIG`.
- Gruppierung in der Excel-Liste des Kunden (`queries/hs_logical_auftragsliste_anarbeitung.sql`), OIDs vom Kunden:
  Schweißen `74` · Programmieren `65` · Kanten `64, 69, 312` ·
  Bohren `70, 71, 62, 82, 85, 105–108, 88, 9, 63, 10, 91–104` und **Reiben `66, 67, 68`** (Kundenwunsch 2026-12-21) ·
  Extern `87, 86, 131, 133, 231, 271, 79, 78` · alle übrigen = „Weitere Anarb“.
- LogiCAL-Werte (`DIP_AUFTRAG`, `DIP_POSITION`, `DIP_ANARBEITUNG`) gelten für den **ganzen Auftrag**; auch `LM`-Aufträge
  können mehrere Lieferscheine haben (`T082AULI.LAUF` 1/2, Prüfung 2026-12-21: 4 von 331 offenen Aufträgen). Join
  `T082AULI` → `DIP_AUFTRAG` darum vorher je `MANR, AINR` verdichten, sonst doppelte Werte.
- HS: 20 Kundennummern gibt es auch als Lieferantennummer (`T056AD` `SART 'K'`/`'L'`), 141 Aufträge haben `T081AUK.TERM`
  im Wochenformat `JJWW` (4-stellig) → `to_date(term,'YYMMDD')` nur bei Länge 6 (Stand 2026-12-21).
- Neue Anarbeitungsartikel in LogiCAL erscheinen sonst nur als „Weitere Anarb“ – dann an allen drei Stellen der
  Abfrage nachpflegen (Spaltenliste, NOT-IN-Liste `wflag`, Liste „Nur Laser Auftrag“).

### Zweite Bereinigung der MAN-Chargen (2026-12-22)
- Kunde wollte vor der Entscheidung zur Ursache erneut aufräumen. 6 neue MAN-Chargen seit 23.11.2026 (3.491,80 kg,
  Lager 66), zu jeder ist die zugehörige Rechnung gebucht. Ausgebucht wie am 25.11. (Artikel = Chargensumme,
  netto −3.321,40 kg); alle Prüfwerte ok, COMMIT durch Benutzer am 2026-12-22.
  Details im Kopf von `queries/hs_blechchargen_man_ausbuchen.sql`.
- Die Ursache besteht weiter → bis `SHC043` angepasst ist, entstehen neue MAN-Chargen.

### Rechnungssperre – Stand (2026-12-22)
- **Entscheidung nach Gespräch mit dem Kunden: Weg C – `SHC043` wird angepasst, Umsetzung ab Januar 2027.**
  Handelsware in `LM`-Aufträgen **muss** weiter abgebucht werden → Weg A (`LAGERFORTSONDER` LM/66,69) ist verworfen,
  Konstante **nicht setzen**.
- Code, Fragen an SHC und Testplan: `shc-aenderungen/SHC043_HERZAU_UK_ohne_Lagerfuehrung.md` (Entwurf, nicht getestet).
- Offen vor dem Einbau: die vier Fragen an SHC im Entwurf (Positionsstatus, Einstandspreis/Rohertrag, Statistik, Release)
  und Abgleich des Entwurfs mit dem dann aktuellen Stand von `SHC043`.
- **Kein Testsystem** (gilt für alle Mandanten auf dem Server) → Einbau selbst und direkt im Echtbetrieb, zuerst eng
  eingegrenzt; SHC wird informiert, sobald die Lösung läuft. Ablauf im Entwurf, Abschnitt „Einbau ohne Testsystem“.
- Wirkt nur für neu übernommene Aufträge; offene `LM`-Aufträge laufen nach altem Muster aus. Danach die bis dahin
  entstandenen MAN-Chargen ein letztes Mal ausbuchen (`queries/hs_blechchargen_man_ausbuchen.sql`).
- Bis dahin: Kunde soll keine MAN-Chargen mehr anlegen.
- Offen, nicht beauftragt: 256 `LE`-Aufträge ohne LogiCAL (seit 07/2025) verkaufen Blech aus 66/69 – Abgang wird vom
  nächsten DIP-Lauf vermutlich zurückgenommen, Charge bleibt → möglicherweise zweite Quelle zu hoher Chargenbestände.
- LogiCAL-Seite (Repo LogiCal, `SHCWareExportHelper`): Kundenmaterial geht mit 0,01 kg raus (`OhneMaterialKosten`);
  `SHC043` sucht die Charge im KALK2-Pfad nur über `T034TRZU.FREI_6` (LAGO fest `'0'`) und findet sie offenbar meist
  nicht (keine `T036HIST`-Einträge aus dem Import bei 103802) – fände er sie, würde zusätzlich zum DIP-Lauf abgebucht.
