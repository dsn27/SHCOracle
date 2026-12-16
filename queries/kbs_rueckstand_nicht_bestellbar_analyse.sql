-- Zweck:    Warum lässt sich ein Artikel nicht auftragsbezogen bestellen / erscheint nicht im
--           Bestellvorschlag? (Meldung "Keine weiteren Sätze zum Auflösen vorhanden", SHC_EK001 Code 1050)
-- Mandant:  SHC (KBS), MANR 46. Artikelnummer und ggf. MANR anpassen.
-- Geprüft:  2026-12-16 – alle drei Schritte so ausgeführt (Artikel 23501153, Lager 72).
-- Logik:    Beim Erfassen der Auftragsposition setzt SHC_AB001_L.CheckIsBenrChange T088RUE.BENR = -2
--           ("genug bestellt"), wenn T075LAG.BEME - T075LAG.RUME - Rückstand der Position > 0.
--           Dann entsteht kein Vorschlagssatz. Ausnahmen und Schalter siehe schema/NOTES.md,
--           Abschnitt "Auftragsbezogen bestellen / Rückstände T088RUE".

-- 1) Rückstände des Artikels mit Bestellbezug. BENR: 0 = offen (bestellbar), > 0 = Bestellnummer,
--    -1 = über Dispo / Hauptkomponente, -2 = bei Auftragserfassung war genug bestellt.
select r.ainr, r.aufpos, r.kdnr, r.term,
       r.menge            as rue_menge,
       r.benr, r.bpos, r.bmeng, r.bterm,
       r.lief, r.lanr,
       k.stat             as bek_stat,
       k.bart, k.bdat, k.krnr,
       '[' || p.stat  || ']' as bep_stat,
       p.beme             as bep_bestellt,
       p.lime             as bep_geliefert,
       p.rume             as bep_rueckstand
  from t088rue r
  left join t141bek k
    on k.manr = r.manr and k.benr = r.benr
  left join t146bep p
    on p.manr = r.manr and p.benr = r.benr and p.ponr = r.bpos
 where r.manr = 46
   and r.arnr = '23501153'
 order by r.ainr, r.aufpos;

-- 2) Lagerstamm gegen tatsächliche Rückstände und offene Bestellpositionen.
--    Prüfformel für eine neue Position: lag_bestellbestand - lag_rueckstand - Positionsrückstand > 0 => -2.
select l.arnr, l.lanr, l.effb, l.verf,
       l.beme as lag_bestellbestand,
       l.rume as lag_rueckstand,
       (select sum(r.menge) from t088rue r
         where r.manr = l.manr and r.arnr = l.arnr
           and r.lanr = l.lanr)                         as rue_summe,
       (select count(*) from t146bep p
         where p.manr = l.manr and p.arnr = l.arnr
           and p.lanr = l.lanr
           and nvl(trim(p.stat), 'O') not in ('E', 'L')) as best_pos_offen,
       (select sum(nvl(p.beme, 0) - nvl(p.lime, 0)) from t146bep p
         where p.manr = l.manr and p.arnr = l.arnr
           and p.lanr = l.lanr
           and nvl(trim(p.stat), 'O') not in ('E', 'L')) as best_menge_offen
  from t075lag l
 where l.manr = 46
   and l.arnr = '23501153'
 order by l.lanr;

-- 3) Die offenen Bestellpositionen im Einzelnen. AINR = 0: Lagerbestellung ohne Auftragsbezug.
--    LTER = Liefertermin JJMMTT. Alte, nie gelieferte Positionen blockieren neue Vorschläge.
select p.benr, p.ponr,
       k.bart, b.txtba, b.pa24 as anfrage,
       k.stat  as bek_stat,
       k.bdat, k.krnr, p.lter,
       '[' || p.stat  || ']' as bep_stat,
       '[' || p.stat2 || ']' as bep_stat2,
       p.beme  as bestellt,
       p.lime  as geliefert,
       p.rume  as offen,
       p.ainr, p.apos
  from t146bep p
  left join t141bek k
    on k.manr = p.manr and k.benr = p.benr
  left join t015bart b
    on b.manr = k.manr and b.bart = k.bart
 where p.manr = 46
   and p.arnr = '23501153'
   and p.lanr = 72
   and nvl(trim(p.stat), 'O') not in ('E', 'L')
 order by k.bdat, p.benr, p.ponr;
