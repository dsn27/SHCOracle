# Konzept: Lieferantenbestellungen aus einer REST-API importieren und Ware zubuchen

Stand: 2026-12-16 · Kunde/Mandant: **B. Schmitt (Schema `BS`, Betriebe MANR 30 und 70)** · Bezug: Einkauf (EK001 Bestellung, EK010 Wareneingang)

**Achtung (19.12.2026): Der Kunde hat eine Spezifikation geschickt, die Richtung und Umfang ändert – siehe
Abschnitt 10. Die Abschnitte 1 bis 9 beschreiben den Stand davor und gelten nur noch, soweit Abschnitt 10
nichts anderes sagt.**

**Status: Entwurf – Machbarkeitsprüfung am Quelltext und an den Daten abgeschlossen (Ergebnis in Abschnitt 2),
noch nichts angelegt oder ausgeführt.** Die Prüfschritte stehen in `queries/rest_bestellimport_machbarkeit.sql`,
die Einzelerkenntnisse in `schema/NOTES.md`.

## 1. Anforderung (so verstanden)

1. Ein fremdes System stellt Lieferantenbestellungen über eine REST-API bereit. SHCWare soll sie als
   Bestellungen anlegen (`T141BEK` Kopf, `T146BEP` Positionen).
2. Zu diesen Bestellungen soll die Ware zugebucht werden (Wareneingang, `T625WEK`/`T628WEPO` → `T142ZUKO`/`T147ZUG`,
   Bestand in `T075LAG`).

Offen ist vor allem, **wodurch die Zubuchung ausgelöst wird** – davon hängt der Aufwand am stärksten ab (Abschnitt 6).
Stand 16.12.2026 (M. Metzler): Auslöser noch nicht definiert, Ziel ist **„so automatisch wie möglich“**. Damit ist
die automatische Verbuchung (Stufe 2 in Abschnitt 4) das Ziel; Stufe 1 bleibt Einstieg und Rückfallweg für
Sonderfälle. Der Aufruf der Standard-Buchungsroutine (Vorbild: `SHC_LVS_IN`) wird zum wichtigsten Prüfpunkt.

**Vorgabe (M. Metzler, 16.12.2026):** Es dürfen **keine lizenzpflichtigen Module** verwendet werden. Solange nicht
geklärt ist, ob die LVS-Schnittstelle registrierpflichtig ist (Tabellen `T000MOD`/`T000SER`, verbindlich nur von
SHC bzw. aus dem Vertrag), ist Weg B gesperrt und **Weg B2** (eigenes Package auf `SHC_EK001`/`SHC_EK010`, den
Packages der ohnehin genutzten Programme EK001/EK010) der Arbeitsstand. Eigener Code darf SHC-Quelltext nicht
kopieren und keine Lizenzprüfung umgehen.

**Stand nach Prüfschritt 4 (Body `SHC_LVS_IN` gelesen):** Die LVS-Routinen rufen ihrerseits nur die
Basis-Packages der Programme EK001/EK010 auf (`SHC_EK001`, `SHC_EK001_I`, `SHC_EK010_1`, `SHC_EK010_3`,
`SHC_EK010_4`). Damit ist belegt, dass sich Bestellanlage und Wareneingangsbuchung **ohne Maske aus einem Job**
aufrufen lassen – wir brauchen die LVS-Schnittstelle nicht. Die Standardroutine `pAnlageBestellungSHC` würde
ohnehin nicht passen: Sie übergibt nur Artikel und Menge (kein Preis, kein Termin, keine Fremdnummer) und
parkt die Bestellung zur Nacharbeit. **Empfehlung: Weg B2 – eigenes Package direkt auf den Basis-Packages.**
Ein Lizenzhinweis steht weder in den Spezifikationen noch im Body von `SHC_LVS_IN`.
**Lizenztabellen BS (16.12.2026):** 25 registrierte Module (`T000SER`, alle unter Betrieb 30), darunter keines
für LVS, Einkauf oder HTTP/REST. Der Einkauf gehört damit offenbar zum Grundumfang; für die LVS-Schnittstelle hat
BS keine Registrierung – ein weiterer Grund, sie nicht zu verwenden. Die Liste der registrierpflichtigen Module
(`T000MOD`) ist leer, ob `SHC_UTL_HTTP` an ein Modul gebunden ist, klärt die Quelltextsuche (Prüfschritt 4a2).
**Lizenzprüfung im Quelltext (16.12.2026):** In `SHC_EK001%` und `SHC_EK010%` gibt es keinen Lizenzbezug. Die
Modulprüfung von SHCWare läuft beim Programmstart der Masken (`SHC_SESSION.fDoInitDefaultForm`), nicht beim Aufruf
von Packages. `SHC_UTL_HTTP` verweist an fünf Stellen auf das Modul DATAEXPORT und gibt es sich dort selbst
temporär frei; BS hat DATAEXPORT registriert. Betroffen sind nur `fPrintResponse_SqlData`, `fRequest_SqlData` und
der REST-Eingang `pRest_ReceiveData`; **`fRequest` und `fRequest_T611Wsdl` haben keinen Lizenzbezug.**
Ergebnis: Der geplante Weg (Abruf mit `fRequest_T611Wsdl`, Bestellung über `SHC_EK001`, Wareneingang über
`SHC_EK010_x`) berührt technisch kein lizenzpflichtiges Modul. Das ersetzt keine vertragliche Auskunft von SHC.
**HTTPS aus der Datenbank (16.12.2026):** Bei BS gibt es bisher nur einen nächtlichen Aufruf von SHC an
`https://apex.shcom.de`, und der scheitert seit mindestens 01.12.2026 jeden Tag mit `ORA-28759` (Oracle-Wallet
nicht lesbar). **Ausgehendes HTTPS ist also nicht eingerichtet.** Voraussetzung für Weg B/B2: Wallet mit den
Zertifikaten der Ziel-API und Netzwerkfreigabe (ACL) durch den Datenbank-Administrator bzw. SHC – oder der Weg
über den SHC-Proxy (`inEnforceShcProxy`, `T611WSDL.PROXY`/`SSL_…`) bzw. Weg C (Dienst außerhalb der Datenbank).
**Updates (M. Metzler, 16.12.2026):** Eigene Packages bleiben bei SHCWare-Updates erhalten. SHC garantiert nicht,
dass ihre Packages unverändert bleiben – das wird in Kauf genommen. Folge: nach jedem Update prüfen, ob das
eigene Package noch `VALID` ist, und einen Testlauf (eine Bestellung, ein Wareneingang) machen.

## 2. Ergebnis der Machbarkeitsprüfung (Stand 16.12.2026)

**Machbar – mit eigenem C#-Dienst und eigenem Package `HCC_REST_IMPORT`, ohne lizenzpflichtige Module.** Alles
unten ist am Quelltext und an den Daten von BS geprüft, aber **noch nichts ist ausgeführt**; der Beweis ist der
stufenweise Test (Abschnitt 8.5).

| Teil | Einschätzung | Begründung |
|---|---|---|
| REST-Abruf | **machbar** über eigenen C#-Dienst | HTTPS aus der Datenbank ist bei BS nicht eingerichtet (`ORA-28759`, `T611WSDL` leer); der Dienst läuft auf eigenem Windows-Server und meldet sich als `BS` an |
| Bestellung anlegen | **machbar** über `SHC_EK001`/`SHC_EK001_I` | So ruft SHC die Packages selbst aus einem Job auf (`SHC_LVS_IN`). Setter für alle Felder inkl. Fremdreferenz `S_REF`; Bestellart `B`; Druck nicht nötig |
| Ware zubuchen | **machbar** über `SHC_EK010_1`/`_3` | Vorgang anlegen, Mengen eintragen, `Vorgang_Buchen`. Teillieferungen möglich; für „alles sofort“ gibt es `WE_Direkt` |
| Fertige Standardfunktion | **nein** | Die LVS-Schnittstelle legt Bestellungen nur geparkt und ohne Preis/Termin an, ist bei BS nicht registriert und bräuchte trotzdem einen Adapter |
| Lizenz | **kein Hinweis** | Kein Lizenzbezug in `SHC_EK001%`, `SHC_EK010%`; `SHC_UTL_HTTP` wird nicht gebraucht. Ersetzt keine vertragliche Auskunft von SHC |

