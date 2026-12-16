# User-Exit KBS: Fakturiersperre für Kunden bestimmter Branchen

Stand: 2026-12-16 · Mandant KBS (Schema `SHC`, MANR 46) · Bezug: Programm SHC471U (Tabelle `T471UEXIT`),
Exit `SHC_AB001.LOADAUFTRAGDEFAULTS`, Package `SHC_AB001` (Zeilenangaben: Package Body, Stand 15.12.2026)

**Status: eingebaut und getestet am 16.12.2026** (Einbaufassung unten; Test gemeinsam mit Mario Krancher (KBS), laut
M. Metzler erfolgreich – welche Einzelfälle der Tabelle unten geprüft wurden, ist nicht festgehalten).
Aktiv für alle Benutzer und alle Auftragsarten, Branchen 22, 43, 59, 64, 69, nur Fakturiersperre.
Aufwand 3 Std. × 112,50 EUR = 337,50 EUR, gilt als genehmigt, solange Herr Schmitt nichts anderes sagt.

## Anforderung (Mail M. Schmitt, 11.12.2026)

Gehört der Kunde einer der Branchen **22, 23, 43, 59, 64, 69** an (Kundenstamm SHC056K, Feld „Branche“ =
`T056AD.KDSTAT`), soll im Auftragskopf (AB001) das Feld „Fakturiersperre“ (`T081AUK.KZPORTO`) grundsätzlich
mit **1** vorbelegt sein. Hintergrund: Vor der Rechnung müssen z. B. Lieferavise angefügt werden; erst wenn der
Mitarbeiter die Sperre aufhebt, soll der Auftrag über Status 4 hinausgehen.

**Nachtrag (Mail M. Schmitt, 15.12.2026):** Zusätzlich soll die **Freigabesperre** im Auftragskopf gesetzt werden
(Feld „Freigabesperre“ im Block „Änderungspositionen“, daneben „Grund“). Die Mail beantwortet die offenen Fragen
(Auftragsarten) nicht und enthält keine Freigabe der Aufwandsschätzung.

**Nachtrag (16.12.2026, über M. Metzler):** Branche **23** entfällt. Gültige Liste: **22, 43, 59, 64, 69**
(282 Kunden, Stand 15.12.2026). Die **Freigabesperre wird doch nicht gebraucht** – es bleibt bei der
Fakturiersperre allein.

## Analyse

- Die Fakturiersperre wird im Standard aus dem Kundenstamm vorbelegt: `LoadAuftragDefaults` setzt
  `row_t081auk.kzporto := row_t056ad.faktsp` (Z. 3144) und kopiert den Wert in den Lieferscheinkopf
  (`row_t082auli.kzporto`, Z. 3146).
- Danach ruft dieselbe Prozedur den Exit `SHC_AB001.LOADAUFTRAGDEFAULTS` auf (Z. 3257). Der Exit kann den Wert
  also überschreiben, muss aber **Kopf und Lieferscheinkopf** setzen.
- `LoadAuftragDefaults` läuft nur bei der **Neuanlage** (auch Belegimport) und beim **Kundenwechsel** im Auftrag.
  Hebt der Mitarbeiter die Sperre auf, kommt sie beim Speichern nicht zurück. (Die Exits `VALIDATE_KOPF` und
  `SAVEKOPF` laufen dagegen bei jedem Speichern und sind deshalb ungeeignet.)
- Der Kundensatz steht im Exit als `shc_ab001.row_t056ad` bereit, die Auftragsart (`row_t081auk.aart`) ist zu
  diesem Zeitpunkt schon gesetzt (Z. 4690).
- Daten (15.12.2026): 287 Kunden in den sechs Branchen, alle `FAKTSP = 0`; `KDSTAT` ohne Leerzeichen/Vornullen.
  Die Sperre `1` wird heute schon von Hand gesetzt (55 Aufträge in 12 Monaten). Wert `2` (Anfuhrkosten-Automatik,
  Z. 16919) kommt nicht vor.

### Freigabesperre – am 16.12.2026 wieder gestrichen, Analyse bleibt als Wissen stehen

Aus Spaltenkommentar und Quelltext, nicht mit Daten geprüft, nicht eingebaut.

- Feld „Freigabesperre“ = `T081AUK.ANTX` (`J` = Lieferungen des Auftrags dürfen nicht freigegeben werden, solange
  die Sperre aktiv ist); „Grund“ = `T081AUK.FRA5` (Textschlüssel).
- Standard-Vorbelegung aus der Auftragsart: `T012AART.PA64` in (`S`, `J`) → `row_t081auk.antx := 'J'`
  (`LoadAuftragDefaults`, Z. 3138) – ebenfalls **vor** dem Exit, derselbe Exit kann das Feld also setzen.
