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

## Schnittstellen-Bausteine Einkauf/Wareneingang (aus Kommentaren, 2026-12-16 – **auf DB ungeprüft**)
Anlass: Anfrage „Lieferantenbestellungen aus REST-API importieren und Ware zubuchen“, Konzept in
`shc-aenderungen/REST_Bestellimport_Wareneingang_Konzept.md`, Prüfabfragen in `queries/rest_bestellimport_machbarkeit.sql`.
- **Auf DB bestätigt 2026-12-16** (`ALL_OBJECTS`, `owner = user`, **Schema `BS`** – vom Benutzer bestätigt): alle
  `VALID`, Stand fast durchgehend 21.10.2026 (Releasestand), `SHC_UTL_HTTP` Body 05.11.2026.
  Vorhanden: `SHC_UTL_HTTP`; `SHC_EK001` mit `_I` und `_L` (gleicher Aufbau wie `SHC_AB001`/`_I`/`_L`), `SHC_EK001V`;
  `SHC_EK010`, `SHC_EK010_1` … `_10`, `_3Z`, `SHC_EK010R`/`_I`; `SHC_EDIFACT`, `SHC_EDIFACT_XML`; `SHC027`;
  komplette LVS-Schnittstelle (`SHC_LVS`, `_IN`, `_OUT`, `_AUFGABEN`, `_UTIL`, Adapter `_CIM`, `_DIWA`, `_EUP`,
  `_FEHR`, `_GEBHARDT`, `_KARDEX`, `_KASTO`, `_MARC`, `_SUP`). **Nicht** vorhanden: `SHC043` (gibt es nur in `HS`?),
  kein Objekt mit `BEVO` im Namen.
- **Quelltext lesbar** (Zeilen 1–3 aus `ALL_SOURCE`, 2026-12-16, nichts `wrapped`): `SHC_UTL_HTTP`, `SHC_EK001`,
  `SHC_EK001_I`, `SHC_EK001V`, `SHC_EK010`, `SHC_EK010_3`, `SHC_LVS_IN`, `SHC_LVS_AUFGABEN`, `SHC027` (Spec und Body).
  `SHC_EK001` hat öffentliche Rowtype-Variablen (Spec Z. 3), `SHC027` `Row_T623Kopf`, `SHC_EK010` `rowT007Sac`.
  `SHC_UTL_HTTP` definiert die `T401HTTPREC.PROCESS_STATE`-Werte als Konstanten `gcRecState_…` (z.B.
  `ErrorUrlParameter = -2`). `SHC_LVS_IN` = „Eingliederung der Daten, die über die allgemeine LVS-Schnittstelle an
  SHC übergeben werden“, `SHC_LVS_AUFGABEN` = „alle Prozess-Funktionen (= Aufgaben)“ der LVS-Schnittstelle.
- **`SHC_UTL_HTTP` – Spezifikation gelesen (BS, 2026-12-16, 743 Zeilen):**
  - Ausgehend: `fRequest(inUrl, Request, inoutResponse, outResponseInfo, inRequestHeader, …)` → `Boolean`; Überladungen
    für Body als `Blob`/`Clob`/`Varchar2`, Antwort als `Blob`/`Clob`. Header als `key_value_pair_table`, Methode über
    Konstanten `gcRequestMethod_GET/POST/PUT/PATCH/DELETE`, Timeout Standard 60 s, Wallet/Proxy als Parameter,
    Schalter `inSendAsApexRestRequest` (über APEX statt `UTL_HTTP`), `inEnforceShcProxy`, `inLogRequestToT401Httpreq`
    (Standard an). `outResponseInfo` (`grResponseInfo`): `StatusCode`, `ContentType`, `T401httpReq_RequestId`,
    `ExceptionCode/-Message`.
  - **`fRequest_T611Wsdl(inT611WsdlManr, inT611WsdlSart, …)`** – wie `fRequest`, aber URL, Wallet und Proxy kommen aus
    `T611WSDL` (Pflege im Programm SHC611WSDL); `inUrl` übersteuert die Basis-URL.
  - `fRequest_SqlData` – schickt das Ergebnis eines SQL/Cursors als Request; `fPrintResponse…` – Antwort auf
    eingehende Requests.
  - Eingehend: `pRest_ReceiveData(inMainModule, inSubModule, inRequestBody, inContentType [, outHttpStatusCode])`,
    Einstieg ist ein **ORDS-Template**, das `pRest_CreateWebservices` anlegt. `PROCESS_STATE`: −2 Fehler
    URL-Parameter, −1 Fehler, 0 neu, 1 in Arbeit, 2 fertig.
