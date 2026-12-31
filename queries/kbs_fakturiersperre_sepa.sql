-- Zweck   : Fakturiersperre (T056AD.FAKTSP = 1) für die SEPA-Kunden der KBS setzen und später wieder aufheben
--           (Kundenwunsch vom 30.12.2026: SEPA-Mandate werden in der eRechnung bis zum nächsten Update nicht sauber
--           verarbeitet). Muss vor Montag, 04.01.2027 im Kundenstamm stehen.
-- Mandant : KBS (Schema SHC, MANR = 46)
-- Status  : Sperre gesetzt und committet 2026-12-31 (114 Kunden, in neuer Sitzung geprüft). Aufheben nach dem SHC-Update offen.
-- Hinweis : FAKTSP wirkt nur auf NEUE Aufträge (Kopie nach T081AUK.KZPORTO / T082AULI.KZPORTO bei der Neuanlage).
--           Die Faktura prüft nur T082AULI.KZPORTO (Quelltext 2026-12-31, siehe NOTES.md), nicht FAKTSP.
--           Offene Aufträge/Lieferungen bleiben frei. Beim Aufheben genauso: Stamm UND inzwischen angelegte Aufträge.
--           Jede geänderte T056AD-Zeile wird für DATEV vorgemerkt.
--           Entscheidung 2026-12-31 (Benutzer): offene Aufträge/Lieferungen werden NICHT geändert, nur der Stamm.
-- Offen   : - Wer hebt die Sperre nach dem Update auf?

-- 1) Stand 2026-12-31: 114 Kunden (Excel SEPA46.xlsx, Spalte B), alle vorhanden, alle FAKTSP = 0.
--    Offene Lieferungen (STAT 1-3, nicht storniert): 307, alle KZPORTO = 0; Status 4 (freigegeben) kommt nicht vor.
--    Status 3 (gedruckt): 128, davon RR 91, LE 24, LG 7, LT 2, LW 2, LK 1, LR 1.

-- 2) Hilfstabelle (Kundenliste aus der Excel, hier nicht abgelegt) und Sicherung. Ergebnis 2026-12-31: 114 / 114
-- create table tmp_kd_faktsp_20261231 as
-- select cast(column_value as varchar2(8)) as adrn from table(sys.odcivarchar2list( <114 Kundennummern> ));
create table t056ad_bak_20261231_fs as
select a.* from t056ad a
 where a.manr = 46 and a.sart = 'K'
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);

-- 3) Sperre setzen (ohne AutoCommit), erwartet: 114 Zeilen
update t056ad a
   set a.faktsp = 1
 where a.manr = 46 and a.sart = 'K'
   and nvl(a.faktsp, 0) = 0
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);

-- 4) Kontrolle, erwartet: 114 / 114 -> commit, sonst rollback. Ergebnis 2026-12-31: 114 / 114
--    Im ganzen Betrieb 125 Kunden mit FAKTSP = 1, also 11 außerhalb der Liste -> beim Aufheben nicht anfassen.
select count(*) as kunden, sum(case when a.faktsp = 1 then 1 else 0 end) as gesperrt
  from t056ad a
 where a.manr = 46 and a.sart = 'K'
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);

-- Später: Sperre im Stamm wieder aufheben (alle 114 hatten vorher 0)
/*
update t056ad a
   set a.faktsp = 0
 where a.manr = 46 and a.sart = 'K'
   and a.faktsp = 1
   and a.adrn in (select t.adrn from tmp_kd_faktsp_20261231 t);
*/