- Wirkung im Ablauf: Die Freigabesperre greift **vor** Status 4 (Freigabe zur Fakturierung), die Fakturiersperre
  danach. Mit beiden Sperren muss der Mitarbeiter zwei Kennzeichen aufheben.
- Quelltextsuche nach `ANTX` über alle Packages (15.12.2026): In `SHC_AB001` wird das Feld nur gesetzt
  (Z. 3139 Vorbelegung, Z. 23457 beim Wandeln `:= 'J'`), nie zurückgesetzt; `SaveKopf` schreibt es nur nach
  `T081AUK` (kein Gegenstück im Lieferscheinkopf gefunden). Die Maske ändert es über
  `SHC_AB001_I.Set_T081AUK_ANTX` (mit Änderungsprüfung `CheckAenderungen`). `SHC_AB001A` Z. 17086 kopiert es aus
  einem anderen Auftragskopf. Die Schnittstelle `SHC_ASSTEC` setzt/löscht es per `UPDATE` (nur relevant, falls
  KBS sie nutzt).
- Geprüft wird die Sperre in `SHC_PRUEFUNGEN` (Z. 1148 ff.): `PruefFreigabesperre()` läuft in den Prüfmodi 94
  und 98; das Ergebnis geht durch `FehlerAus`, das je Einstellung einen **Fehler** (2000–2999, blockiert) oder
  nur einen **Hinweis** (3000–3999) daraus macht. Ob die Sperre bei KBS wirklich blockiert, zeigt erst der Test.
- Beim Wandeln (Z. 23456) setzt der Standard `ANTX = 'J'` nur, wenn die neue Auftragsart `PA64` in (`S`, `J`) hat.
  `SHC_AB001A` Z. 17086/17087 übernimmt `ANTX`, `KZPORTO` und `PORTO` aus einem Ursprungs-Auftragskopf – vermutlich
  der Weg, auf dem beide Sperren beim Kopieren/Wandeln mitgehen (Testfall 6).
- Offen: welche Werte kommen in den Daten vor, soll ein Grund (`FRA5`) mitgesetzt werden?

### Alternative ohne Programmierung

`T056AD.FAKTSP = 1` bei allen Kunden der Branchen pflegen (einmaliges Update + jeder neue Kunde von Hand).
Verworfen, weil neue Kunden und Branchenwechsel nicht automatisch erfasst würden.

## Code

Exit `SHC_AB001.LOADAUFTRAGDEFAULTS` – bisheriger Inhalt (Stand 15.09.2008, SAC `SHC$`):

```sql
Declare
  Begin 
 if shc_ab001.row_t081auk.aart = 'RR' then
  shc_ab001.row_t081auk.vart := null;
  shc_ab001.row_t081auk.tour := null;
  shc_ab001.row_t081auk.vang := null;
 end if;
End;
```

Neuer Inhalt (bestehender `RR`-Block unverändert, zweiter Block neu) – **Einbaufassung vom 16.12.2026**:

```sql
Declare
Begin
  if shc_ab001.row_t081auk.aart = 'RR' then
    shc_ab001.row_t081auk.vart := null;
    shc_ab001.row_t081auk.tour := null;
    shc_ab001.row_t081auk.vang := null;
  end if;

  /* 16.12.2026: Fakturiersperre fuer Kunden der Branchen 22, 43, 59, 64, 69 (Anfrage KBS).
     Nur wenn noch keine Sperre/Porto-Regel aus dem Kundenstamm (T056AD.FAKTSP) vorbelegt ist. */
  if ltrim(trim(shc_ab001.row_t056ad.kdstat), '0') in ('22', '43', '59', '64', '69')
     and nvl(shc_ab001.row_t081auk.kzporto, 0) = 0 then
    shc_ab001.row_t081auk.kzporto  := 1;
    shc_ab001.row_t082auli.kzporto := 1;
  end if;
End;
```

Variante mit Freigabesperre (Nachtrag 15.12.2026) – **verworfen am 16.12.2026, nicht einbauen**:

```sql
Declare
Begin
  if shc_ab001.row_t081auk.aart = 'RR' then
    shc_ab001.row_t081auk.vart := null;
    shc_ab001.row_t081auk.tour := null;
    shc_ab001.row_t081auk.vang := null;
  end if;

  /* 16.12.2026: Fakturier- und Freigabesperre fuer Kunden der Branchen 22, 43, 59, 64, 69 (Anfrage KBS) */
  if ltrim(trim(shc_ab001.row_t056ad.kdstat), '0') in ('22', '43', '59', '64', '69') then
    if nvl(shc_ab001.row_t081auk.kzporto, 0) = 0 then
      shc_ab001.row_t081auk.kzporto  := 1;
      shc_ab001.row_t082auli.kzporto := 1;
    end if;
    shc_ab001.row_t081auk.antx := 'J';
  end if;
End;
```

