-- =====================================================================================
-- Zweck   : Excel-Auftragsliste des Kunden (HS): LogiCAL-Aufträge mit VK Material/Lohn,
--           gebuchter Zeit (T387ANARB), Anarbeitungen aus LogiCAL je Art (Programmieren,
--           Schweißen, Kanten, Bohren, extern, weitere), Fertig-Status, Terminen, Tour, Versand.
--           Abfrage stammt vom Kunden/Benutzer; hier nur die Zuordnung der Anarbeitungsartikel
--           (DIP_ANARBEITUNGSARTIKEL.OID) gepflegt.
-- Mandant : HS (MANR = 50) – nur dort gibt es die LogiCAL-Tabellen DIP_*
-- Stand   : 2026-12-21
--           - Reiben (OID 66, 67, 68) wird bei Bohren gezählt (Bohren Anzahl/Fertig,
--             Zielerfüllung), nicht mehr als „Weitere Anarb“ (Kundenwunsch per E-Mail).
--           - Kanten 312 und Reiben zählen bei „Nur Laser Auftrag“ als Anarbeitung.
--           Vom Benutzer in HS ausgeführt am 2026-12-21: läuft fehlerfrei.
-- Zuordnung Anarbeitungsartikel (DIP_ANARBEITUNG.ANARBEITUNGSARTIKEL):
--   Schweißen 74 · Programmieren 65 · Kanten 64, 69, 312
--   Bohren 70, 71, 62, 82, 85, 105–108, 88, 9, 63, 10, 91–104, 66–68 (Reiben)
--   Extern 87, 86, 131, 133, 231, 271, 79, 78 · alles andere = „Weitere Anarb“
--   Neue Artikel immer an allen Stellen pflegen: Spaltenliste (CTE anarbeit), NOT-IN-Liste
--   für wflag und Liste bei „Nur Laser Auftrag“.
-- Offene Punkte aus der Durchsicht vom 2026-12-21 (noch nicht geprüft, nicht geändert):
--   - JOIN t056ad ohne SART = 'K' (und MANR) → Doppelzeilen, wenn Lieferant gleiche Nummer hat
--   - t690vai: Lieferschein in mehreren Versandvorgängen → Summen vervielfacht
--   - je Lieferschein (LAUF) eine Zeile mit vollen Auftragswerten (Teillieferungen doppelt)
--   - a.stat ist VARCHAR2(1): '3L' trifft nie; '1' gibt es in T082AULI nicht
--   - to_date(term,'YYMMDD') scheitert bei TERM im Wochenformat (JJWW)
--   - t065sch ohne BETR, t066vtr ohne MANR → ORA-01427 möglich
--   - GCRECORD bei dip_anarbeitung nicht gefiltert
-- =====================================================================================