**Einschränkungen und Risiken, die bleiben:**
1. **Kein Testsystem** (weder Testdatenbank noch Testschema) → Test nur stufenweise im Echtsystem mit
   Testlieferant/Testartikel (8.5).
2. **Seriennummern-Artikel:** In Betrieb 30 tragen 36 % der Zugangspositionen der Bestellart `B` das
   Gerätekennzeichen 3 (3.508 von 9.769 in 12 Monaten, in gut der Hälfte der Bestellungen); Betrieb 70: 6 %.
   Für sie verlangt die Buchung je Stück eine Seriennummer. Liefert die API keine Seriennummern, bleibt in
   Betrieb 30 ein großer Teil der Wareneingänge Handarbeit (Frage 12). Kabel-, Chargen- und Stahlartikel
   kommen im Zugang bei BS nicht vor. Positionen mit Wareneingangssperre bleiben ebenfalls stehen.
3. **Lieferschein-Archiv in Betrieb 30:** drei Viertel der Wareneingänge tragen heute einen DMS-Barcode; die
   automatische Buchung hat ihn nur, wenn die API ihn liefert (Frage 11).
4. **Abhängigkeit von SHC-Packages:** können sich mit einem Update ändern (akzeptiert) → nach jedem Update prüfen.
5. **Fachliche Fragen an den Kunden** (Abschnitt 6) bestimmen Felder, Auslöser der Zubuchung und Fehlerbearbeitung.

Die Abschnitte 3 und 4 zeigen den Weg dorthin (frühere Zwischenstände, Wege A/B verworfen); der aktuelle
Entwurf steht in Abschnitt 4 „Weg C“ und Abschnitt 8.

## 3. Vorhandene Bausteine in SHCWare

### 3.1 HTTP/REST
- **`SHC_UTL_HTTP.fRequest`** – ausgehende HTTP-Aufrufe aus der Datenbank; jeder Aufruf wird in `T401HTTPREQ`
  protokolliert (URL, Methode, Header, Body, Statuscode, Antwort, Fehlertext).
- **`SHC_UTL_HTTP.pRest_POST_ReceiveData`** – eingehende REST-POSTs; Protokoll `T401HTTPREC` (`MAINMODULE`,
  `SUBMODULE`, Body als BLOB/CLOB, `PROCESS_STATE`). Im Schema `SHC` leer.
- **`T611WSDL`** – Konfiguration je Webservice: `BASEURL`, Benutzer/Passwort, Wallet (HTTPS), Proxy, `AUTHKEY`,
  OAuth-Felder (`TENANT_ID`, `CLIENT_ID`, `CLIENT_SECRET`, `ACCESS_TOKEN`, `ACCESS_TOKEN_EXPIRATION`).
- In der Datenbank sind außerdem ORDS und APEX installiert (Schemas `ORDS_METADATA`, `APEX_*`) – ein eigener
  REST-Eingang wäre damit technisch möglich, falls das fremde System liefern statt abgeholt werden soll.
- **`SHC_SCHEDULER_JOBS`** – SHCWare arbeitet mit Datenbank-Jobs; ein Abrufjob passt ins vorhandene Muster.

### 3.2 Bestellungen von außen
- **`T130BEVO_EXTERN`** – Bestellvorschläge eines externen Systems, verknüpft über `RECEIVEID` mit `T401HTTPREC`.
  Felder: Betrieb, Lager, Lieferant, Artikel, Menge, `AUTO` (`J` = Bestellung wird automatisch angelegt, sonst
  nach SHC322-Parameter `AUTOBESTELL`). **Das ist die Standardfunktion, die der Anforderung am nächsten kommt.**
  Grenzen laut Tabellenaufbau: kein Preis, kein Liefertermin, keine fremde Bestellnummer; das fremde System muss
  die Daten an SHCWare **senden** (kein Abruf).
- **`T646VOR`** (+ Programm EK001V) – Bestellvorschläge, aus denen SHCWare Bestellungen automatisch aufbaut
  (mit Preis, Bestellart, Termin). Interne Arbeitstabelle; direktes Befüllen nur nach Rücksprache mit SHC.
- **`T623KOPF`/`T624POS` + Package `SHC027`** – die allgemeine Belegimport-Schnittstelle, im Schema `SHC` stark
  genutzt (31.454 Köpfe). Sie baut **Verkaufsaufträge**; Bestellungen entstehen dort nur als Folge
  (`T623PROT.FEHLERSART = 'B'`). Für einen Bestellimport nicht direkt nutzbar, aber Vorbild für Aufbau und
  Fehlerprotokoll.
- **User-Exit `SHC_EK001.SAVEKOPF`** mit Zugriff auf `shc_ek001.row_t141bek` – belegt, dass die Bestellerfassung
  wie die Auftragserfassung als PL/SQL-Package mit Zeilenvariablen gebaut ist. Der Quelltext von `SHC_AB001` ist
  lesbar (nicht verschlüsselt); für `SHC_EK001` ist das noch zu prüfen.

### 3.3 Wareneingang
- Ablauf im Standard: Vorgang `T625WEK` (`STATUS` 1 = Positionen zugeordnet, noch nicht verbucht; 2 = verbucht) →
  Bestellzuordnung `T626BENR` → Lieferschein `T627LSNR` → Positionen `T628WEPO` (`LMENGE` = Buchungsmenge).
  Beim Verbuchen entstehen `T142ZUKO` (Lieferscheinkopf) und `T147ZUG` (Zugang), `T146BEP` wird fortgeschrieben
  (`LIME`, `RUME`, `STAT`), dazu Bestand, Durchschnittspreis, Statistik `T096STAT`, Rückstandszuteilung `T631RZ`.
- **Lieferavis (EDI DESADV):** `T628LAK`/`T628LAP` mit `WE_VORGANG` → `T625WEK`; Import über Package
  `SHC_EDIFACT` (Job `SHC_EDIFACT.Import`, Steuerung `T680IMP` mit Dateipfad je EDI-Art). Dateibasiert.
- **MDE-Wareneingang:** Zwischentabelle `T628ZWEPO` (gleicher Aufbau wie `T628WEPO`), Dateiimport
  `T680MDES`/`T680MDEP`, Differenzen `T628WEMDE_DIFFERENZEN`.
- **„WE direkt“:** Bestellart-Schalter `T015BART.PA30`, dazu `T141BEK_ZUSI.LSNR` („Lieferscheinnummer für
  Wareneingang-Direkt“) und `T625WEK.VORVORGANG` („automatische Bildung WE nach Buchung“). Bestellung und
  Zubuchung in einem Zug – passend, falls die Ware beim Import schon da ist.
- **Allgemeine LVS-Schnittstelle** (`T620LVS_KOPF`, `T620LVS_WEBREQUESTS`, `T620LVS_PARAMETER`): Aufgaben wie
  „Wareneingang“ in beide Richtungen, auch per Webrequest. Im Schema `SHC` leer, vermutlich eigenes Modul.
- Bekannte Packages: `SHC_EK010_3` (u.a. Exit `FUELL_T147ZUG`, Konstante `DIAS/VERFNEGA`), `SHC_EK010_6`,
  `EK010_4` (Rückstandszuteilung).

### 3.4 Auf der Datenbank bestätigt (16.12.2026, Schema `BS`)
- Alle genannten Packages sind vorhanden und gültig: `SHC_UTL_HTTP`, `SHC_EK001` (mit `_I`, `_L`), `SHC_EK001V`,
  `SHC_EK010` (mit `_1` … `_10`), `SHC_EDIFACT`, `SHC027`.
