-- =====================================================================================
-- Zweck   : Artikel ohne Mengeneinheit auf STK setzen (Kundenwunsch vom 29.12.2026: ständige Warnmeldungen)
-- Mandant : BS, Betrieb 30 (BSM) und 70 (MHC). Beide nutzen denselben Artikelstamm unter MANR = 30
--           (T070BETR.BETART) -> eine Änderung wirkt für beide Betriebe.
-- Felder  : T051ART.TXMEVK (Mengeneinheit Verkauf), T051ART.TXMEEK (Mengeneinheit Einkauf), je VARCHAR2(4)
-- Status  : AUSGEFÜHRT und bestätigt (commit) am 2026-12-31: 1.714 Artikel auf STK (VK und EK), Kontrolle 1714 / 1714 / 0.
--           Sicherung T051ART_BAK_20261231 nach einigen Wochen löschen.
--
-- ACHTUNG : Schritt 4 schreibt Produktivdaten -> Vorschau, Sicherung, AutoCommit AUS.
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
--   Ergebnis 2026-12-31: 14.692 Artikel, davon 1.714 ohne Einheit (VK und EK beide NULL, CONG01-THOP99); nur eine Einheit leer: 0.
--   Gefüllt: 12.975 x STK, 3 x M. STK steht im Schlüsselstamm (T065SCH SART 'ME', Betrieb 0). 8 Trigger, alle aktiv (Schritt 2).


-- -------------------------------------------------------------------------------------
-- Schritt 2: Quelltext der Trigger lesen (nur lesend): Was löst ein UPDATE der Mengeneinheit aus?
-- -------------------------------------------------------------------------------------
select s.name, s.line, rtrim(s.text, chr(10) || chr(13) || ' ') text
  from user_source s
 where s.type = 'TRIGGER'
   and s.name in ('T051ART_TRIGGER', 'T051ART_ORAFLEX', 'T051ART_LVS', 'T051ART_KOLLEGENLAGER'
                 ,'T051ART_NULLTRIG', 'T051ART_NET_KASSE_REPL_TRIGGER', 'T051ART_PROT_TRIGGER')
 order by s.name, s.line;
--   Ergebnis 2026-12-31: unkritisch, dieselben Trigger laufen bei einer Änderung im Artikelstamm-Programm.
--     PROT_TRIGGER schreibt TXMEVK/TXMEEK alt/neu ins Änderungsprotokoll (T310CP1/T310CP3, Fehler werden verschluckt);
--     LVS übergibt den Artikel an UH_T051ART_LVS_001 (Fehler nur im Log); NET_KASSE_REPL merkt ihn für die Kasse vor, falls sie
--     aktiv ist (Fehler -> UPDATE bricht ab, dann rollback); TRIGGER (Matchcode), NULLTRIG, KOLLEGENLAGER, ORAFLEX: keine Wirkung.


-- -------------------------------------------------------------------------------------
-- Schritt 3: Sicherung. Erwartet: 1714
-- -------------------------------------------------------------------------------------
create table t051art_bak_20261231 as
select t.* from t051art t
 where t.manr = 30 and trim(t.txmevk) is null and trim(t.txmeek) is null;

select count(*) sicherung from t051art_bak_20261231;


-- -------------------------------------------------------------------------------------
-- Schritt 4: Änderung (AutoCommit AUS). Erwartet: 1714 Zeilen (= Sicherung)
-- -------------------------------------------------------------------------------------
update t051art t
   set t.txmevk = 'STK'
      ,t.txmeek = 'STK'
 where t.manr = 30
   and trim(t.txmevk) is null
   and trim(t.txmeek) is null
   and exists (select 1 from t051art_bak_20261231 b where b.manr = t.manr and b.arnr = t.arnr);


-- -------------------------------------------------------------------------------------
-- Schritt 5: Kontrolle in derselben Sitzung. Erwartet: 1714 / 1714 / 0 -> commit; sonst rollback;
--   (NOCH_LEER > 0 = seit der Sicherung neu angelegte Artikel ohne Einheit)
-- -------------------------------------------------------------------------------------
select (select count(*) from t051art_bak_20261231) sicherung
      ,(select count(*) from t051art t
          join t051art_bak_20261231 b on b.manr = t.manr and b.arnr = t.arnr
         where t.txmevk = 'STK' and t.txmeek = 'STK') jetzt_stk
      ,(select count(*) from t051art t
         where t.manr = 30 and (trim(t.txmevk) is null or trim(t.txmeek) is null)) noch_leer
  from dual;

-- commit;
-- rollback;


-- -------------------------------------------------------------------------------------
-- RÜCKWEG (nur falls nach dem COMMIT etwas nicht stimmt): Einheiten der gesicherten Artikel wieder leeren
-- -------------------------------------------------------------------------------------
-- update t051art t
--    set t.txmevk = null, t.txmeek = null
--  where t.manr = 30 and t.txmevk = 'STK' and t.txmeek = 'STK'
--    and exists (select 1 from t051art_bak_20261231 b where b.manr = t.manr and b.arnr = t.arnr);