Select t.kdnr,t.name, t.ainr,t.lanr, t.sacnr, t.Vertreter,
t.adat,
to_char(t.adat,'IW') KWoche,
t.aart
, t.stat
, t.fertig
, t.GeschnittenFertig
,t.VKMaterial "VK Material"
,t.Auftragswert "Auftrags Wert",
(t.Auftragswert-t.VKMaterial) "VK Lohn",
case when (
case when
nvl((select count(*) from dip_anarbeitung p1
inner join dip_position d1 on d1.oid=p1.position
inner join dip_auftrag a1 on d1.rootorder=a1.oid and a1.oid=t.oid
where p1.anarbeitungsartikel IN (74,64,69,312,70,71,62,82,85,105,106,107,108,88,9,63,10,91,97,98,99,100,101,102,103,92,104,93,94,95,96,66,67,68,87,86,131,133,231,271,79,78)),0) --HasAnarbeitung
> 0 then 0 else 1
end) = 0 then 'Nein' else 'Ja' end as "Nur Laser Auftrag",
(select sum(b.zeit) from t387anarb b where b.ainr=t.ainr group by b.ainr) Zeit,
round(((select sum(b.zeit) from t387anarb b where b.ainr=t.ainr group by b.ainr) * 85) / nullif((t.Auftragswert-t.VKMaterial),0),2) "Gebuchtezeit zu VK Lohn"
,round(((select sum(b.zeit) from t387anarb b where b.ainr=t.ainr group by b.ainr) * 60) / NULLIF(nvl(PAnz,0) + nvl(SZeit,0) + nvl(KAnz,0) + nvl(BAnz,0),0),2) "Zielerfüllung Anarbeitung"
,PAnz "Programmiereinheiten"
,round(laufzeit,2) "Schneid Zeit"
,SZeit "Schweiss Zeit"
,SFertig "Schweissen Fertig"
,KAnz "Kanten Anzahl"
,KFertig "Kanten Fertig"
,BAnz "Bohren Anzahl"
,lanz "Lohn HW"
,BFertig "Bohren Fertig"
,EAn "Externe Anarb"
,WAn "Weitere Anarb"
,t.bang, t.benr
, schneidtermin "Schneid Termin"
, StartAnarbeitung "Start Anarbeitung"
, to_date(t.term,'YYMMDD') "Term"
, (SELECT to_date(old_value,'YYMMDD')
FROM t081auk_change_log log
WHERE log.ainr = t.ainr
AND log.column_name = 'TERM'
ORDER BY changed_at
FETCH FIRST 1 ROWS ONLY) AS "Term Org"
, to_char(to_date(t.term,'YYMMDD'),'IW') "Term KW"
,(select text1 from t065sch s where s.schl = t.tour and s.sart = 'TOUR') Tour
, versandnr "Versand Nr"
, gesamtgewicht
from
(
WITH anarbeit AS (
SELECT a.position,
SUM(CASE WHEN a.anarbeitungsartikel = 74 THEN a.anzahl END) AS szeit,
SUM(CASE WHEN a.anarbeitungsartikel = 74 THEN a.anzahlfertig END) AS sfertig,
SUM(CASE WHEN a.anarbeitungsartikel = 65 THEN a.anzahl END) AS panz,
SUM(CASE WHEN a.anarbeitungsartikel IN (64,69,312) THEN a.anzahl END) AS kanz,
SUM(CASE WHEN a.anarbeitungsartikel IN (64,69,312) THEN a.anzahlfertig END) AS kfertig,
SUM(CASE WHEN a.anarbeitungsartikel IN
(70,71,62,82,85,105,106,107,108,88,9,63,10,91,97,98,99,
100,101,102,103,92,104,93,94,95,96,66,67,68) THEN a.anzahl END) AS banz,
SUM(CASE WHEN a.anarbeitungsartikel IN
(70,71,62,82,85,105,106,107,108,88,9,63,10,91,97,98,99,
100,101,102,103,92,104,93,94,95,96,66,67,68) THEN a.anzahlfertig END) AS bFertig,
LISTAGG(DISTINCT
CASE WHEN a.anarbeitungsartikel IN (87,86,131,133,231,271,79,78)
THEN SUBSTR(art.name, 1, 1)
END, ',')
WITHIN GROUP (ORDER BY SUBSTR(art.name, 1, 1)) AS eflag,
MAX(CASE WHEN a.anarbeitungsartikel NOT IN
(74,65,64,69,312,70,71,62,82,85,105,106,107,108,88,9,63,10,91,97,98,99,
100,101,102,103,92,104,93,94,95,96,66,67,68,87,86,131,133,231,271,79,78) THEN 1 END) AS wflag
FROM dip_anarbeitung a
LEFT JOIN dip_anarbeitungsartikel art
ON a.anarbeitungsartikel = art.oid
GROUP BY a.position
)
SELECT c.oid,
a.kdnr,
e.name,
a.ainr,
b.lanr,
b.sacnr,
(SELECT u.nname FROM t066vtr u WHERE u.vtrn = b.venr) AS vertreter,
b.venr,
b.adat,
a.aart,
a.stat ||
CASE WHEN a.stat = 3
THEN DECODE(a.stli,'-1','L','99','K',a.stli)
ELSE ' ' END AS stat,
CASE /* Fertig-Status Auftrag */
WHEN c.fertig = 1 THEN 2
WHEN NVL(c.fertig,0) = 0 THEN
CASE WHEN (SELECT COUNT(*) FROM dip_position p
WHERE p.rootorder = c.oid AND p.fertig = 1) = 0 THEN 0 ELSE 1 END
END AS fertig,
CASE /* Fertig-Status Geschnitten */
WHEN c.geschnitten = 1 THEN 2
WHEN NVL(c.geschnitten,0) = 0 THEN
CASE WHEN (SELECT COUNT(*) FROM dip_position p
WHERE p.rootorder = c.oid AND p.geschnitten = 1) = 0 THEN 0 ELSE 1 END
END AS geschnittenfertig,
c.kosten,
ROUND(SUM(d.stkGesamtVKMaterial * d.anzahlist),2) AS vkmaterial,
ROUND(c.Rechnungsbetr_A6a2b711,2) AS auftragswert,
SUM(NVL(an.szeit,0) * d.anzahlist) AS szeit,
SUM(NVL(an.panz ,0) * d.anzahlist) AS panz,
SUM(NVL(an.kanz ,0) * d.anzahlist) AS kanz,
SUM(NVL(an.banz ,0) * d.anzahlist) AS banz,
MAX(an.eflag) AS ean,
MAX(CASE WHEN an.wflag = 1 THEN 'x' END) AS wan,
SUM(an.sfertig) AS sfertig,
SUM(an.kfertig) AS kfertig,
SUM(an.bfertig) AS bfertig,
SUM(CASE WHEN d.material IN (
SELECT oid FROM dip_material WHERE typ = 2 AND name LIKE 'Lohn%'
) THEN d.anzahlist ELSE 0 END) AS lanz,
b.bang,
b.benr,
b.term,
e.tour,
s.versandnr,
c.schneidtermin,
c.Termin1 StartAnarbeitung,
c.laufzeit,
round(c.gesamtgewicht,1) gesamtgewicht
FROM t082auli a
JOIN t081auk b ON b.ainr = a.ainr
JOIN dip_auftrag c ON c.auftragsnr= a.ainr
JOIN dip_position d ON d.rootorder = c.oid
JOIN t056ad e ON a.kdnr = e.adrn
LEFT JOIN t690vai s ON a.manr = s.manr
AND a.ainr = s.ainr
AND a.lauf = s.lauf
LEFT JOIN anarbeit an ON an.position = d.oid
WHERE a.stat IN ('1','2','3','3L')
AND a.aart IN ('BV','GA','GD','GL','LD','LE','LM','LS','RB','RG','RR')
AND b.adat BETWEEN DATE '2018-01-01' AND DATE '2036-06-30'
AND d.machine <> 6
AND d.gcrecord IS NULL
AND c.gcrecord IS NULL
GROUP BY c.oid, a.kdnr, e.name, a.ainr, b.lanr, b.sacnr, b.venr,
b.adat, a.aart, a.stat, a.stli,
c.fertig, c.geschnitten, c.Rechnungsbetr_A6a2b711, c.kosten,
b.bang, b.benr, b.term, e.tour, s.versandnr,
c.schneidtermin, c.Termin1, c.laufzeit, c.gesamtgewicht
) t