- **LVS-Schnittstelle – Spezifikationen `SHC_LVS_IN` (478 Z.) und `SHC_LVS_AUFGABEN` (1.898 Z.) gelesen (BS, 2026-12-16):**
  - Prinzip: Ein Adapter (`SHC_LVS_<System>`, „Parser“) füllt eine `T620LVS_KOPF`-Zeile und ein Array von
    `T620LVS_POSITION`-Zeilen und ruft eine Funktion aus `SHC_LVS_AUFGABEN` (legt die **Aufgabe** an, Rückgabe
    StatusOK/StatusFehler, `outAufgabennummer`). Die Aufgabe verarbeitet `SHC_LVS_IN.<Aufgabe>(inAufgabe)` – per Job
    oder sofort (`inSofortModus`). Fehler: nur Logging (`T305LOG…`), Status in `T620LVS_KOPF.STATUS` (0 offen,
    1 ok, 9 Fehler). LVS-Typ/-Nummer und Standard-Sachbearbeiter in `T620LVS_PARAMETER`.
  - **Bestellung anlegen:** `SHC_LVS_AUFGABEN.fAnlageBestellungSHC` → `SHC_LVS_IN.pAnlageBestellungSHC` – „Das LVS
    erstellt in der SHCWare Bestellungen (pro Lieferant eine)“, neu vom 10.03.2026 (MA 444765), „zum Beispiel
    Retouren“, bisher verwendet von `SHC_LVS_KARDEX.parser_BestandSperrung`. Einschränkungen (Bestellart, Preise)
    noch aus dem Body zu klären.
  - **Wareneingang buchen:** `SHC_LVS_AUFGABEN.WareneingangRueckmeldung` → `SHC_LVS_IN.Wareneingang` – legt bei
    Bedarf den WE-Vorgang an, trägt die gemeldeten Mengen ein und **löst die Buchung aus** (Vorbilder laut
    Kommentar: `shc_jung_v.wareneingang2`, `shc_sup_e.S120_ReceiveArticleOrder`). Dazu `WareneingangOnDemand`
    (neuer WE-Vorgang zu einer Bestellnummer, 08/2023), `WareneingangUngeplant` (als Bestandskorrektur),
    `BestellungSperre`; Hook nach erfolgreicher Buchung `UH_SHC_LVS_IN_007` (Aufgabe, Mandant, WE-Vorgang).
  - Richtung SHC → LVS: `BestellungNeu`, `BestellPosNeu`, `BestellPosMengeAendern`, `BestellungLoeschen`,
    `WareneingangNeu` (Vorerfassung übergeben).
  - `T620LVS_POSITION` trägt u.a. `BESTELLUNGSNUMMER`, `BESTELLPOSITION`, `ARTIKELNUMMER`, `ARTIKELNUMMERLIEFERANT`,
    `EAN`, `ISTMENGE`, `LIEFERSCHEINNUMMER/-DATUM`, `LIEFERANT`, `CHARGE`, `SERIENNUMMER`, `VORGANGSNUMMER_WE`.
- **Aufrufmuster der Einkaufs-Packages ohne Maske** (aus Body `SHC_LVS_IN`, BS, 11.649 Zeilen, gelesen 2026-12-16 –
  so ruft SHC selbst die Basis-Packages aus einem Job auf; **noch nicht selbst ausgeführt**):
  - Sitzung: `SHC_Session.set_Sac(<SACNR>)`, `SHC_Session.set_betr(<MANR>)` (weitere: `set_lanr`, `set_apl`).
  - **Bestellung** (`pAnlageBestellungSHC`, Z. 11437 ff.): `shc_ek001.ResetBestellung` →
    `shc_ek001.InitBestellung(inBetrieb, inLager, inLieferant, inBart, inBestellung => 0, inBlas => null, inRecnum => null)`
    (0 = ok) → Nummer über `shc_ek001_i.Get_T141BEK_BENR` → je Position
    `shc_ek001.InitPosition(inBetrieb, inBestellung, inPosition => 0, inArtikel, inRecnum => null)`,
    Menge `shc_ek001_i.Set_T146BEP_BEME(<Menge>, <outFehlertext>)` (Boolean), `shc_ek001.SavePosition` (0 = ok;
    bei Fehler `ResetPosition`) → `shc_ek001.AbschlussBestellung` (0 = ok). Weitere Setter in `SHC_EK001_I`
    (`Set_T146BEP_BREKP`, `_LIME`, `_RUME`, `_STAT`, `Set_T141BEK_WERTKZ`, `_BUSY`); außerdem `SaveKopf`,
    `UpdateStatusPosition`, `UnlockBestellung`, `Loesche_Bezug`, `bestellung_parken(<Text>)`.
  - Die Standardroutine `pAnlageBestellungSHC` selbst übergibt **nur Artikel und Menge** (kein Preis, kein Termin,
    keine Fremdnummer), nimmt die Bestellart aus `T620LVS_KOPF.AUFTRAGSART` (im Code als TODO markiert), **parkt**
    die Bestellung und schickt eine Mail (Konstante `DIAS/LVS_EMAIL_BESTAND`) – also für Nacharbeit von Hand gedacht.
  - **Wareneingangsvorgang** (`WareneingangNeu`, Z. 3884 ff.): `SHC_Ek010_1.Clear_Row_T625Wek`,
    `Bilde_Vorgangsnummer`, `Set_T625Wek_Manr/_Lanr/_SAC/_Buda/_Bemerkung`, `Insert_T625Wek` (0 = ok) →
    `INSERT` in `T626BENR` (`VORGANG, MANR, BENR`, `STATUS` = Abruf) → Lieferschein `Clear_Row_T627Lsnr`,
    `Set_T627Lsnr_LsId(Bilde_Lsid(<Vorgang>))`, `_Lsnr`, `_Lsdat` (darf nicht leer sein), `_Manr`, `_Lanr`, `_Benr`,
    `_Vorgang`, `Insert_T627Lsnr` → **`SHC_Ek010_3.Fill_T628Wepo(<Vorgang>, <BENR>)`** legt die WE-Positionen aus
    den Bestellpositionen an.
  - **Mengen und Buchung** (`WeMengenEintragen` Z. 4222 ff., `Wareneingang` Z. 4997 ff.):
    `SHC_Ek010_3.Teilmenge_Eintragen(<Vorgang>, <WE-Position>, <Menge>)` (0 = Menge wie bestellt, 1 = Teillieferung,
    2 = mehr als erwartet; `Liefermenge_Eintragen` ist seit 05/2022 stillgelegt), Seriennummern per `INSERT` in
    `T628SN`, `T625WEK.STATUS = '1'`, `SHC_Ek010_1.Set_T625Wek_Vorgang(<Vorgang>)`, dann
    **`SHC_EK010_3.Vorgang_Buchen(<Vorgang>, 'ORZ')`** – Rückgabe leer = gebucht, sonst Fehlertext (dann `ROLLBACK`
    und `T628WEPO.TEILMENGE`/`STATUS` zurücksetzen). `'ORZ'` = ohne Rückstandszuteilung; die läuft getrennt über
    `T631RZ` (`STATUS`, `ZLAUF`, `VORGANG_WE`) und `SHC_EK010_4.Zuteilung(MANR, LANR, SAC, <Lauf>)`.
    Nullmengen werden nicht gebucht.
  - Fehlerprotokoll in SHC-Code: `shc_utl_logging.pDbLog_PlsqlException`; Artikel-Betrieb: `shc_util.Get_BetArt(MANR)`.
  - **Kein Lizenzhinweis** im Body von `SHC_LVS_IN` (Suche nach `T000…`, Lizenz, Registrier, Serial ohne Treffer).