- Die **LVS-Schnittstelle ist vollständig installiert** (`SHC_LVS_IN`, `SHC_LVS_OUT`, `SHC_LVS_AUFGABEN` und
  Adapter für neun Lagersysteme). Damit gibt es im Standard schon Code, der Wareneingänge aus Meldungen eines
  fremden Systems verbucht – als Vorbild oder direkt nutzbar (Lizenz/Einrichtung mit SHC klären).
- Es gibt „User-Hooks“ (`UH_…`, z.B. `UH_T141BEK_LVS_001`, `UH_SHC_EK010_3_001`) als zweiten Erweiterungsweg
  neben den User-Exits.
- `SHC043` (LogiCAL-Import) gibt es in diesem Schema nicht; als Vorbild bleibt `SHC027`.
- Prüfschritt 3 (Spezifikationen gelesen):
  - `SHC_UTL_HTTP.fRequest_T611Wsdl(Mandant, Satzart, …)` ruft eine URL mit den Zugangsdaten aus `T611WSDL` auf;
    Methoden GET/POST/PUT/PATCH/DELETE, eigene Header, Antwort als CLOB, Protokoll in `T401HTTPREQ`.
  - **`SHC_LVS_IN.pAnlageBestellungSHC`**: „Das LVS erstellt in der SHCWare Bestellungen (pro Lieferant eine)“,
    Stand 10.03.2026. Angelegt wird die Aufgabe über `SHC_LVS_AUFGABEN.fAnlageBestellungSHC`.
  - **`SHC_LVS_IN.Wareneingang`**: „Das LVS meldet/bestätigt einen Wareneingang … In den WE-Vorgang werden die
    gemeldeten Mengen eingetragen und dann eine Buchung ausgelöst.“ Aufgabe über
    `SHC_LVS_AUFGABEN.WareneingangRueckmeldung`; dazu `WareneingangOnDemand` und `WareneingangUngeplant`.
  - Übergabeformat: eine Zeile `T620LVS_KOPF` plus Positionen `T620LVS_POSITION` (Bestellnummer/-position, Artikel,
    Lieferanten-Artikelnummer, EAN, Ist-Menge, Lieferschein, Lieferant, Charge, Seriennummer).
- Prüfschritt 2: Der **Quelltext aller neun geprüften Packages ist lesbar** (nicht verschlüsselt), darunter
  `SHC_EK001`, `SHC_EK010`, `SHC_LVS_IN`, `SHC_UTL_HTTP`. Der Aufruf für „Bestellung anlegen“ und „Wareneingang
  verbuchen“ lässt sich also aus dem Code herleiten.

## 4. Lösungswege

### Weg A – Standardfunktion von SHC (zuerst klären)
Anfrage an SHC: Gibt es ein Modul für den Import von Bestellungen über REST (Umfeld `T130BEVO_EXTERN`,
`SHC_UTL_HTTP.pRest_POST_ReceiveData`) und für Wareneingänge von außen (LVS-Schnittstelle, DESADV-Import)?
Vorteil: releasefest, Wartung bei SHC. Nachteil: Lizenz/Kosten, passt nur, wenn das fremde System das
SHC-Format bedienen kann.

### Weg B – Eigener Adapter auf der LVS-Schnittstelle (bevorzugt seit Prüfschritt 3)
Die REST-API wird wie ein weiteres „Lagersystem“ angebunden: Unser Package ruft die API ab
(`SHC_UTL_HTTP.fRequest_T611Wsdl`), zerlegt das JSON und legt je Bestellung bzw. je Wareneingang eine **Aufgabe**
an (`SHC_LVS_AUFGABEN.fAnlageBestellungSHC`, `…WareneingangRueckmeldung`). Anlegen und Buchen übernimmt der
Standard (`SHC_LVS_IN`), inklusive Status und Fehlertext je Aufgabe in `T620LVS_KOPF`. Die Schritte 2–3 unten
(Zwischentabellen, Prüfen/Zuordnen) bleiben, Schritt 4–5 entfallen zugunsten der Standardroutinen.
Zu klären: Ist die LVS-Schnittstelle bei BS eingerichtet bzw. lizenziert (`T620LVS_PARAMETER`)? Passt
`pAnlageBestellungSHC` für normale Bestellungen (Kommentar nennt Retouren als Beispiel; Bestellart, Preise)?
Trägt SHC einen fremden Adapter mit?

### Weg B2 – Eigene Lösung ohne LVS-Schnittstelle (**empfohlen**)
Aufrufmuster aus dem SHC-Code (Details in `schema/NOTES.md`, Abschnitt „Schnittstellen-Bausteine“):
- Sitzung setzen: `SHC_Session.set_Sac`, `SHC_Session.set_betr`.
- Bestellung: `shc_ek001.ResetBestellung` → `InitBestellung` (Betrieb, Lager, Lieferant, Bestellart) → je Position
  `InitPosition` (Artikel), Werte über `SHC_EK001_I.Set_T146BEP_…` (Menge, Preis), `SavePosition` →
  `AbschlussBestellung`. Jeder Schritt meldet 0 = in Ordnung.
- Wareneingang: Vorgang und Lieferschein über `SHC_EK010_1` anlegen, Positionen mit
  `SHC_EK010_3.Fill_T628Wepo(Vorgang, Bestellnummer)` aus der Bestellung holen, Mengen mit
  `Teilmenge_Eintragen` setzen, buchen mit `SHC_EK010_3.Vorgang_Buchen(Vorgang, 'ORZ')` (leere Rückgabe = gebucht,
  sonst Fehlertext), danach Rückstandszuteilung über `SHC_EK010_4.Zuteilung`.
Der eigene Code übernimmt nur diese Aufruffolge der öffentlichen Routinen, keinen SHC-Quelltext.

```
 REST-API ──(1) Abrufjob──▶ Rohdaten ──(2) Zerlegen──▶ Zwischentabellen ──(3) Prüfen/Zuordnen
                                                                │
                      (6) Rückmeldung an API ◀── Status ◀── (4) Bestellung über SHC_EK001
                                                                │
                                                        (5) Wareneingangsvorgang → EK010
```

1. **Abruf:** Datenbank-Job (z.B. alle 15 Minuten) ruft über `SHC_UTL_HTTP.fRequest` die neuen/geänderten
   Bestellungen ab. Zugangsdaten in `T611WSDL`, Protokoll automatisch in `T401HTTPREQ`.
2. **Zerlegen:** JSON mit `JSON_TABLE` in eigene Zwischentabellen schreiben (Kopf, Position, Wareneingang,
   Protokoll; eigener Namensraum, mit SHC abstimmen). Schlüssel = Bestell-ID des fremden Systems → jeder Satz
   wird nur einmal verarbeitet, ein zweiter Abruf erzeugt keine doppelte Bestellung.
3. **Prüfen/Zuordnen:** Lieferant → `T056AD` (`SART = 'L'`, `ADRN = KRNR`); Artikel → `T051ART` über Artikelnummer,
   Lieferanten-Artikelnummer (`ARLI`) oder EAN; Lager; Mengen- und Preiseinheit (`TXMEEK`, `PREIEK`, `UMRFAK`);
   Liefertermin. Fehlerhafte Sätze bleiben mit Fehlertext stehen und laufen nach Korrektur erneut.
4. **Bestellung anlegen:** über die Routinen von `SHC_EK001` (Kopf initialisieren, Positionen speichern,
   abschließen), damit Nummernkreis, Preisfindung, Bestellbestand im Lagerstamm (`T075LAG.BEME`), Rückstände und
   Zusatztabellen (`T141BEK_ZUSI`, `T146BEP_ZUSI`, `T149KTXT`) wie bei einer Handerfassung entstehen.
   Eigene **Bestellart** für diese Importe (ohne Druck/Versand an den Lieferanten, `T015BART.PA01`), fremde
   Bestellnummer in ein Kopffeld für Suche und Dublettenprüfung.
