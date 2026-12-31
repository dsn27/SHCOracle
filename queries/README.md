# queries/

Geprüfte, wiederverwendbare Abfragen. Dateikopf je Datei: Zweck, Mandant(en), Datum der Prüfung.

| Datei | Zweck | Art |
|---|---|---|
| `t056ad_excel_abgleich_kunden.sql` | Kundenstamm (ILN, KULI, VERB, LNR) aus Excel-Liste aktualisieren | DML |
| `t042wkom_invoic_excel_abgleich.sql` | Kundenstamm (Name2–4, KULI, Rechnungsmail `Invoic`, ZUGFeRD, LNR) aus Excel-Liste pflegen, KommKz `Lager`, KBS | DML |
| `bs70_kunden_excel_abgleich.sql` | Kundenstamm Betrieb 70 (BS, „MHC“) aus Excel pflegen: Mail, USt-ID, Steuernr., Leitweg-ID, Land, KULI, ZUGFeRD | DML |
| `bs_shc679k_xrechnung_import.sql` | Excel-Liste „SHC679K_neu“ (E-Rechnungsversand je Kunde, XRechnung) in `T679ERK` importieren, BS Betrieb 30 und 70 – **ausgeführt 2026-12-31** | DML |
| `bs_artikel_mengeneinheit_stk.sql` | Artikel ohne Mengeneinheit (`T051ART.TXMEVK`/`TXMEEK`) auf STK setzen, BS Betrieb 30 und 70 – **ausgeführt 2026-12-31** | DML |
| `bs30_kunden_excel_abgleich.sql` | Kundenstamm Betrieb 30 (BS) aus Excel pflegen: Mail, USt-ID, Steuernr., Leitweg-ID, Land, Anrede, ZUGFeRD (ausgeführt 2026-12-23) | DML |
| `bs_laenderstamm_pruefen.sql` | Länderstamm (`T065SCH` `LS`) gegen ISO-Tabelle prüfen und korrigieren (Land in E-Rechnungen), BS | DML |
| `t337infp_zugferd_je_branche.sql` | ZUGFeRD-Kennzeichen (`T337INFP` `S13`) für alle Kunden einer Branche setzen, KBS | DML |
| `kbs_erechnung_datenabgleich_import.sql` | Excel „eRechnung Datenabgleich“ in `T679ERK`, `T056AD`, `T337INFP` einspielen, KBS – **eingespielt am 31.12.2026** | DML |
| `bs_fakturiersperre_sepa.sql` | BS (Betrieb 30 und 70): Fakturiersperre für SEPA-Kunden in Kundenstamm und offenen Aufträgen setzen – **gesetzt am 31.12.2026, Aufheben offen** | DML |
| `kbs_fakturiersperre_sepa.sql` | KBS: Fakturiersperre für die SEPA-Kunden in Kundenstamm und offenen Aufträgen setzen und später aufheben – **gesetzt am 31.12.2026, Aufheben nach dem SHC-Update offen** | DML |
| `kbs_bestandsdatei_lager72.sql` | Bestandsdatei Lager 72 (KBS) | SELECT |
| `kbs_kundenliste_vertriebsmerkmale.sql` | Kunden eines Vertreters mit Vertriebsmerkmalen (T337INFP), KBS | SELECT |
| `kbs_kundenliste_kontaktdaten.sql` | Kundenliste mit Anschrift, Kontaktdaten, Branche, Vertretern, letztem Kontakt, KBS | SELECT |
| `shc_kunden_stammdaten_umsatz.sql` | Kundenstammdaten mit Umsatz je Geschäftsjahr, KBS – **Entwurf, ungeprüft** | SELECT |
| `t093nr_seriennummern_nachpflegen.sql` | Seriennummern zu gelieferter Auftragsposition nachtragen (T093NR), KBS | DML |
| `t499isel7_alten_lsql_wiederfinden.sql` | Überschriebenen Abfragetext des Datenversands (T499ISEL7.LSQL) wiederfinden | SELECT (legt Hilfstabelle `TMP_…` an) |
| `userexit_analyse.sql` | User-Exits (SHC471U/`T471UEXIT`) lesen, Aufrufstelle im Package-Quelltext finden, Datenprüfung | SELECT |
| `kbs_rueckstand_nicht_bestellbar_analyse.sql` | Artikel nicht auftragsbezogen bestellbar / fehlt im Bestellvorschlag („Keine weiteren Sätze zum Auflösen“): Rückstände, Lagerstamm, offene Bestellungen, KBS | SELECT |
| `hs_blechchargen_abgleich_logical.sql` | Blech-Chargen mit Bestand in SHCWare ohne aktives Blech in LogiCAL, HS | SELECT |
| `hs_blechchargen_ausbuchliste_kunde.sql` | Kundenliste der auszubuchenden Blech-Chargen, HS | SELECT |
| `hs_blechchargen_man_ausbuchen.sql` | Von Hand eingebuchte Blech-Chargen (MAN) ausbuchen, HS | DML |
| `hs_rechnungssperre_blech_analyse.sql` | Ursache der Rechnungssperren bei Blechartikeln aus LogiCAL-Aufträgen, HS | SELECT |
| `hs_logical_auftragsliste_anarbeitung.sql` | Excel-Auftragsliste des Kunden: LogiCAL-Aufträge mit VK Material/Lohn, Zeiten, Anarbeitungen je Art, Terminen, HS | SELECT |

### Bereinigung Kommunikation `T042WKOM` (SHC, 2026-12-02) – in dieser Reihenfolge
1. `t042wkom_mail_schraegstrich.sql` – `/` statt `@` (enthält die Sicherung aller Mail-Zeilen)
2. `t042wkom_webadresse_unter_mail.sql` – Webadressen unter Mail-Art → `WWW`
3. `t042wkom_mail_ohne_adresse.sql` – leere Mail-Einträge löschen
4. `t042wkom_telefon_unter_mail.sql` – Telefon-/Faxnummern unter Mail-Art → `TEL1`/`FAX`/`Mobil`
5. `t042wkom_mail_hochkomma.sql` – Hochkommas am Anfang/Ende entfernen
6. `t042wkom_mail_ungueltig_loeschen.sql` – Rand-Leer-/Steuerzeichen trimmen, Rest löschen
7. `t042wkom_telkz_mail_www.sql` – `TELKZ`: Mail `E`, Web `I`
8. `t042wkom_www_ausreisser.sql` – Mail/Telefon/leer unter `WWW` bereinigen