- **`SHC_EK001` / `SHC_EK001_I` – Spezifikationen gelesen (BS, 2026-12-16, 1.642 bzw. 1.288 Zeilen):**
  - `SHC_EK001` hält den **ganzen Bearbeitungsstand in öffentlichen Package-Variablen** (`row_t141bek`,
    `row_t141bek_zusi`, `row_t146bep`, `row_t146bep_zusi`, dazu Lieferant, Artikel, Lager, Bestellart, je eine
    `_old`-Kopie) → gilt je Datenbanksitzung; eine Bestellung muss in **einer** Sitzung in einem Zug bearbeitet werden.
  - Kernroutinen laut Kommentar: `InitBestellung(inBetrieb, inLager, inLieferant, inBart, inBestellung default 0,
    inBlas, inRecnum)` – ohne Bestellart wird die Standard-Bestellart genommen, mit gültiger Bestellnummer wird die
    Bestellung **geladen** (Lieferant/Bestellart dann egal); `InitPosition(inBetrieb, inBestellung, inPosition
    default 0, inArtikel, inRecnum)` – Positionsnummer ≠ 0 lädt die Position, sonst neue Position zum Artikel;
    `SaveKopf`, `SavePosition`, `SavePositionsZusatz`, `AbschlussBestellung`, `ResetBestellung`, `ResetPosition`.
    Rückgabe überall `0` = fehlerfrei, sonst Fehlernummer (Protokoll in `T305LOG`); Text dazu:
    `GetErrorMessage(<Nr>)`.
  - Prüfroutinen, die man vorab aufrufen kann: `Pruef_Lieferant(manr, krnr)`, `Pruef_Bart(manr, bart)`,
    `Pruef_artikel(arnr)`, `pruef_vpe(<Menge in out>)` (Verpackungseinheit), `CheckBart(…)` (Bestellart für
    Sachbearbeiter/Lager/Lieferant zugelassen: `T417ASAC`, `T418ALAG`, `T419AKUN`, `T420ASEL`),
    `CheckLieferantBart`, `pruef_bestellsperre(manr, krnr, lanr, sac)`, `bestellung_pruefen(manr, benr)` (Text).
  - Weitere: `LockBestellung`/`UnlockBestellung`/`BestellungIsLocked`, `Loesch_position`, `Loesch_Bestellung`,
    `CopyBestellung`, `bestellung_parken(<Grund>)`/`bestellung_entparken(manr, benr)`, `GetLastPosition`,
    `get_bestellwert`, Liefertermin-Umwandlung `CONVERT_LTER(<Datum>, <Art>)` und `LTER(<in out>)`,
    Ausgabe `PruefBestellweg`, `Ausgabe`, `VerarbeiteAusgabe(manr, lanr, sac, benr, inDruckKz, inElektKz, Drucker,
    Abrufe)`, `Ausgabe_Per_Edifact`/`_Kollege`/`_Url`.
  - **`SHC_EK001_I`** = ein Setter-/Getter-Paar je Feld (950 Routinen): `Set_<Tabelle>_<Spalte>` als Funktion
    `(inValue in out, outMessage out varchar2) return boolean` und gleichnamig als Prozedur `(inValue in out)`.
    **`in out`** → es muss eine Variable übergeben werden, kein fester Wert. Setter gibt es für praktisch alle
    Spalten von `T141BEK`, `T141BEK_ZUSI`, `T146BEP`, `T146BEP_ZUSI`, außerdem `Set_t141bek_Row`/`Set_t146bep_Row`
    (ganze Zeile). Ob ein Setter nur zuweist oder auch prüft/nachrechnet (z.B. Preis → Preiskennzeichen), steht
    im Body – **noch ungeprüft**.
  - Für einen Import wichtige Felder mit Setter: Kopf `LTER` (Liefertermin, `VARCHAR2(6)`), `BDAT`, `KZBW`
    (Bestellweg), `EKSAC`, `ABNR`/`ABDAT` (Auftragsbestätigung), `ANGNR` (Bezug Lieferantenangebot, 55 Z.),
    `BANG` (Bestellangaben, 60 Z.), `LIBN`/`LIBE`; Position `BEME`, `BREKP` (Brutto-EK), `EINPR`, `REPPR`,
    `PREIEK`, `PRKZ` (`M` = manueller Bruttopreis, `S` = Sonder-Nettopreis), `LTER`, `ARLI` (Artikelnr. beim
    Lieferanten), `LAGO`, `AINR`/`APOS` (Auftragsbezug).
  - **Fremdschlüssel einer Schnittstelle:** `T141BEK_ZUSI.S_ART` (Schnittstellenart, 10 Z.), `S_REF`
    (Referenz-/Aufgabennummer, 20 Z.), `S_STATUS` (10 Z.) und dieselben drei Felder in `T146BEP_ZUSI` – laut
    Kommentar für „(LVS-)Schnittstellen“, mit Settern `Set_T141BEK_ZUSI_s_art/_s_ref/_s_status`. Naheliegender
    Platz für die Bestell-ID der REST-API (Dublettenschutz, Rückverfolgung); ob die LVS-Trigger/-Hooks
    (`UH_T141BEK_LVS_001`) auf `S_ART` reagieren, ist **ungeprüft**.
  - Kein Lizenzhinweis in beiden Spezifikationen.