5. **Wareneingang:** je nach Auslöser (Abschnitt 6):
   - *Stufe 1:* Vorgang mit Lieferschein und Mengen vorbereiten (`STATUS = 1`), Benutzer prüft und verbucht in
     EK010 – geringes Risiko, sofort nutzbar.
   - *Stufe 2:* automatische Verbuchung über die Standardroutine, sobald deren Aufruf aus dem Quelltext geklärt
     und im Testsystem bewiesen ist. Artikel mit Charge, Seriennummer, Kabeltrommel oder Stahl-Längen bleiben
     in Stufe 1.
   - *Alternative:* Bestellart mit „WE direkt“, wenn Bestellung und Zugang zeitgleich kommen.
6. **Rückmeldung/Überwachung:** Status je Satz (neu, geprüft, Bestellung angelegt, Wareneingang gebildet, gebucht,
   Fehler), Fehlerliste als Abfrage oder Mail an den Einkauf, optional Rückmeldung der SHCWare-Bestellnummer an
   die API.

### Weg C – Eigener C#-Dienst + eigenes PL/SQL-Package (**Arbeitsstand seit 16.12.2026**)
Vorschlag M. Metzler, nachdem sich zeigte, dass HTTPS aus der Datenbank bei BS nicht eingerichtet ist (Wallet-Fehler
`ORA-28759`, `T611WSDL` leer). Der Dienst übernimmt alles, was mit der Außenwelt zu tun hat; die Fachlogik bleibt
im Package, weil sie die SHC-Packages aufruft.

| Aufgabe | C#-Dienst | PL/SQL-Package (eigen) |
|---|---|---|
| Zeitsteuerung (z.B. alle 15 Minuten) | ja | – |
| REST-Abruf, Anmeldung (API-Key/OAuth), Seitenweise-Abruf, Wiederholung bei Fehlern | ja | – |
| JSON zerlegen, in Zwischentabellen schreiben (Rohdaten + Felder), Dubletten über Fremd-ID verhindern | ja | – |
| Lieferant/Artikel/Lager zuordnen und prüfen | – | ja |
| Bestellung anlegen (`SHC_EK001`, `SHC_EK001_I`) | – | ja |
| Wareneingang bilden und buchen (`SHC_EK010_1/_3/_4`) | – | ja |
| Status/Fehlertext je Satz | liest | schreibt |
| Rückmeldung an die API (Bestellnummer, gebucht) | ja | – |
| Fehlerbenachrichtigung (Mail), Protokoll | ja | – |

Regeln für die Schnittstelle Dienst ↔ Datenbank:
- Der Dienst ruft **eine grobe Prozedur je Vorgang** auf („verarbeite Bestellung X“, „verarbeite Wareneingang Y“),
  nicht die einzelnen Schritte. `SHC_EK001` hält seinen Zustand in Package-Variablen der Datenbanksitzung; die
  ganze Aufruffolge muss in einem Aufruf laufen.
- Jede Prozedur setzt die Sitzung selbst (`SHC_Session.set_Sac`/`set_betr`) und beginnt mit
  `shc_ek001.ResetBestellung` – bei wiederverwendeten Verbindungen (Connection-Pool) steht sonst alter Zustand im
  Package.
- Der SHC-Code schreibt zwischendurch fest (`COMMIT` z.B. nach `Fill_T628Wepo`). Der Dienst kann deshalb keine
  eigene Transaktion um alles legen; Wiederanlauf läuft über den Status je Satz (neu → Bestellung angelegt →
  Wareneingang gebildet → gebucht / Fehler).
- Der Dienst schreibt nie selbst in SHCWare-Tabellen, nur in die eigenen Zwischentabellen.

Vorteile: kein Oracle-Wallet, keine Netzwerkfreigabe der Datenbank, `SHC_UTL_HTTP` wird nicht gebraucht (Lizenzfrage
für den Abruf entfällt ganz), Anmeldung und JSON sind in C# einfacher, die Oracle-Version spielt dafür keine Rolle.
Preis: ein weiteres Programm, das auf einem Server mit Internet- und Datenbankzugang laufen, überwacht und
aktualisiert werden muss; Zugangsdaten für API und Datenbank liegen in dessen Konfiguration.

**Betrieb des Dienstes (M. Metzler, 16.12.2026):** Der Dienst läuft auf einem **eigenen Windows-Server** (nicht auf
dem Datenbankserver) und meldet sich als Datenbankbenutzer **`BS`** an. Folgen:
- Als Schema-Eigentümer braucht der Dienst weder Synonyme noch Rechte; das eigene Package und die Zwischentabellen
  liegen im Schema `BS`, alle SHC-Packages sind ohne Präfix erreichbar.
- `BS` darf alles im Schema. Das Kennwort liegt damit auf einem zweiten Server → verschlüsselt ablegen (Windows
  DPAPI bzw. geschützter Konfigurationsabschnitt, Dienstkonto mit Mindestrechten), nicht im Quelltext/Repo.
  Spätere Härtung möglich: eigener Datenbankbenutzer nur mit `EXECUTE` auf das eigene Package und Rechten auf die
  Zwischentabellen (das Package läuft mit den Rechten von `BS`).
- Verbindung: Oracle-Treiber für .NET ohne Client-Installation (ODP.NET Managed), Freischaltung vom Dienst-Server
  zum Listener der Datenbank (üblich Port 1521) und ins Internet zur API.
- SHCWare kennt den Benutzer über den **Sachbearbeiter** (`SHC_Session.set_Sac`), nicht über den Datenbankbenutzer →
  eigener Sachbearbeiter für die Schnittstelle (z.B. „REST“) in `T007SAC`, damit importierte Bestellungen und
  Buchungen erkennbar sind.

**Was sich an der Bestellung setzen lässt (Spezifikationen `SHC_EK001`/`SHC_EK001_I`, 16.12.2026):**
`SHC_EK001_I` hat für praktisch jedes Feld von Bestellkopf und -position einen Setter. Für den Import reicht das:

| Angabe aus der API | Feld in SHCWare | Bemerkung |
|---|---|---|
| Bestell-ID des fremden Systems | `T141BEK_ZUSI.S_REF` (20 Z.), Art in `S_ART` (10 Z.) | laut Kommentar für Schnittstellen gedacht; Wirkung von `S_ART` auf LVS-Hooks noch prüfen. Ausweich: `ANGNR` (55 Z.) oder `BANG` (60 Z.) |
| Positions-ID | `T146BEP_ZUSI.S_REF` | |
| Lieferant, Bestellart, Lager | Parameter von `InitBestellung` | Bestellart leer = Standard-Bestellart |
| Artikel | Parameter von `InitPosition` | Zuordnung vorher im eigenen Package (eigene Nr., `ARLI`, EAN) |
| Menge | `T146BEP.BEME` | Verpackungseinheit: `pruef_vpe` |
| Preis | `BREKP` (Brutto-EK) + `PRKZ` (`M` manuell / `S` Sonder-Netto), ggf. `EINPR`, `REPPR`, `PREIEK` | Zusammenspiel mit der Preisfindung im Body prüfen |
| Liefertermin | `T141BEK.LTER`, `T146BEP.LTER` (`VARCHAR2(6)`) | Format über `CONVERT_LTER`/`LTER` |
| Bestelldatum, Bestellweg | `BDAT`, `KZBW` | |
| Auftragsbestätigung | `ABNR`, `ABDAT` (Kopf und Position) | |

Vorabprüfungen gibt es als eigene Funktionen (`Pruef_Lieferant`, `Pruef_Bart`, `Pruef_artikel`, `CheckBart`,
`pruef_bestellsperre`), Fehlertexte über `GetErrorMessage`. Die Setter erwarten eine Variable (`in out`).
Für Ausdruck/Versand gibt es `VerarbeiteAusgabe` – wird nicht gebraucht, wenn die Bestellung schon beim
Lieferanten ist (Frage 4); dann Bestellart ohne Druck wählen.

