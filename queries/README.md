# queries/

Geprüfte, wiederverwendbare Abfragen. Dateikopf je Datei: Zweck, Mandant(en), Datum der Prüfung.

| Datei | Zweck | Art |
|---|---|---|
| `t056ad_excel_abgleich_kunden.sql` | Kundenstamm (ILN, KULI, VERB, LNR) aus Excel-Liste aktualisieren | DML |
| `kbs_bestandsdatei_lager72.sql` | Bestandsdatei Lager 72 (KBS) | SELECT |

### Bereinigung Kommunikation `T042WKOM` (SHC, 2026-12-02) – in dieser Reihenfolge
1. `t042wkom_mail_schraegstrich.sql` – `/` statt `@` (enthält die Sicherung aller Mail-Zeilen)
2. `t042wkom_webadresse_unter_mail.sql` – Webadressen unter Mail-Art → `WWW`
3. `t042wkom_mail_ohne_adresse.sql` – leere Mail-Einträge löschen
4. `t042wkom_telefon_unter_mail.sql` – Telefon-/Faxnummern unter Mail-Art → `TEL1`/`FAX`/`Mobil`
5. `t042wkom_mail_hochkomma.sql` – Hochkommas am Anfang/Ende entfernen
6. `t042wkom_mail_ungueltig_loeschen.sql` – Rand-Leer-/Steuerzeichen trimmen, Rest löschen
7. `t042wkom_telkz_mail_www.sql` – `TELKZ`: Mail `E`, Web `I`
8. `t042wkom_www_ausreisser.sql` – Mail/Telefon/leer unter `WWW` bereinigen