- **Bestellarten bei BS** (`T015BART`, geprüft 2026-12-16; in Klammern Bestellungen der letzten 12 Monate, Betrieb
  30 / 70): `B` Bestellung (3.489 / 439, `PA06 = L`, `PA01` leer, `PA02 = 0`), `BI` interne Bestellung (427 / 0,
  `PA03 = 2`), `BR` Reparatur Fremd (57 / 25, `PA02 = 1` = keine Lagerfortschreibung), `BS` Strecke (0 / 0,
  `PA06 = S`), `BW` Reparatur Fremd „WE-Direkt“ (21 / 0, `PA02 = 1`, **`PA30 = J`**), `RT` Retoure (63 / 6,
  `PA15 = 1`). Beide Betriebe haben dieselben sechs Bestellarten; **keine Bestellart ohne Druck** (`PA01` überall
  `0` oder leer), alle mit Standard-Nummernkreis (`PA50 = 0`). Zusätzlich gibt es im Schema `BS` einen Betrieb
  **`MANR = 1`** mit den Bestellarten `A`/`B`/`R` ohne Belege – vermutlich Vorlage-/Auslieferungsbetrieb von SHC.
  Mengengerüst: knapp 4.000 Lagerbestellungen im Jahr über beide Betriebe (ca. 16 je Arbeitstag).
- **Wareneingang braucht keine gedruckte Bestellung** (BS, geprüft 2026-12-16, Bestellungen der letzten 12 Monate,
  `T141BEK` → `T147ZUG` über `MANR, BENR` per `EXISTS`): Bestellart `B`, Betrieb 30: `STAT = 2` (erfasst, nicht
  gedruckt) 1.163 Bestellungen, davon 1.148 mit Zugang; `STAT = 5` (gedruckt) 2.243, davon 2.149 mit Zugang;
  `STAT = 9` (storniert) 76, keine mit Zugang; `STAT = 1` 7. Betrieb 70: fast alles `STAT = 5` (414 von 439).
  Der Druck ist also freiwillig, obwohl `PA01` „mit Druck“ sagt; rund ein Drittel der Bestellungen in Betrieb 30
  wird nie gedruckt. Bestellweg `KZBW` bei `B`: überwiegend `0` (Brief/Normal) und `3` (Mail, 30: 871, 70: 326),
  wenige `2` (Fax); **kein Edifact (`5`), keine URL (`6`)**. Interne Bestellungen `BI` haben teils `KZBW = 9`
  (im Spaltenkommentar nicht erklärt). Stornoquote ca. 2 %.
- **`SHC_EK010_1` / `SHC_EK010_3` – Spezifikationen gelesen (BS, 2026-12-16, 310 bzw. 206 Zeilen):**
  - `SHC_EK010_1` = Zeilenpuffer je Tabelle des WE-Vorgangs (`T625WEK`, `T626BENR`, `T627LSNR`, `T628WEPO`,
    `T629RAB`/`T629RABM`): `Clear_Row_<Tab>`, `Set_<Tab>_<Spalte>(inValue in …)` (einfaches `in`, feste Werte
    erlaubt – anders als in `SHC_EK001_I`), `Insert_/Update_/Delete_<Tab>` → `Integer`,
    `Read_T625Wek(vorgang)`, `Read_T627LsNr(vorgang, lsid)`, `Read_T628Wepo(vorgang, ponr)`. Nummern:
    `Bilde_Vorgangsnummer`, `Bilde_LsId(vorgang)`, `Bilde_T628Wepo_Ponr(vorgang)`. Auch `T626BENR` hat Setter und
    `Insert_T626Benr` (`SHC_LVS_IN` schreibt dort direkt per `INSERT`). An der WE-Position setzbar u.a. `LMENGE`,
    `TEILMENGE`, `EINK`/`EIPR`/`REPR` (Preise), `LAGO`, `BEMERKUNG`, `STATUS`.
    `HOLE_OFFENE_BENR(manr, lanr, krnr)` liefert die offenen Bestellnummern eines Lieferanten.
  - `SHC_EK010_3` = Abläufe: `Fill_T628Wepo(inVorgang, inBenr default null, inLsId default null)`,
    `Add_T628Wepo(vorgang, benr, lsid)`, `Positionen_Eintragen(manr, benr, vorgang, status, lsid)`,
    `Teilmenge_Eintragen(vorgang, ponr, menge)` → Number, `Rest_Wie_Bestellt(vorgang)`,
    `Status_Eintragen(vorgang, ponr, status)`, `Check_OffeneMenge(vorgang)`,
    **`Pruefen_ob_gebucht_werden_kann(vorgang)`** → Text (seit 2019 öffentlich, für einen User-Hook),
    **`Vorgang_Buchen(inVorgang, inModus default null)`** → Text, `CLEAR_VORGANG(manr, vorgang)`,
    `Remove_WEPO(manr, vorgang, ponr, benr)`, `Build_Folge_WE`/`Check_Folge_WE` (Folgevorgang bei Teillieferung),
    `Pruef_vpe(menge, manr, lanr, arnr, benr)` → Text, `Send_WeInfo_Mail`.
    **`WE_Direkt(inManr, inLanr, inBenr)`** und `WE_Direkt_Vorerfassung(…)` – Wareneingang zu einer ganzen
    Bestellung in einem Aufruf (gehört zu `T015BART.PA30`); was genau gebucht wird, steht im Body – **ungeprüft**.
    Öffentliche Variablen: `gAutovorgang` (`N`), `isVorerfassung`, `ROW_T625WEK`, `Row_T147Zug`.
  - Laut Spaltenkommentar `T625WEK.STATUS`: **unverbuchte Vorgänge, die älter als 5 Tage sind, löscht `SYS_Reorg`**
    → WE-Vorgang erst anlegen, wenn wirklich gebucht wird. `T628WEPO.STATUS`: `T` = Teillieferung, `E` = erledigt;
    `LMENGE` = Menge, mit der gebucht wird; `TEILMENGE` = Menge der jeweiligen Zubuchung (mehrfach buchbar).
  - Kein Lizenzhinweis in beiden Spezifikationen.