**Bestellart für den Import (Prüfschritt 8, 16.12.2026):** BS hat in beiden Betrieben dieselben sechs Bestellarten
(`B`, `BI`, `BR`, `BS`, `BW`, `RT`); normale Lagerbestellungen laufen über `B` (3.489 in Betrieb 30, 439 in
Betrieb 70 in 12 Monaten). **Keine Bestellart ist „ohne Druck“** eingestellt. Vorschlag: eigene Bestellart für
die Schnittstelle als Kopie von `B` (Kürzel mit dem Kunden abstimmen), bei schon versandten Bestellungen mit
`PA01 = 1` (ohne Druck). Vorteile: importierte Bestellungen sind erkennbar und getrennt auswertbar, der Druck lässt
sich abschalten, ohne `B` anzufassen. Zu prüfen: Auswertungen/Listen, die fest auf `BART = 'B'` filtern;
Zulassung der Bestellart je Sachbearbeiter/Lager/Lieferant (`CheckBart`); ob der Wareneingang eine gedruckte
Bestellung (`STAT = 5`) voraussetzt (Prüfschritt 8b).

**Ergebnis Prüfschritt 8b (16.12.2026):** Der Wareneingang setzt **keine gedruckte Bestellung** voraus – in
Betrieb 30 stehen 1.163 Bestellungen der Art `B` auf „erfasst“ (`STAT = 2`), 1.148 davon haben einen Zugang.
Damit ist eine eigene Bestellart nicht nötig, um den Druck zu vermeiden: Die Schnittstelle legt die Bestellung
mit `B` an und druckt einfach nicht. **Empfehlung jetzt: Bestellart `B` verwenden**; erkennbar bleiben die
importierten Bestellungen über den eigenen Sachbearbeiter und `T141BEK_ZUSI.S_REF`. Eine eigene Bestellart nur,
wenn der Kunde die importierten Bestellungen in Listen getrennt sehen will.

### Nicht empfohlen
Direktes `INSERT` in `T141BEK`/`T146BEP` (108 bzw. 83 Spalten, viele Folgetabellen) und erst recht in
`T147ZUG`/`T075LAG`. Bestellbestand, Rückstände, Durchschnittspreis und Rechnungsprüfung hängen daran; Fehler
fallen erst spät auf (siehe Rückstands-Analyse KBS, `BEME` im Lagerstamm).

## 5. Risiken und Sonderfälle

- **Aufruf der Standard-Packages außerhalb der Maske:** `SHC_EK001` braucht einen Sitzungskontext (Betrieb,
  Sachbearbeiter – `shc_session.get_betr`, `shc_current_sac`). Wie ein Job den setzt, ist aus `SHC027`/`SHC043`
  abzulesen. Entscheidender Prüfpunkt.
- **Releasewechsel:** Eigener Code hängt an Package-Schnittstellen von SHC, die sich ohne Zusage ändern können
  (akzeptiert) → nach jedem SHCWare-Update Status des eigenen Packages prüfen und Testlauf.
- **Artikel mit Sonderlogik:** Charge, Seriennummer (`GEKZ`), Kabel/Stahl (`KATR`, Längen), Pakete/Stücklisten
  (`KZSL`), Sammelartikel.
- **Preise:** Preis aus der API (manueller Preis) oder SHCWare-Preisfindung? Wirkt auf Durchschnittspreis und
  Rechnungsprüfung (`T142ZUKO.RENR`).
- **Teil-, Über- und Unterlieferung**, Storno und nachträgliche Änderung einer schon importierten Bestellung.
- **Auftragsbezug:** Bestellungen mit `AINR`/`APOS` lösen Rückstandszuteilung aus.
- **Mandanten:** Artikelstamm liegt unter `T070BETR.BETART` (bei BS für 30 und 70 unter 30).
- **Technik:** Netzwerkfreigabe (ACL) und Wallet für HTTPS, Oracle-Version für JSON-Funktionen.
- **Keine Testdatenbank bei BS** (Stand 16.12.2026): Der Prototyp braucht entweder eine Schemakopie oder einen
  stufenweisen Test im Echtsystem mit Testlieferant/Testartikel – siehe Abschnitt 8.5.
- **Zugangsdaten** der API gehören in `T611WSDL` bzw. einen Wallet, nicht in Quelltext oder Repo.

## 6. Offene Fragen an den Kunden

1. Welcher Betrieb (30, 70 oder beide) und welches Lager? (Artikelstamm beider Betriebe liegt unter 30.)
2. Welches System steckt hinter der API? Gibt es eine Beschreibung (OpenAPI/Swagger) und einen Testzugang?
3. Holt SHCWare ab, oder kann das fremde System senden? Anmeldung (API-Key, Basic, OAuth)?
4. Was genau ist eine „Lieferantenbestellung“ dort: eine Bestellung, die dort erfasst und schon an den
   Lieferanten gegangen ist? Soll SHCWare sie noch drucken/versenden?
5. **Auslöser der Zubuchung:** eigene Meldung der API (Lieferschein/Wareneingang), sofort beim Import, oder
   Mitarbeiter im Wareneingang?
6. Zuordnung: Welche Artikelnummer liefert die API (eigene, Lieferanten-Nr., EAN)? Welche Lieferantennummer?
7. Preise, Mengeneinheiten, Liefertermin aus der API oder aus SHCWare?
8. Mengengerüst (Bestellungen/Positionen pro Tag), gewünschte Aktualität.
9. Änderungen und Stornos: kommen sie über die API, und was soll in SHCWare passieren?
10. Wer bearbeitet Fehlerfälle (unbekannter Artikel/Lieferant)?
11. **Lieferschein-Archiv (Betrieb 30):** Im Wareneingang ist dort ein DMS-Code (Barcode, Format
    `[BSM-]9999[-]99999999`) Pflicht. Liefert die API einen solchen Code, wird der Lieferschein weiter von Hand
    gescannt und nachträglich zugeordnet, oder darf die automatische Zubuchung ohne Archivbezug laufen?
12. **Seriennummern:** Gut ein Drittel der Wareneingangspositionen in Betrieb 30 sind Geräte, für die SHCWare je
    Stück eine Seriennummer verlangt. Liefert die API die Seriennummern mit der Liefermeldung? Wenn nicht: Sollen
    solche Positionen von Hand gebucht werden, oder nur der Rest der Lieferung automatisch?

## 7. Nächste Schritte

1. Mandant festlegen, Prüfabfragen aus `queries/rest_bestellimport_machbarkeit.sql` der Reihe nach ausführen
   (vorhandene Packages, Quelltext lesbar, HTTP-Nutzung, Oracle-Version, Bestellarten).
2. Parallel Anfrage an SHC (Weg A) und Fragen aus Abschnitt 6 an den Kunden.
3. Aus dem Quelltext den Aufruf für „Bestellung anlegen“ und „Wareneingang verbuchen“ herleiten.
4. Entscheidung Weg A/B/C, Aufwandsschätzung, dann Prototyp im Testsystem: eine Bestellung, ein Wareneingang.
5. Stand 16.12.2026: Schritte 1 und 3 erledigt, Weg C gewählt. Offen: Bestellarten (`T015BART`), Sachbearbeiter
   der Schnittstelle, Verhalten einzelner Setter (Body `SHC_EK001_I`), Signaturen `SHC_EK010_1`/`_3`, dann Entwurf
   Zwischentabellen + Package-Schnittstelle.

## 8. Entwurf: Zwischentabellen und Package-Schnittstelle (16.12.2026)

**Entwurf – nichts davon ist angelegt oder ausgeführt.** Eigene Tabellen und Packages beginnen mit **`HCC_`**
(Vorgabe M. Metzler, 16.12.2026); alle Namen bleiben unter 30 Zeichen. Felder richten sich nach der API
(Abschnitt 6, Fragen 2, 6, 7). Anlage nur auf ausdrücklichen Wunsch.

### 8.1 Zwischentabellen (Schema `BS`, gehören nicht zu SHCWare)

