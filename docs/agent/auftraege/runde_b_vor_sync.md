# Auftrag: Runde B, vor dem Anbinden des Syncs

Behebe MITTEL-7 und NIEDRIG-1 aus dem Nachaudit. Es gelten die Regeln aus [Runde A](runde_a_vor_schritt_11.md). Tests kommen nach `test/audit/nachaudit_runde_b_test.dart`. Fundstellen gelten für `e442b98`.

## MITTEL-7: Merksatz-Merge hängt von der Reihenfolge ab

- **Datei:** `lib/core/sync/mnemonic_merger.dart:59-64` und `110-114`
- **Fehler:** Bei gleichem Gerät und gleicher Sekunde gewinnt die zuerst eingetroffene Fassung. Zwei Geräte können dauerhaft verschiedene Merksätze zeigen. Jeder erneute Import erzeugt außerdem eine weitere History-Zeile.
- **Fix:**
  - `_compareLww` vergleicht bei Gleichstand zuletzt den Inhalt in fester Feldreihenfolge.
  - Die Standard-`historyId` wird aus dem Inhalt der unterlegenen Fassung abgeleitet, zum Beispiel per UUID v5 aus dem vorhandenen Paket. `archivedAtUtc` gehört nicht hinein, weil es bei jedem Import anders ist.
  - Beim Speichern muss eine schon vorhandene `historyId` ignoriert werden. Das betrifft den Datenzugriff aus Lücke 1 in [STAND.md](../STAND.md).
- **Tests:** Vorlage Zeilen 419–457
- **Spec, Teil 1.3:** Die Regel `(updatedAtUtc, deviceId)` um „bei Gleichstand entscheidet der Inhalt in fester Feldreihenfolge“ ergänzen und die abgeleitete `historyId` festhalten.

## NIEDRIG-1: Segment-Dateiname wird nicht abgeglichen

- **Datei:** `lib/core/sync/encrypted_segment_codec.dart:236-246`
- **Fehler:** Eine in `b_9.enc` umbenannte Datei wird als Segment `a_1` angenommen.
- **Fix:** Nach dem Entschlüsseln den Dateinamen mit Gerät und Nummer aus dem Inhalt vergleichen, bei Abweichung `SegmentCodecException`. Den erwarteten Namen mit derselben Funktion bilden wie beim Schreiben.
- **Test:** Vorlage ab Zeile 460

## Fertig, wenn

Alle Tests dieser Runde grün sind, `flutter analyze` nichts meldet, `flutter test -r failures-only` ganz grün ist und `docs/agent/STAND.md` die Runde als fertig führt.