- **`SHC_EK010_3` – Body gelesen (BS, 2026-12-16, 13.475 Zeilen; noch nicht selbst ausgeführt):**
  - **`Vorgang_Buchen(inVorgang, inModus)`** (Z. 8235 ff.): ruft selbst zuerst `Pruefen_ob_gebucht_werden_kann` auf
    (Fehlertext → Rückgabe, nichts gebucht), trägt `SHC_Current_Sac` als Sachbearbeiter in `T625WEK` ein,
    verarbeitet je Lieferschein/Bestellung (`Lieferung_Verarbeiten`), setzt `T625WEK.STATUS = '2'` und
    **schreibt fest** (`Vorgang_Beenden`), danach Umbuchung/Workflow und Hook `uh_shc_ek010_3_001(<Vorgang>)`.
    Rückgabe `NULL` = gebucht; `'Fehler beim Verbuchen , Siehe Fehlerprotokoll'` bei Fehler in der Verarbeitung;
    bei einer Exception: Protokoll (`shc_protokoll`), `ROLLBACK`, Exception wird **weitergereicht** → Aufrufer
    muss sie fangen.
  - **Modi** (`inModus`, max. 10 Zeichen): leer = normal mit Rückstandszuteilung; **`ORZ`** = ohne
    Rückstandszuteilung auf den Bezug; `SPLITT_LS` = gar keine Rückstandszuteilung (aus `SHC_EK010R`);
    `E` = Enderfassung (Buchungsdatum wird auf heute gesetzt, außer Konstante `DIAS/EK010_BUDA`); `V` =
    Vorerfassung; `WE_DIREKT` = Aufruf aus `WE_Direkt`.
  - **Teilverbuchung:** Hat mindestens eine Position `TEILMENGE ≠ 0`, bucht die Routine nur diese Positionen und
    darf dann auch auf einen schon verbuchten Vorgang (`STATUS = 2`) erneut buchen. Ohne Teilmenge und mit
    Konstante `DIAS/POS_AKTIVIEREN = J` tauscht `pSwitch_Vstatus` vorher `VSTATUS`/`LMENGE` der Positionen.
  - **`Pruefen_ob_gebucht_werden_kann`** (Z. 2482 ff.) meldet u.a.: Vorgang nicht gefunden / schon verbucht,
    Position ohne Lieferschein, Seriennummern fehlen, Rückstandszuteilungsvorschlag anpassen, Kabellängen bzw.
    Chargen/Längen fehlen (Konstante `BUCHEN_OHNE_CHARGE`), Stahllängen fehlen, CE-Zertifikat (Bauprodukte),
    **Wareneingangssperre** der Bestellposition (`T146BEP_ZUSI.WS_GRUND`), Lagerbestand würde negativ,
    Korrektur- und Warenpositionen gemischt, User-Exit `SHC_EK010_3.VALIDATEBUCHEN`. Die Sperrprüfung „Bestellung
    bei anderem Mitarbeiter in Arbeit“ läuft nur, wenn der Sitzungsparameter `AUFRUF_VORGANG_BUCHEN` = `EK010`
    oder `EDI_RE` ist („nicht bei Schnittstellen“). **Achtung:** Die Routine schreibt selbst (u.a. `COMMIT`)
    und gibt bei einer internen Exception `NULL` (= „kann gebucht werden“) zurück – als reiner Probelauf ungeeignet.
  - **`Teilmenge_Eintragen`** (Z. 1194 ff.): Rückgabe 0 = komplett, 1 = Teillieferung, 2 = mehr als offen
    (wird trotzdem eingetragen, Position `E`); setzt `TEILMENGE` und `STATUS` (`E`/`T`, Konstante `STATUSE`),
    schreibt fest. **Bei einer Exception ebenfalls Rückgabe 0** → Erfolg nur durch Nachlesen von
    `T628WEPO.TEILMENGE` sicher erkennbar.
  - **`Fill_T628Wepo`** (Z. 951 ff.): Positionen aller Bestellungen aus `T626BENR` eintragen,
    `T625WEK.STATUS = '1'`, `COMMIT`.
  - **`WE_Direkt(manr, lanr, benr)`** (Z. 8459 ff.): legt Vorgang „Wareneingang direkt“ an, Lieferscheinnummer/-datum
    aus `T141BEK_ZUSI.LSNR/LSDAT`, sonst aus **`T141BEK.ANGNR/ANGDAT`**; trägt für **alle** Positionen die offene
    Menge ein (`Rest_Wie_Bestellt`) und bucht mit Modus `WE_DIREKT`. Keine Rückgabe – Ergebnis über
    Sitzungsparameter `shc_util.get_parameter('FEHLER_WE_DIREKT')` (Fehlertext) und `'VORGANG_WE_DIREKT'`
    (Vorgangsnummer); Parameter `DLAUTOWE = '1'` → nur anlegen, nicht buchen. Liest die Arbeitstabelle
    `TMP_T028W` (Positionen entfernen/Menge ändern). Also nur für „ganze Bestellung auf einmal“.
  - Rund 50 `COMMIT`-Stellen im Body → keine umschließende Transaktion möglich (bestätigt).
  - Konstanten (`SHC_Get_Konstante('DIAS', …)`), die den Ablauf steuern: `POS_AKTIVIEREN`, `STATUSE`, `AUTORZ`,
    `AUTOVORGANG`, `BUCHEN_OHNE_CHARGE`, `EK010_BUDA`, `VERFNEGA`, `WENORUME`, `WELAGO`, `WELAGOWF`, `WEKALK`,
    `BEZUGUEBERL`, `DMS_ZWANG`, `DMS_ZWANG_GSART`, `DMS_ZWANG_INT`, `ST_WE_VERSION`, `SETSTATDL`. User-Exits:
    `SHC_EK010_3.FUELL_T147ZUG`, `.REORDER_POS`, `.VALIDATEBUCHEN`; Hooks `uh_shc_ek010_3_001/_002/_003`.
  - Kein Lizenzhinweis im Body.