| Tabelle | Inhalt | Wichtige Spalten |
|---|---|---|
| `HCC_REST_PARAMETER` | Einstellungen je Betrieb | `MANR`, `LANR` (Standardlager), `SAC` (Sachbearbeiter der Schnittstelle), `BART` (Bestellart, Vorgabe `B`), `AKTIV` |
| `HCC_REST_BESTELLUNG` | eine Zeile je Bestellung der API | `ID` (PK, Sequenz), `QUELLE_ID` (ID der API, **eindeutig**), `MANR`, `LANR`, `LIEFERANT_EXTERN`, `KRNR`, `BESTELLDATUM`, `LIEFERTERMIN`, `ROHDATEN` (CLOB, JSON wie empfangen), `STATUS`, `FEHLERTEXT`, `BENR`, `ANGELEGT_AM`, `VERARBEITET_AM`, `VERSUCHE`, `RUECKMELDUNG_AM` |
| `HCC_REST_BESTELLPOS` | Positionen dazu | `ID`, `BESTELLUNG_ID` (FK), `QUELLE_POS_ID`, `ARTIKEL_EXTERN`, `ARNR`, `MENGE`, `MENGENEINHEIT`, `PREIS`, `PREISEINHEIT`, `LIEFERTERMIN`, `PONR`, `FEHLERTEXT` |
| `HCC_REST_WARENEINGANG` | eine Zeile je gemeldeter Lieferung | `ID`, `QUELLE_ID` (**eindeutig**), `BESTELLUNG_ID` (FK), `LSNR`, `LSDAT`, `DMSCODE`, `ROHDATEN`, `STATUS`, `FEHLERTEXT`, `VORGANG` (`T625WEK`), Zeitstempel wie oben |
| `HCC_REST_WARENEINGANGPOS` | gelieferte Mengen | `ID`, `WARENEINGANG_ID` (FK), `BESTELLPOS_ID` (FK), `MENGE`, `WEPONR`, `FEHLERTEXT` |
| `HCC_REST_WE_SERIENNR` | Seriennummern je gelieferter Position (nur Geräte) | `WARENEINGANGPOS_ID` (FK), `SERNR` (40 Z.) |

`STATUS` in beiden Kopftabellen: `0` neu · `1` in Arbeit · `2` erledigt · `9` Fehler (Nacharbeit nötig). Die
Rückmeldung an die API hat ein eigenes Datum (`RUECKMELDUNG_AM`), damit „in SHCWare erledigt“ und „der API
gemeldet“ getrennt wiederholbar sind.

### 8.2 Package `HCC_REST_IMPORT` – was der Dienst aufruft

```sql
-- Entwurf der Spezifikation, nicht ausgeführt
procedure bestellung_pruefen      (in_id in number, out_status out number, out_meldung out varchar2);
procedure bestellung_verarbeiten  (in_id in number, out_status out number, out_benr    out number, out_meldung out varchar2);
procedure wareneingang_verarbeiten(in_id in number, out_status out number, out_vorgang out number, out_meldung out varchar2);
function  version return varchar2;
```

`in_id` ist die `ID` der Zwischentabelle. `out_status` entspricht dem neuen `STATUS` der Zeile, `out_meldung`
dem Fehlertext. `bestellung_pruefen` ordnet nur zu und prüft (Probelauf), legt nichts an.

**`bestellung_verarbeiten` – Ablauf:**
1. Zeile lesen; nur `STATUS` 0 oder 9 annehmen. Ist `BENR` schon gefüllt → nichts anlegen, `STATUS = 2`.
2. Wiederanlauf-Schutz: Gibt es schon eine Bestellung mit `T141BEK_ZUSI.S_REF = <ID>`? Dann deren `BENR`
   übernehmen statt neu anzulegen (der SHC-Code schreibt zwischendurch fest; bricht der Lauf danach ab, darf
   keine zweite Bestellung entstehen).
3. `STATUS = 1`, `VERSUCHE + 1`, festschreiben.
4. Zuordnen und prüfen: Betrieb/Lager aus `HCC_REST_PARAMETER`, Lieferant (`T056AD`, `SART = 'L'`), Artikel je
   Position (Artikelstamm unter `shc_util.Get_BetArt`), Vorabprüfungen `Pruef_Lieferant`, `Pruef_Bart`,
   `pruef_bestellsperre`. Fehler → alle Meldungen sammeln, `STATUS = 9`, Ende – **bevor** etwas angelegt ist.
5. Sitzung setzen (`SHC_Session.set_Sac`, `set_betr`, `set_lanr`), `shc_ek001.ResetBestellung`.
6. `InitBestellung` → `BENR` holen → Kopf-Felder setzen (`S_REF`, Liefertermin, Bestelldatum) → `SaveKopf`.
7. Je Position: `InitPosition`, Setter (`BEME`, ggf. Preis und Termin, `S_REF`), `SavePosition`; `PONR` in die
   Zwischentabelle.
8. `AbschlussBestellung`; `BENR`, `STATUS = 2`, `VERARBEITET_AM` schreiben, festschreiben.
9. Fehler ab Schritt 6: `ResetPosition`/`ResetBestellung`, Meldung über `GetErrorMessage`, `STATUS = 9`. Eine
   halb angelegte Bestellung bleibt stehen (Status „in Erfassung“) und wird im Fehlertext genannt – nicht
   automatisch löschen.

**`wareneingang_verarbeiten` – Ablauf:**
1. Zeile lesen, zugehörige Bestellung muss `STATUS = 2` und eine `BENR` haben. Ist `VORGANG` schon gefüllt und
   verbucht (`T625WEK.STATUS = 2`) → `STATUS = 2`, Ende.
2. `STATUS = 1`, festschreiben. Sitzung setzen.
3. WE-Vorgang anlegen (`SHC_EK010_1`: `T625WEK`, `T626BENR`, `T627LSNR` mit Lieferscheinnummer und -datum),
   Positionen über `SHC_EK010_3.Fill_T628Wepo(<Vorgang>, <BENR>)`. `VORGANG` sofort in die Zwischentabelle.
4. Je gemeldeter Position die WE-Position suchen (`T628WEPO.BPONR` = `PONR` der Bestellposition) und
   `Teilmenge_Eintragen`. Mehr geliefert als offen → Fehler statt Buchung (Regel mit dem Kunden klären).
   Bei Geräten (`T628WEPO.GEKZ = 3`) die gemeldeten Seriennummern in `T628SN` eintragen (so macht es
   `SHC_LVS_IN`); Anzahl muss der Menge entsprechen, sonst Position mit Fehlertext auslassen.
   Nach jedem Aufruf `T628WEPO.TEILMENGE` nachlesen – die Funktion gibt auch bei einem internen Fehler `0` zurück.
5. `Vorgang_Buchen(<Vorgang>, <Modus>)` in einem eigenen Block mit Fehlerbehandlung: Rückgabe leer = gebucht;
   Fehlertext oder Exception → `ROLLBACK`, eingetragene Teilmengen zurücksetzen, `STATUS = 9`. Die Prüfung
   `Pruefen_ob_gebucht_werden_kann` ruft `Vorgang_Buchen` selbst auf – nicht zusätzlich aufrufen.
6. Modus: leer = mit Rückstandszuteilung wie in der Maske, `'ORZ'` = ohne (dann Zuteilung getrennt wie in
   `SHC_LVS_IN` über `SHC_EK010_4.Zuteilung`). Entscheidung mit dem Kunden; `STATUS = 2`.

**Erkenntnisse aus dem Body `SHC_EK010_3` (16.12.2026), die in den Entwurf eingehen:**
- Eine zweite Lieferung zur selben Bestellung kann auf denselben Vorgang gebucht werden (Teilverbuchung) oder
  einen neuen Vorgang bekommen. Wegen der 5-Tage-Löschung und der klareren Zuordnung: **je gemeldeter Lieferung
  ein neuer Vorgang**.
- Abgelehnt wird die Buchung u.a. bei fehlenden Seriennummern, Chargen, Kabel-/Stahllängen, aktiver
  Wareneingangssperre der Bestellposition und wenn der Bestand negativ würde. Solche Artikel bleiben mit
  Fehlertext stehen und müssen von Hand in EK010 gebucht werden – für die erste Ausbaustufe so vorsehen.
