-- Zweck:    Kundenliste mit Anschrift und Kontaktdaten (KBS): aktive Kunden mit Telefon/Mobil/WWW/
--           E-Mail (T042WKOM), Branche mit Text (T065SCH), Vertretern mit Namen (T355VERT, T066VTR),
--           Vertriebsmerkmalen (T337INFP) und Datum des letzten Kontakts (T583VORG), sortiert nach
--           Umsatz der letzten 6 Monate (INFOKZ 'U6M') absteigend.
-- Mandant:  SHC (KBS, MANR = 46) – im Schema des Mandanten ausführen (ohne Schema-Präfix).
-- Geprüft:  2026-12-08 – läuft durch. Zwei Stellen gegen ORA-01427 abgesichert:
--           - T042WKOM: je Kunde kann dieselbe ART mehrfach vorkommen (nur FOLGE verschieden;
--             4 Kunden mit 2 × WWW bzw. Mobil) → Eintrag mit der kleinsten FOLGE
--             (min(nr) keep (dense_rank first order by folge)).
--           - T337INFP: voller Schlüssel (SART = 'KND', SART56 = 'K'); 'M3' gibt es auch unter
--             SART56 = 'AD'.
-- Offen:    - T065SCH ohne BETR und T335WERT ohne SART gefiltert: am 2026-12-08 ohne Dubletten
--             (SART 'BRANCHE' bzw. INFOKZ 'M5'); richtiger Filterwert nicht geprüft.
--           - Vertreter-Filter (Spalte "ID" = LFDNR 1, Spalte "AD" = LFDNR 2) unten bei Bedarf einkommentieren.
--           - Kunden ohne U6M-Eintrag stehen bei DESC oben (NULL zuerst) → bei Bedarf
--             "nulls last" an das ORDER BY hängen.
select c.adrn "Kundennummer", c.name "Name", c.vorname "Vorname", c.ergb "Name2", c.name3 "Name3", c.name4 "Name4", c.stra "Strasse", c.plz, c.ort, c.land "Land", c.fr3 "aktiver Kunde",
(select min(k.nr) keep (dense_rank first order by k.folge) from t042wkom k where k.manr=46 and k.sart = 'K' and k.adrn=c.adrn and upper(k.art)='TEL1' and k.persnr=0) TEL1,
(select min(k.nr) keep (dense_rank first order by k.folge) from t042wkom k where k.manr=46 and k.sart = 'K' and k.adrn=c.adrn and upper(k.art)='TEL2' and k.persnr=0) TEL2,
(select min(k.nr) keep (dense_rank first order by k.folge) from t042wkom k where k.manr=46 and k.sart = 'K' and k.adrn=c.adrn and upper(k.art)='MOBIL' and k.persnr=0) MOBIL,
(select min(k.nr) keep (dense_rank first order by k.folge) from t042wkom k where k.manr=46 and k.sart = 'K' and k.adrn=c.adrn and upper(k.art)='WWW' and k.persnr=0) WWW,
(select min(k.nr) keep (dense_rank first order by k.folge) from t042wkom k where k.manr=46 and k.sart = 'K' and k.adrn=c.adrn and upper(k.art)='EMAIL1' and k.persnr=0) EMAIL1,
c.kdstat "Branche",
(select text4 from t065sch s where s.sart='BRANCHE' and s.schl=c.kdstat) BrancheText,
(select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 1) "ID",
(select nname from t066vtr where manr=46 and vtrn = (select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 1)) IDName,
(select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 2) "AD",
(select nname from t066vtr where manr=46 and vtrn = (select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 2)) ADName,
to_number((select nvl(inhalt1,0) from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'U6M' and adrn = c.adrn)) "Umsatz letzte 6 Monate",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'ABCK' and adrn = c.adrn) "ABC Kunde",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M3' and adrn = c.adrn) "Umsatz des Kunden",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S11' and adrn = c.adrn) "FH Partner",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'S16' and adrn = c.adrn) "Leuchtturmkunde",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M8' and adrn = c.adrn) "KBS Liefer Nr",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M5' and adrn = c.adrn) "Potential Budget",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M7' and adrn = c.adrn) "Service Partner Kälte",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M9' and adrn = c.adrn) "Service Partner Thermik",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M10' and adrn = c.adrn) "Service Partner Spültechnik",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M11' and adrn = c.adrn) "Service Partner Kühlzellen",
(select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M14' and adrn = c.adrn) "Partner Roboter",
(select label from t335wert where infokz = 'M5' and wert = (select inhalt1 from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'M5' and adrn = c.adrn)) PBName,
(select max(v.aktionsdat) from t583vorg v where v.manr=46 and v.adnr = c.adrn and kontaktart is not null) LetzerKontakt
from t056ad c
where c.manr=46
  and c.sart='K'
  and c.adrn >=11000 and c.adrn <=39000
  and c.fr3 = 0
-- and (select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 1) in ('21')
-- and (select vertnr from t355vert where manr=46 and sart = 'K' and adrn = c.adrn and lfdnr = 2) in ('41')
  and c.kdstat in ('1','3','4','5','6','T10','T11','T12','T13','T14','T15','T16','01','02','03','04','05','06','07','08','09','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','35','36','37','38','39','40','41','42','43','44','45','046','47','48','49','51','52','53','54','56','57','59','60','64','66','67','68','69','70','71')
  and c.land in ('D','A','CH','B','L','NL')
order by to_number((select nvl(inhalt1,0) from t337infp where manr=46 and sart='KND' and sart56='K' and infokz = 'U6M' and adrn = c.adrn)) desc