- **Funktionskonstanten des Wareneingangs bei BS** (`T323FKON`, geprüft 2026-12-16): gesetzt sind nur
  **`DIAS/DMS_ZWANG`** für `MANR = 30` mit Inhalt `[BSM-]9999[-]99999999` (= im Wareneingang muss ein DMS-Code in
  diesem Format eingegeben werden; Betrieb 70 hat keinen Zwang) und `DIAS/EK010NAVI` = `T627LSNR.LSDAT`
  (Navigation in der Maske). **Nicht gesetzt** – also Programmstandard: `POS_AKTIVIEREN` (N), `STATUSE` (N),
  `AUTOVORGANG` (N), `WENORUME` (N), `AUTORZ`, `VERFNEGA`, `BUCHEN_OHNE_CHARGE` (N), `EK010_BUDA`, `BEZUGUEBERL`,
  `DMS_ZWANG_GSART`, `DMS_ZWANG_INT`.
  Der DMS-Zwang wird im Body `SHC_EK010_3` **nicht** beim Buchen geprüft (`DMS_ZWANG` kommt nur in
  `Build_Folge_WE` vor, um den Code in den Folgevorgang zu übernehmen) – die Pflichtprüfung sitzt demnach in der
  Maske EK010 (Schluss aus dem Body, Maske nicht einsehbar). Der Code steht in `T627LSNR.DMSCODE`; ist er gefüllt,
  schreibt `Ausgabe_DMS` beim Buchen die Verschlagwortung für das Archiv (`SHC_DMS.Add_FileId(<Code>, 'WEL')`,
  Schlagworte Lieferant, Lieferschein, Bestellnummern). Ohne Code bucht das Package, aber der Lieferschein hat
  dann keinen Archivbezug.
  **Nutzung (BS, geprüft 2026-12-16, verbuchte Vorgänge der letzten 12 Monate, `T625WEK` ⋈ `T627LSNR` über
  `VORGANG`):** Betrieb 30: 5.818 Lieferscheine, 4.420 mit `DMSCODE` (76 %), davon 4.415 mit Präfix `BSM-`,
  Länge 10–17 Zeichen; Betrieb 70: 548 Lieferscheine, keiner mit Code. Rund 6.400 Lieferscheine im Jahr über
  beide Betriebe (ca. 25 je Arbeitstag) bei knapp 4.000 Lagerbestellungen → Teillieferungen sind normal.
  **Kein Testschema für BS** (2026-12-16): auch eine Schemakopie steht nicht zur Verfügung.
- **Sonderartikel im Wareneingang bei BS** (`T147ZUG` ⋈ `T141BEK`, geprüft 2026-12-16, Zugangspositionen der
  letzten 12 Monate): `ARTZUG` überall leer (alles über den normalen Wareneingang EK010), `KATR` leer bzw. `0`
  (**keine Kabel-/Chargenartikel** im Zugang). Kritisch ist nur **`GEKZ = 3`** (Gerät mit Gerätekartei):
  Betrieb 30, Bestellart `B`: 3.508 von 9.769 Zugangspositionen (36 %) in 1.776 Bestellungen; `BI` 341 von
  1.972; Betrieb 70, `B`: 66 von 1.044 (6 %) in 52 Bestellungen. `GEKZ = 1` kommt praktisch nicht vor (5 Positionen).
  `Pruefen_ob_gebucht_werden_kann` verlangt bei `GEKZ = 3` und Menge > 0, dass in **`T628SN`** (`VORGANG, PONR,
  SERNR`) genau so viele Seriennummern stehen wie die Liefermenge – sonst „Seriennummern nicht zugeordnet“.
  `GEKZ` der WE-Position kommt aus `T146BEP.GEKZ`; es wird geleert bei Bestellart mit `PA02 ≠ 0` (keine
  Lagerfortschreibung), `PA32` in (1, 2), Wertgutschrift (`T141BEK.WERTKZ = J`), Status `B`/`G` (Retoure) und auf
  `0` gesetzt bei Auftragsbezug, wenn die Auftragsart `PA02 = 0` hat. `SHC_LVS_IN` schreibt gemeldete
  Seriennummern per `INSERT` in `T628SN` (Z. 4704).
- **Kundenspezifikation EKA → SHCware (BS, 2026-12-19):** EKA = Einkaufsautomation des Kunden; sie übergibt über
  den „BSM Integration Hub“ an SHCware (der Hub liest heute schon aus SHCware). Betrieb 30 = BSm, 70 = MHC;
  Betrieb 70 hat nur Lager 80; in Betrieb 30 u.a. Lager 52 und 61. Verlangt: Bestellungen als Vollstand mit
  Version (anlegen, ändern, stornieren), Wareneingang mit Korrektur, interne Umbuchung zwischen Lagern von
  Betrieb 30. Abgleich in `shc-aenderungen/REST_Bestellimport_Wareneingang_Konzept.md`, Abschnitt 10.
  Dort genannte Funktionsparameter: `DMSWE`, `DMS_ARCHIVDRU`, `RZNACHBU`, `EK010BPROZ`, `EK010INTERN`, `BMEDIUM`,
  `UMRFAK27`, `DMS_ZWANG_INT` – Doku in `T322DKON`, aktive Werte in `T323FKON`; `EK010BPROZ`, `EK010INTERN`,
  `DMS_ZWANG_INT` bei BS nicht gesetzt (2026-12-16), Rest ungeprüft. Seriennummern-Datei `T093NR`
  (`MANR, BLNR, LAUF, AIBENR, PONR`, `NUMMER`, `ARNR`) wird von der Buchung gefüllt, Eingabe im Wareneingang
  über `T628SN`. `T141BEK.AINRUMB` = Auftragsnummer des Umbuchungsauftrags (interne Bestellung), `LAGIU` =
  Lager des internen Wareneingangs; `T141BEK.FRN10` = Ansprechpartner (`T058ASP.PERSNR`), `ZUST` = Zuständig
  (25 Z.), `KOT1`/`TYPP` = genereller Rabatt auf alle Positionen.