- `WE_Direkt(<Betrieb>, <Lager>, <Bestellnummer>)` bucht die **ganze** Bestellung mit der offenen Menge in einem
  Aufruf (Lieferschein aus `T141BEK_ZUSI.LSNR/LSDAT`). Passt nur, wenn der Kunde „sofort beim Import alles
  zubuchen“ will (Frage 5); Teillieferungen gehen damit nicht. Das Ergebnis kommt nur über Sitzungsparameter
  zurück (`FEHLER_WE_DIREKT`, `VORGANG_WE_DIREKT`).
- `WE_Direkt` nimmt ersatzweise `T141BEK.ANGNR` als Lieferscheinnummer → `ANGNR` **nicht** als Ablage der
  API-Bestell-ID verwenden; bei `S_REF` bleiben.
- Funktionskonstanten bei BS (Prüfschritt 11, 16.12.2026): Keine der ablaufsteuernden Konstanten
  (`POS_AKTIVIEREN`, `STATUSE`, `AUTORZ`, `BUCHEN_OHNE_CHARGE`, `VERFNEGA`, `WENORUME` …) ist gesetzt → es gilt
  der Programmstandard, keine Sonderlogik zu beachten.
- **DMS-Zwang in Betrieb 30** (`DMS_ZWANG` = `[BSM-]9999[-]99999999`): In der Maske muss beim Wareneingang ein
  Barcode für das Lieferschein-Archiv eingegeben werden. Die Buchungsroutine selbst prüft das nicht – das Package
  kann also ohne Code buchen, der Lieferschein hat dann aber keinen Archivbezug. Mit Code
  (`SHC_Ek010_1.Set_T627Lsnr_DMSCode`) schreibt SHCWare die Verschlagwortung wie gewohnt. Fachliche Entscheidung
  des Kunden (Frage 11); Feld `DMSCODE` in `HCC_REST_WARENEINGANG` vorsehen.
  Heute (Prüfschritt 12, 12 Monate): Betrieb 30 hat 5.818 verbuchte Lieferscheine, 4.420 davon mit DMS-Code
  (76 %, fast alle mit Präfix `BSM-`); Betrieb 70 hat 548, keiner mit Code. Buchungen ohne Code kommen in
  Betrieb 30 also schon vor (ein Viertel), sind aber nicht die Regel.

Der Vorgang wird erst angelegt, wenn die Lieferung gemeldet ist: Unverbuchte Vorgänge löscht SHCWare nach
5 Tagen (`SYS_Reorg`, laut Spaltenkommentar `T625WEK.STATUS`).

### 8.3 Ablauf im Dienst (je Lauf)
1. Neue/geänderte Bestellungen von der API holen, je Bestellung eine Zeile + Positionen einfügen (Dublette über
   `QUELLE_ID` → überspringen), festschreiben.
2. Für jede Zeile mit `STATUS = 0`: `bestellung_verarbeiten` aufrufen, Ergebnis protokollieren.
3. Gemeldete Lieferungen genauso: einfügen, `wareneingang_verarbeiten`.
4. Erledigte Zeilen ohne `RUECKMELDUNG_AM` an die API melden.
5. Zeilen mit `STATUS = 9` sammeln und als Mail an den Zuständigen schicken (Frage 10); Zeilen, die länger als
   z.B. 30 Minuten auf `STATUS = 1` stehen, ebenfalls melden (abgebrochener Lauf).

Nur **eine** Instanz des Dienstes verarbeitet; der Dienst öffnet je Aufruf eine frische Verbindung oder setzt den
Package-Zustand zurück.

### 8.4 Noch offen für den Entwurf
- Eingerichtete User-Exits/Hooks (`SHC_EK010_3.VALIDATEBUCHEN`, `uh_shc_ek010_3_001`).
- Antworten des Kunden (Fragenkatalog `REST_Bestellimport_Fragen_an_Kunden.md`), vor allem API-Beschreibung,
  Auslöser der Zubuchung, Seriennummern und Lieferschein-Archiv.
- Verhalten der Setter für Preis und Termin (Body `SHC_EK001_I`).
- Testweg für den Prototyp, siehe 8.5.

### 8.5 Test ohne Testdatenbank (Stand 16.12.2026)

Für BS gibt es **keine Testdatenbank** (M. Metzler, 16.12.2026). Der Prototyp lässt sich deshalb nicht gefahrlos
„einfach ausprobieren“: Eine Bestellung verbraucht eine Bestellnummer, ein gebuchter Wareneingang verändert
Bestand, Durchschnittspreis und Statistik und lässt sich nur durch eine Gegenbuchung ausgleichen, nicht löschen.

Eine **Kopie des Schemas** `BS` als Testschema wäre der sauberste Weg, steht aber **nicht zur Verfügung**
(M. Metzler, 16.12.2026). Es bleibt der stufenweise Test im Echtsystem:

Stufen (jede Stufe erst nach Freigabe):
1. Zwischentabellen und Package anlegen (eigene Objekte, berühren SHCWare nicht); nur `bestellung_pruefen`
   aufrufen – liest ausschließlich.
2. Eine Bestellung für einen **Testlieferanten mit Testartikel** anlegen, in der Maske EK001 prüfen, über die
   Maske stornieren.
3. Einen Wareneingang für den Testartikel buchen (Teil- und Restlieferung), in EK010 und im Bestand prüfen,
   Bestand über den üblichen Weg des Kunden wieder ausbuchen.
4. Erst danach echte Daten, zuerst mit wenigen Bestellungen und Kontrolle am selben Tag.

Voraussetzung: Testlieferant und Testartikel (ohne Charge, Seriennummer, Kabel/Stahl), Abstimmung
mit dem Kunden, Zeitpunkt außerhalb von Inventur/Monatsabschluss.

## 9. Aufwandsschätzung

**Schätzung M. Metzler, 16.12.2026:** 40 bis 56 Stunden zu 112,50 EUR netto je Stunde =
**4.500,00 bis 6.300,00 EUR netto**.

