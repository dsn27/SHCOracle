-- =====================================================================================
-- Zweck   : Artikel ohne Mengeneinheit auf STK setzen (Kundenwunsch vom 29.12.2026: ständige Warnmeldungen)
-- Mandant : BS, Betrieb 30 (BSM) und 70 (MHC). Beide nutzen denselben Artikelstamm unter MANR = 30
--           (T070BETR.BETART) -> eine Änderung wirkt für beide Betriebe.
-- Felder  : T051ART.TXMEVK (Mengeneinheit Verkauf), T051ART.TXMEEK (Mengeneinheit Einkauf), je VARCHAR2(4)
-- Status  : ENTWURF 2026-12-29, noch nichts ausgeführt. Änderung am 31.12.2026.
--
-- ACHTUNG : Die Änderung (folgt nach Schritt 1) schreibt Produktivdaten -> Vorschau, Sicherung, AutoCommit AUS.
-- =====================================================================================


-- -------------------------------------------------------------------------------------
-- Schritt 1: Ist-Zustand (nur lesend). Werte in [ ], damit leer [] und Leerzeichen [ ] unterscheidbar sind.
--   Bereich 1: Wie viele Artikel sind betroffen?   Bereich 2: Kombinationen mit mindestens einer leeren Einheit
--   Bereich 3: vorhandene Einheiten im Verkauf (Schreibweise von Stück!)   Bereich 4: Stück im Schlüsselstamm
--   Bereich 5: Trigger auf T051ART
-- -------------------------------------------------------------------------------------
with a as (
  select t.manr, t.arnr, t.txmevk, t.txmeek, trim(t.txmevk) vk, trim(t.txmeek) ek
    from t051art t
)
select '1 Artikel' bereich, a.manr betrieb
      ,case when a.vk is null and a.ek is null then 'VK und EK leer'
            when a.vk is null then 'nur VK leer'
            when a.ek is null then 'nur EK leer'
            else 'beide gefuellt' end info
      ,count(*) anzahl, min(a.arnr) bsp_von, max(a.arnr) bsp_bis
  from a
 group by a.manr
      ,case when a.vk is null and a.ek is null then 'VK und EK leer'
            when a.vk is null then 'nur VK leer'
            when a.ek is null then 'nur EK leer'
            else 'beide gefuellt' end
union all
select '2 leere Einheit', a.manr, 'VK [' || a.txmevk || '] EK [' || a.txmeek || ']', count(*), min(a.arnr), max(a.arnr)
  from a
 where a.vk is null or a.ek is null
 group by a.manr, 'VK [' || a.txmevk || '] EK [' || a.txmeek || ']'
union all
select '3 Einheiten VK', a.manr, '[' || a.txmevk || ']', count(*), min(a.arnr), max(a.arnr)
  from a
 where a.vk is not null
 group by a.manr, '[' || a.txmevk || ']'
union all
select '4 Schluesselstamm', s.betr
      ,'SART ' || s.sart || ' SCHL [' || s.schl || '] ' || s.text1 || ' / ' || s.text2 || ' / ' || s.text3 || ' / ' || s.text4
      ,1, null, null
  from t065sch s
 where upper(trim(s.schl)) in ('STK', 'ST', 'STCK', 'STUECK')
union all
select '5 Trigger', null, g.trigger_name || ' / ' || g.status || ' / ' || g.triggering_event, 1, null, null
  from user_triggers g
 where g.table_name = 'T051ART'
 order by 1, 2, 4 desc;
