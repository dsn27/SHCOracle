-- Zweck:    Kundenliste für den Vertrieb (KBS): aktive Kunden eines Außendienst-Vertreters mit
--           Vertriebsmerkmalen aus den Zusatzinfos (T337INFP), sortiert nach Umsatz der letzten
--           6 Monate (INFOKZ 'U6M') absteigend.
-- Mandant:  SHC (KBS, MANR = 46) – im Schema des Mandanten ausführen (ohne Schema-Präfix).
-- Geprüft:  2026-12-08 – läuft durch. Vorher ORA-01427, weil die T337INFP-Unterabfragen nur auf
--           MANR, INFOKZ, ADRN filterten: 'M3' gibt es unter SART56 = 'K' und 'AD'. Jetzt überall
--           voller Schlüssel (SART = 'KND', SART56 = 'K').
-- Anpassen: - Vertreter: T355VERT.LFDNR = 1 → Spalte "ID", LFDNR = 2 → Spalte "AD";
--             Vertreternummer in der IN-Liste unten ('43'), ggf. die ID-Zeile einkommentieren.
--           - Kunden ohne U6M-Eintrag stehen bei DESC oben (NULL zuerst) → bei Bedarf
--             "nulls last" an das ORDER BY hängen.
select c.adrn "Kundennummer", c.name "Name", c.vorname "Vorname", c.plz, c.ort, c.fr3 "aktiver Kunde",
(select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 1) "ID",
(select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 2) "AD",
to_number((select nvl(inhalt1,0) from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'U6M' and adrn = c.adrn)) "Umsatz letzte 6 Monate",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'ABCK' and adrn = c.adrn) "ABC Kunde",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M3' and adrn = c.adrn) "Umsatz des Kunden",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M12' and adrn = c.adrn) "Bonusvereinbarung",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S5' and adrn = c.adrn) "Anzahl Mitarbeiter",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M5' and adrn = c.adrn) "Potential Budget",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S6' and adrn = c.adrn) "Ausstellungsraum",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S1' and adrn = c.adrn) "Nächste Hausemesse",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S11' and adrn = c.adrn) "FH Partner Internet",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S4' and adrn = c.adrn) "Internet Händler",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S16' and adrn = c.adrn) "Leuchtturmkunde",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M7' and adrn = c.adrn) "Service Partner Kälte",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M9' and adrn = c.adrn) "Service Partner Thermik",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M10' and adrn = c.adrn) "Service Partner Spültechnik",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M11' and adrn = c.adrn) "Service Partner Kühlzellen",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M14' and adrn = c.adrn) "Partner Roboter",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M4' and adrn = c.adrn) "Verkaufte Marken",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M13' and adrn = c.adrn) "Kunde nutzt SWS",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M15' and adrn = c.adrn) "Kunde nutzt pCon"
from t056ad c
where c.manr=46
  and c.sart='K'
  and c.adrn >=11000 and c.adrn <=39000
  and c.fr3 = 0
--  and (select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 1) in ('43')
  and (select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 2) in ('43')
  and c.kdstat in ('1','3','4','5','6','T10','T11','T12','T13','T14','T15','T16','01','02','03','04','05','06','07','08','09','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','35','36','37','38','39','40','41','42','43','44','45','046','47','48','49','51','52','53','54','56','57','59','66','68')
  and c.land in ('D','A','CH')
order by to_number((select nvl(inhalt1,0) from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'U6M' and adrn = c.adrn)) desc