Was die Schätzung im Einzelnen abdeckt (C#-Dienst, Package, Test, Einführung), ist hier nicht festgehalten.
Sie ist vorläufig: Erst mit Details zu den Quelldaten (API-Beschreibung, Beispieldaten) lässt sich sagen, wo
der Aufwand wirklich liegt. Die Antworten des Kunden auf den Fragenkatalog können den Umfang noch
verändern – vor allem Seriennummern (Frage 10), Lieferschein-Archiv (Frage 11) sowie Änderungen und Stornos
(Frage 8).

## 10. Kundenspezifikation „Schnittstelle EKA → SHCware“ (Markus Jung, 19.12.2026) – Abgleich

Quelle: Antwort des Kunden vom 19.12.2026 mit Spezifikation (PDF/MD). Das Original liegt nicht im Repo; hier
steht nur der Abgleich. Ansprechpartner beim Kunden: Markus Jung (Spezifikation), Julien Henning
(IT-Administrator).

### 10.1 Was der Kunde will

- **EKA** = Einkaufsautomation des Kunden. Sie führt die Bestellungen; SHCware bekommt sie übergeben.
- **Richtung:** Die EKA übergibt an den **BSM Integration Hub**, der Hub ruft den SHCware-Eingang auf.
  Transport offen: REST über ORDS mit OAuth2, Aufruf eines Packages oder Zwischentabelle – „abgestimmt auf den
  bestehenden Zugriff des Hubs auf SHCware“. Der Hub liest heute schon aus SHCware.
- **Vollstand mit Version:** Jede Übergabe enthält den ganzen Beleg mit Versionsnummer. SHCware leitet die
  Unterschiede selbst ab. Gleiche Version erneut = keine Wirkung; ältere Version = Abweisung. Eine Übergabe wird
  ganz oder gar nicht verbucht.
- **Schritt 1 – Bestellungen:** anlegen, ändern, Positionen löschen/schließen, stornieren, Storno zurücknehmen.
  Eigene EKA-Bestellart in beiden Betrieben, kein Druck/Versand, manuelle Änderungen in SHCware gesperrt,
  Kopfstatus 5. Felder u.a. Lieferanschrift (Lager oder frei), Ansprechpartner, Bemerkung, Nettopreis,
  Preiseinheit, Positionsrabatt, Fußrabatt, Termin als Datum oder Kalenderwoche, Positionstext.
  Wareneingang bucht in Schritt 1 weiter der Mitarbeiter in EK010.
- **Schritt 2 – Wareneingang:** je Lieferschein eine Übergabe, auch über mehrere Bestellungen; mit DMS-Barcode
  (Pflicht), Buchungsdatum, Lagerort, Seriennummern, „Rest erledigt“, Überlieferungsgrenze. **Korrektur** eines
  gebuchten Wareneingangs über eine neue Version (Differenz als Korrekturbuchung). EK010 für die
  EKA-Bestellart gesperrt. Rückstandszuteilung wie in EK010.
- **Schritt 3 – Interne Umbuchung:** interne Bestellung zwischen zwei Lagern von Betrieb 30, SHCware legt den
  Umbuchungsauftrag im liefernden Lager an; Änderung/Storno wirken auf den Auftrag; Wareneingang über
  Auftrag + Lauf.
- **Rückmeldung:** strukturierte Antwort mit Ergebnis, verarbeiteter Version, Bestellnummer, Positionsnummern,
  Warnungen und Fehlercodes (Liste mit 20 Codes); dazu Abfrage des Stands je Beleg.

### 10.2 Was sich gegenüber unserem Konzept ändert

| Thema | Bisher (Abschnitte 1–9) | Laut Spezifikation |
|---|---|---|
| Richtung | wir holen bei einer REST-API ab | der Hub des Kunden **liefert an** SHCware |
| C#-Dienst | nötig für den Abruf | **fraglich** – hängt am Transport: ruft der Hub ein Package auf oder schreibt in eine Zwischentabelle, braucht es keinen Dienst |
| Bestellung | einmal anlegen | anlegen **und laufend ändern**, löschen, stornieren, Storno zurücknehmen |
| Bestellart | `B`, kein Druck nötig | eigene EKA-Bestellart, gegen Handänderung gesperrt, Status 5 |
| Wareneingang | buchen | buchen **und korrigieren**, mehrere Bestellungen je Lieferschein |
| Seriennummern, DMS-Code | offene Fragen | **kommen mit** – beide Fragen erledigt |
| Interne Umbuchung | nicht vorgesehen | eigener Schritt 3 |
| Rückmeldung | Status + Fehlertext | feste Fehlercodes, Warnungen, Standabfrage |

Viele Fragen aus dem Fragenkatalog sind damit beantwortet (Artikel- und Lieferantennummern sind die von
SHCware, Preise kommen aus der EKA, beide Betriebe, Betrieb 70 hat nur Lager 80).

### 10.3 Was davon durch unsere Prüfung gedeckt ist

- Bestellung anlegen mit Feldern aus der Spezifikation: Setter für Kopf, Position, Lieferanschrift, Termin sind
  da (`SHC_EK001_I`); Sachbearbeiter (`SAC`) und Einkäufer (`EKSAC`) sind getrennte Felder.
- Wareneingang je Lieferschein über mehrere Bestellungen (`T626BENR`), DMS-Code (`Set_T627Lsnr_DMSCode`),
  Lagerort, Seriennummern (`T628SN`), Buchungsdatum, Rückstandszuteilung im Standardmodus.
- Kein Lizenzhinweis in den verwendeten Packages.
- Die `ekaNr` (14 Zeichen) passt in `T141BEK_ZUSI.S_REF`; die `posId` (UUID, 36 Zeichen) passt **nicht** in
  `S_REF` (20) → Zuordnung `posId` ↔ `PONR` in unserer Zwischentabelle.

### 10.4 Was neu ist und ungeprüft

1. **Ändern, Löschen, Storno über die Packages:** `SHC_EK001` hat `Loesch_position`, `setze_status`,
   `Loesch_Bestellung`, `AktiviereStornoPosition`, `LockBestellung`; wie sie ohne Maske zusammenspielen und ob
   ein Storno zurückgenommen werden kann, steht im Body von `SHC_EK001` – den haben wir noch nicht.
2. **„Ganz oder gar nicht“:** Der SHC-Code schreibt zwischendurch fest (im Wareneingang rund 50 Stellen). Eine
   echte Alles-oder-nichts-Zusage geht nur über vollständige Vorabprüfung; ein Abbruch mitten in der
   Verbuchung kann einen halben Stand hinterlassen. Das muss dem Kunden gesagt werden.
3. **Rabatte:** Positionsrabatt und Fußrabatt laufen über eigene Tabellen (`T629TRAB`, `T148RAB`) und
   Routinen (`EinfRabatt_p`, `RechRabatte`); Aufruf ohne Maske ungeprüft.
4. **Sperre gegen Handänderung und EK010-Sperre je Bestellart:** kein Standardschalter bekannt. Denkbar über
   die Zulassung der Bestellart je Sachbearbeiter (`CheckBart`) oder einen User-Exit/Hook; zu klären.
5. **Korrektur eines gebuchten Wareneingangs:** Der Standard kennt Korrekturpositionen (negative Menge,
   Seriennummern bei Korrektur); Ablauf ohne Maske ungeprüft, mit Abhängigkeit zur Rechnungsprüfung.
6. **Interne Umbuchung:** `SHC_EK001.Aufbau_InterneLieferung` und `IU_Anpassen_POS_Auftrag` existieren; der
   Umbuchungsauftrag liegt im Verkauf (`SHC_AB001`), den wir für diesen Zweck nicht geprüft haben.
7. **Funktionsparameter aus der Spezifikation** (`DMSWE`, `DMS_ARCHIVDRU`, `RZNACHBU`, `EK010BPROZ`,
   `EK010INTERN`, `BMEDIUM`, `UMRFAK27`, `DMS_ZWANG_INT`): Beschreibung in `T322DKON`, aktive Werte in
   `T323FKON`. `EK010BPROZ`, `EK010INTERN` und `DMS_ZWANG_INT` sind bei BS **nicht gesetzt** (Prüfschritt 11);
   die übrigen noch nicht abgefragt (Prüfschritt 13).
8. **Seriennummern:** Die Spezifikation nennt `T093NR` (Seriennummern-Datei) als Ziel. Beim Wareneingang
   kommen sie zuerst in `T628SN`; die Buchung schreibt sie weiter. Wir schreiben nicht direkt in `T093NR`.
9. **Transport:** ORDS-Eingang wäre ein eigener Baustein (OAuth2, Module); der vorhandene SHC-Eingang
   `pRest_ReceiveData` hängt am Modul DATAEXPORT und scheidet wegen der Lizenz-Vorgabe aus.

### 10.5 Folgen für Aufwand und Vorgehen

Die Schätzung in Abschnitt 9 (40 bis 56 Stunden) bezog sich auf „Bestellung einmal anlegen und Wareneingang
buchen“. Die Spezifikation verlangt deutlich mehr: Änderungsdienst mit Versionsvergleich, Storno, Sperren,
Korrekturbuchungen, feste Fehlercodes, Standabfragen und die interne Umbuchung. **Die Schätzung ist damit
überholt und muss neu gemacht werden**, am besten je Schritt der Spezifikation.

Vorschlag für die Reihenfolge:
1. Transport mit dem Kunden klären (wie greift der Hub heute auf SHCware zu?) – entscheidet über den C#-Dienst.
2. Schritt 1 in zwei Teilen anbieten: erst Anlegen, dann Ändern/Storno.
3. Schritt 2 getrennt: erst Buchen, dann Korrektur.
4. Schritt 3 als eigenes Angebot nach Prüfung der Umbuchungslogik.