Varianten:
- **Testphase** (nur ein Sachbearbeiter): Bedingung um `and shc_current_sac = '<SAC>'` ergänzen.
- **Nur bestimmte Auftragsarten:** Bedingung um `and shc_ab001.row_t081auk.aart in ('LE', …)` ergänzen.
  Vorsicht: Gewandelte Belege laufen nicht durch den Exit (siehe offene Punkte) – wer z. B. Angebote ausnimmt,
  bekommt beim Wandeln in einen Auftrag keine Sperre.

## Einbau

Durchgeführt am 16.12.2026 über SHC471U. Vorgesehene Sicherung: `T471UEXIT_BAK_20261216` (ob angelegt, nicht
bestätigt).

1. Sicherung: `create table t471uexit_bak_<JJJJMMTT> as select * from t471uexit;`
2. SHC471U → Exit `SHC_AB001.LOADAUFTRAGDEFAULTS` → Code ersetzen → „SQL prüfen“ → speichern
   (die Maske setzt `SAC`/`DATUM`; kein direktes `UPDATE` auf `T471UEXIT`).
3. Auftragserfassung neu starten (ob der Exit-Code je Sitzung zwischengespeichert wird, ist ungeprüft).

Rückbau: alten Code aus der Sicherung bzw. von oben wieder eintragen.

## Test

Test am 16.12.2026 laut M. Metzler erfolgreich; Ergebnisse je Fall nicht dokumentiert.

| Nr. | Fall | Erwartung |
|---|---|---|
| 1 | Neuer Auftrag `LE`, Kunde Branche 43 (z. B. 29677), ohne Speichern | Fakturiersperre = 1 nach Eingabe der Kundennummer |
| 2 | Neuer Auftrag, Kunde anderer Branche | Fakturiersperre = 0 |
| 4 | Auftrag speichern, Sperre aufheben, speichern, neu laden | bleibt 0 |
| 5 | Kundenwechsel im Auftrag (gesperrte ↔ andere Branche) | Sperre folgt dem neuen Kunden |
| 6 | Beleg wandeln (z. B. Angebot → Auftrag) | **offen** – zeigt, ob die Sperre vom Ursprungsbeleg mitkommt |
| 7 | Neuer Auftrag `RR` | Versandart/Tour/Versandanschrift weiterhin leer (alter Block) |
| 8 | Auftrag mit Sperre 1 bis Status 4 führen | geht nicht in die Fakturierung; nach Aufheben normal |
| 9 | Importierter Auftrag (EDI/Webshop), Kunde Branche 43 | Fakturiersperre = 1 |

Kontrolle der seit dem Einbau angelegten Aufträge (ungeprüft; Join Kopf ↔ Lieferscheinkopf über `MANR, AINR`):

```sql
select k.ainr, k.adat, k.aart, k.stat, k.kdnr, a.kdstat,
       k.kzporto as sperre_kopf, l.lauf, l.stat as stat_li, l.kzporto as sperre_li
  from t081auk k
  join t056ad a
    on a.manr = k.manr and a.sart = 'K' and a.adrn = k.kdnr
  left join t082auli l
    on l.manr = k.manr and l.ainr = k.ainr
 where k.manr = 46
   and k.adat >= trunc(sysdate)
   and a.kdstat in ('22', '43', '59', '64', '69')
 order by k.ainr, l.lauf;
```

## Offene Punkte

- Auftragsarten: Der Exit gilt für **alle** (auch Gutschriften `G*`, Reparaturen `RR`, Angebote). Vom Kunden
  nicht ausdrücklich beantwortet – bei Rückmeldungen aus dem Betrieb Variante „nur bestimmte Auftragsarten“ nutzen.
- Wandeln: `LoadAuftragDefaults` wird dabei nicht aufgerufen (Kommentar Z. 23272) → Testfall 6; ob im Test
  geprüft, ist nicht festgehalten.
- Bedeutung von `KZPORTO = 4` (5 Aufträge in 12 Monaten) unbekannt; für den Exit ohne Belang.
- Die Maske SHC471U bietet weitere Exits an, die bei KBS nicht belegt sind, u. a. `AB001K.PRUEFUNG_FREIGABE`
  („Steuerung Freigabe aus dem Auftragskopf, keine Freigabe → DynContent = FALSE“). Damit ließe sich die
  Freigabe an eine Bedingung knüpfen, falls die einfache Sperre nicht reicht.