- **Eigene Packages und Updates** (Auskunft M. Metzler, 2026-12-16): eigene Packages bleiben bei SHCWare-Updates
  erhalten; SHC garantiert nicht, dass ihre Packages unverändert bleiben (wird akzeptiert). Vorgabe für eigene
  Entwicklungen: **keine lizenzpflichtigen SHC-Module verwenden**. Eigene Tabellen und Packages beginnen mit
  **`HCC_`** (Vorgabe 2026-12-16). **Für BS gibt es keine Testdatenbank** (2026-12-16) – Tests eigener
  Entwicklungen brauchen eine Schemakopie oder laufen stufenweise im Echtsystem.
- **Lizenz/Registrierung (aus Kommentaren, auf DB ungeprüft):** `T000MOD` = „Registrierpflichtige Module in SHCware“
  (`MODUL`, `BEZEICHNUNG`), `T000SER` = Seriennummer je `BETRIEB`/`MODUL` („ein Modul ist nur in Verbindung mit einer
  Registriernummer gültig“), `T000REG` = Registrierung je `BETRIEB`/`APPLIKATION` (Anzahl Benutzer/Betriebe/Lager,
  `GUELTIGBIS`). `REGCODE` und `SERIAL` sind Lizenzschlüssel → nie abfragen/ins Repo. Web-Apps: `AP000LIZENZ`.
  In den Spezifikationen von `SHC_UTL_HTTP`, `SHC_LVS_IN`, `SHC_LVS_AUFGABEN` steht kein Lizenzhinweis.
  **BS geprüft 2026-12-16:** `T000MOD` ist **leer** (keine Liste der registrierpflichtigen Module in der DB);
  `T000SER` hat 25 Module, alle unter `BETRIEB = 30` (keins unter 70): APP-AD05, ARS-X, CTI, DAT, DATAEXPORT, DNL,
  EDI-KR, FEK, IANA, KIBES, LOGICAL, ONLK, SER, SHC-TOOL, SMDE, STL-A, STL-C, VINFO, VOB, WAB, WLN,
  XRECHNUNG-BASIS, XRECHNUNG-BASIS_EXT-V2, XRECHNUNG-BASIS_EXT-V3, ZUGFERD-V2. Kein Modul für LVS, Einkauf oder
  HTTP/REST → Einkauf ist offenbar Grundumfang; für LVS hat BS keine Registrierung. **Fundstellen `T000SER` im Quelltext (BS, 2026-12-16):** zentrale Prüfroutine in `SHC_SESSION` (Spec Z. ~320,
  Body Z. ~1750, Parameter `inModul`, Warnung `WAR_LICENSE_T000SER`; gleichartig in `NET_SESSION`); eigene Prüfungen
  in `SHC_APPS`, `SHC_NET_KASSE`, `SHC_RAMAIL.fCheckLizenz`, `SHC_ZUGFERD`; Modulnamen als Konstanten z.B.
  `SHC_ATP_SELECT` (`ATP-BASIS`), `SHC_DATAEXPORT` (`DATAEXPORT`), `SHC_MS_GRAPH` (`MS_GRAPH[-…]`).
  Die Routine in `SHC_SESSION` ist `fDoInitDefaultForm(inManr, inLanr, inModul, …)` = Prüfung beim **Programmstart**
  einer Maske (Rückgabe FALSE → Programm startet nicht) – für Package-Aufrufe aus einem Job ohne Bedeutung.
  Lizenz-Package: **`SHC_Lizenz`** (u.a. `pAllowTempModulSerial(Betrieb, Modul, Unit, Zeile)`).
  Suche nach `LICEN`/`LIZENZ` (BS, 2026-12-16): **kein Treffer in `SHC_EK001%`, `SHC_EK010%`, `SHC_LVS%`**;
  `SHC_UTL_HTTP` Body ruft an 5 Stellen (Z. 1967, 2025, 2095, 2170, 2889) `SHC_Lizenz.pAllowTempModulSerial(…,
  'DATAEXPORT', …)` auf („damit das Modul immer mind. temporär lizenziert ist“) – das Package schaltet sich das
  Modul DATAEXPORT also selbst frei. Zuordnung über die Routinen-Übersicht des Bodys (BS, 2026-12-16):
  Z. 1967/2025 = `fPrintResponse_SqlData`, Z. 2095/2170 = `fRequest_SqlData`, Z. 2889 = `pRest_ReceiveData`
  (REST-Eingang). **`fRequest` (Z. 1041–1646) und `fRequest_T611Wsdl` (Z. 1647–1951) haben keinen Lizenzbezug.**
  BS hat DATAEXPORT ohnehin registriert. Weitere Routinen im Body: `Delegate`, `TestReceiver`, `Test`,
  `pRest_CreateWebservices[_OAuth|Headers]`.
