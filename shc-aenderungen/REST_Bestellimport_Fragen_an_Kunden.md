# Fragen an den Kunden: Bestellimport aus der REST-API und Warenzubuchung

Stand: 2026-12-16 · Kunde: B. Schmitt · gehört zu `REST_Bestellimport_Wareneingang_Konzept.md`

**Status: überholt (19.12.2026).** Der Kunde hat am 19.12.2026 eine Spezifikation geschickt, die die meisten
Fragen beantwortet (Abgleich im Konzept, Abschnitt 10). Offen sind neue Fragen: Transport (wie ruft der Hub
SHCware auf), Sperre gegen Handänderung, „ganz oder gar nicht“, Test ohne Testsystem. Dieser Katalog wurde so
nicht verschickt.

**Früherer Status: Entwurf zum Versenden.** Ohne Tabellen- und Programmnamen formuliert. Die Zahlen stammen aus den
Auswertungen vom 16.12.2026 (letzte 12 Monate).

## A. Die Schnittstelle selbst

1. Welches System steckt hinter der API? Gibt es eine Beschreibung (OpenAPI/Swagger) und einen Testzugang?
2. Wie meldet man sich an (API-Schlüssel, Benutzer/Kennwort, OAuth)?
3. Was genau ist dort eine „Lieferantenbestellung“: eine Bestellung, die schon an den Lieferanten gegangen ist,
   oder soll SHCWare sie noch versenden oder drucken?
4. Für welchen Betrieb gilt das – 30, 70 oder beide – und für welches Lager?

## B. Inhalt der Bestellungen

5. Welche Artikelnummer liefert die API: Ihre eigene, die des Lieferanten oder die EAN?
6. Wie ist der Lieferant gekennzeichnet (Ihre Lieferantennummer oder eine fremde)?
7. Sollen Preise, Mengeneinheiten und Liefertermine aus der API übernommen werden, oder rechnet SHCWare sie
   wie bei einer von Hand erfassten Bestellung?
8. Kommen Änderungen und Stornos über die API? Was soll dann in SHCWare passieren?

## C. Warenzubuchung

9. **Was löst die Zubuchung aus?** Eine eigene Meldung der API (Lieferschein/Wareneingang mit Mengen), die
   Bestellung selbst (alles sofort zubuchen), oder weiterhin ein Mitarbeiter im Wareneingang?
   Hintergrund: Heute kommen auf knapp 4.000 Bestellungen rund 6.400 Lieferscheine im Jahr – Teillieferungen
   sind die Regel.
10. **Seriennummern:** In Betrieb 30 sind gut ein Drittel der Wareneingangspositionen Geräte, für die SHCWare
    je Stück eine Seriennummer verlangt. Liefert die API die Seriennummern mit? Wenn nicht: Sollen diese
    Positionen weiter von Hand gebucht werden?
11. **Lieferschein-Archiv:** In Betrieb 30 bekommen heute drei Viertel der Wareneingänge einen Barcode für das
    Archiv. Liefert die API diesen Barcode, wird der Lieferschein weiter von Hand gescannt und zugeordnet, oder
    darf die automatische Zubuchung ohne Archivbezug laufen?
12. Was soll bei Mehr- oder Minderlieferung gegenüber der Bestellung geschehen?
13. Soll die Zubuchung offene Kundenrückstände sofort zuteilen, wie es der Wareneingang von Hand tut?

## D. Betrieb und Test

14. Wie viele Bestellungen und Lieferungen kommen pro Tag über die API, und wie aktuell müssen sie in SHCWare
    sein (sofort, alle 15 Minuten, einmal täglich)?
15. Wer bearbeitet Fehlerfälle (unbekannter Artikel oder Lieferant, gesperrte Bestellung) und wie soll er
    benachrichtigt werden?
16. Es gibt kein Testsystem. Können ein Testlieferant und ein Testartikel (ohne Seriennummer) angelegt werden,
    mit denen eine Probebestellung und eine Probebuchung im Echtsystem laufen und wieder zurückgenommen werden?