- **HTTPS aus der Datenbank funktioniert bei BS derzeit nicht** (`T401HTTPREQ`, 2026-12-16): 15 Aufrufe, alle `POST`
  an `https://apex.shcom.de`, täglich ca. 19:48 vom 01.12. bis 15.12.2026 (offenbar ein nächtlicher SHC-Job), alle
  ohne HTTP-Status mit **`ORA-28759: Fehler beim Öffnen von Datei`** = Oracle-Wallet (Zertifikatsspeicher) nicht
  lesbar/nicht vorhanden. Sonst keine Ziele. Ob die Netzwerkfreigabe (ACL) passt, lässt sich daraus nicht ablesen.
  Im Schema `SHC` stehen laut Statistik 16 Zeilen – vermutlich derselbe Job. **`T611WSDL` ist bei BS leer**
  (2026-12-16) – kein Webservice eingerichtet; woher der SHC-Job sein Wallet nimmt, ist ungeprüft.
- **User-Hooks:** eigenständige Prozeduren/Funktionen `UH_<Package oder Tabelle>_<Nr>` (ca. 115 Treffer allein für
  EK010/LVS), z.B. `UH_SHC_EK010_3_001`, `UH_T141BEK_LVS_001`, `UH_T146BEP_LVS_001`, `UH_EK001_LVS_001`. Zweiter
  Erweiterungsmechanismus neben `T471UEXIT`; Bedeutung/Aufruf noch ungeprüft.
- **HTTP:** Package `SHC_UTL_HTTP` – `fRequest` (ausgehend, Protokoll `T401HTTPREQ`, im Schema `SHC` 16 Zeilen),
  `pRest_POST_ReceiveData` (eingehend, Protokoll `T401HTTPREC`, leer). Zugangsdaten je Webservice in `T611WSDL`
  (Basis-URL, Wallet, Proxy, OAuth-Felder), FTP in `T611FTP`. Jobs: View `SHC_SCHEDULER_JOBS`.
- **Bestellung von außen:** `T130BEVO_EXTERN` (externe Bestellvorschläge über `T401HTTPREC.RECEIVEID`, `AUTO = 'J'` →
  automatische Bestellung, sonst SHC322-Parameter `AUTOBESTELL`; ohne Preis/Termin/Fremdnummer). `T646VOR` =
  Vorschlagstabelle für den automatischen Bestellaufbau (EK001V). `T623KOPF`/`T624POS` + `SHC027` bauen
  **Verkaufsaufträge**, nicht Bestellungen (`T623PROT.FEHLERSART = 'B'` nur als Folge).
- **Wareneingang:** `T625WEK` (`STATUS` 1 = zugeordnet/unverbucht, 2 = verbucht) → `T626BENR`, `T627LSNR`,
  `T628WEPO` (`LMENGE` = Buchungsmenge) → verbucht nach `T142ZUKO` (`LFDWES` = Vorgang) und `T147ZUG`
  (`FRN4` = Vorgang, `FRN8` = Vorgangsposition; `ARTZUG` leer = EK010E, 1 = EK009, 2 = UP147N).
  Oracle-FKs vorhanden: `T626BENR`/`T627LSNR`/`T628ZWEPO` → `T625WEK` (`VORGANG`), `T628WEPO` → `T627LSNR`
  (`VORGANG, LSID`).
- **Vorerfassung von außen:** Lieferavis `T628LAK`/`T628LAP` (`WE_VORGANG` → `T625WEK`; Import `SHC_EDIFACT`,
  Steuerung `T680IMP`), MDE `T628ZWEPO` und `T680MDES`/`T680MDEP`, allgemeine LVS-Schnittstelle `T620LVS_*`.
- **„WE direkt“:** `T015BART.PA30`, `T141BEK_ZUSI.LSNR`, `T625WEK.VORVORGANG`.
- **Status Bestellung:** `T141BEK.STAT` 1 = in Erfassung, 2 = erfasst, 5 = gedruckt, 9 = storniert;
  `T146BEP.STAT` T = Teillieferung, E = erledigt, L = gelöscht; `T141BEK.KZBW` = Bestellweg (5 = Edifact, 6 = URL).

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
Lösungsvorschlag: Konstante `DIAS/LAGERFORTSONDER` (MANR 50, Kennung `LM`, Inhalt `66,69`), Details unten.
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
- **Lösungsvorschlag (Stand 2026-11-26, noch nicht entschieden):** A) `T323FKON` `DIAS/LAGERFORTSONDER`, MANR 50, Kennung `LM`,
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

### Rechnungssperre – Stand (2026-11-26)
- Kundenunterlage erstellt (Link oben), Empfehlung Weg A (`LAGERFORTSONDER` LM/66,69), C (SHC043 setzt `NEGA = 2` nur an
  der Blechkomponente) als dauerhafte Lösung. **Wartet auf:** Freigabe Kunde, Klärung mit SHC (Konstante in der
  Version wirksam? Statistik/Einstandspreis/Rohertrag ohne Lagerführung? Kosten C).
- Danach: Konstante setzen, an nächster LogiCAL-Rechnung prüfen; erst dann neue MAN-Chargen 011438 (2.700 kg, 103802),
  011453 (300 kg, 1016008), 011454 (270 kg, 100230) wie am 25.11. ausbuchen (`queries/hs_blechchargen_man_ausbuchen.sql`,
  Datum/Erwartungswerte anpassen).
- Bis dahin: Kunde soll keine MAN-Chargen mehr anlegen.
- Offen, nicht beauftragt: 256 `LE`-Aufträge ohne LogiCAL (seit 07/2025) verkaufen Blech aus 66/69 – Abgang wird vom
  nächsten DIP-Lauf vermutlich zurückgenommen, Charge bleibt → möglicherweise zweite Quelle zu hoher Chargenbestände.
- LogiCAL-Seite (Repo LogiCal, `SHCWareExportHelper`): Kundenmaterial geht mit 0,01 kg raus (`OhneMaterialKosten`);
  `SHC043` sucht die Charge im KALK2-Pfad nur über `T034TRZU.FREI_6` (LAGO fest `'0'`) und findet sie offenbar meist
  nicht (keine `T036HIST`-Einträge aus dem Import bei 103802) – fände er sie, würde zusätzlich zum DIP-Lauf abgebucht.
