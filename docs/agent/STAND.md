# Stand und Reihenfolge

Stand: 2.1.2027, Basis `d5ad73e` mit den Korrekturen aus dem Gegenaudit 2A.

| Paket | Stand | Voraussetzung |
|---|---|---|
| Schritte 01–05 | fertig | |
| [Drei offene Funde](auftraege/drei_offene_funde.md) | fertig, PR #4 | |
| Schritt 06 | fertig, abgenommen am 2.1.2027. Die Spec-Frage 2A-N5 ist entschieden | |
| Gegenaudit 2A (Schritte 01–06) | 2A-M1, 2A-N1 bis 2A-N4 und 2A-N7 behoben, Tests in `test/audit/gegenaudit_2a_test.dart`. 2A-N5 und 2A-N6 entschieden, 2A-N6 wird in Schritt 09b umgesetzt | keine |
| Schritt 07 | fertig | |
| Schritt 08 | Code und Tests liegen bereit, Abnahme offen | 07 |
| Schritt 09 | offen | 08 |
| Schritt 09b (Datenzugriff) | offen | 09 |
| Schritt 10 | offen | 09b |
| [Runde A](auftraege/runde_a_vor_schritt_11.md) | bereit | Korrekturen aus dem Gegenaudit 2A, denn beide ändern `restoreBackup` |
| Schritte 11–14 | offen | Runde A |
| Schritt 15 | offen | 14 |
| Schritt 16 | offen | 15, Lücken 1, 2 und 6 |
| [Runde B](auftraege/runde_b_vor_sync.md) | offen | vor dem Anbinden des Syncs |

## Entschieden

Tuan hat am 31.12.2026 vier Änderungen freigegeben. Sie stehen in `SPEC_V4.md` und in der Serie:

- UI-Code nutzt `package:material_ui/material_ui.dart`, nie `package:flutter/material.dart` (Teil 0.1).
- Fällige `MASTERED`-Karten werden wie SRS-Karten eingeplant (Teil 2.7).
- Schritt 09b liefert den Datenzugriff. Dazu gehört die Regel, wie sich der Zustand eines Konzepts aus seinen Chunks ergibt (Teil 2.1).
- Wen et al. 2026 wird nach dem begutachteten Artikel zitiert (Teil 7.1).

Franciszek hat am 2.1.2027 die zwei Widersprüche aus dem Gegenaudit 2A entschieden. Beides steht in `SPEC_V4.md`:

- **2A-N5:** Die Reihenfolge der Kategorien geht vor dem Interleaving (Teil 2.7). Der Code macht das schon so.
- **2A-N6:** Nach jedem Content-Import werden gesperrte Chunks in offenen Konzepten freigeschaltet, auch ganz neue (Teil 1.3 und 2.1). `ContentUpserter` bleibt unverändert, Schritt 09b setzt die Regel um. `DagValidator.unlockConcepts` allein reicht dafür nicht, siehe `docs/agent/schritte/09b.md`.

Franciszek hat am 2.1.2027 vier Ergänzungen zum Lernkonzept ausgewählt. Sie stehen in `SPEC_V4.md` und in der Serie:

- Memory mit offenen Karten, und Zuordnen allein macht eine Karte nicht `MASTERED` (Teil 2.4 und 3.4, Schritte 08 und 13).
- Mini-Feynman beginnt mit einem eigenen Satz (Teil 2.4, Schritte 09 und 13).
- Neue Karten fragen erst nach einer Vermutung (Teil 2.4, Schritt 13).
- Alltagsaufgabe, höchstens eine pro Sitzung (Teil 2.8, Schritte 09b, 10, 12 und 15).

## Lücken in der Serie

Kein Schritt liefert diese Teile, spätere Schritte setzen sie aber voraus.

1. **Plattformordner.** `android/`, `ios/`, `windows/`, `macos/` und `linux/` fehlen, `flutter run` hat also kein Ziel. Anlegen mit `flutter create --platforms=windows,macos,linux,android,ios .` und danach prüfen, dass `pubspec.yaml`, `lib/` und `test/` unverändert sind.
2. **Native Seite des Keyrings.** `MethodChannelKeyringStore` ruft den Kanal `lernapp/keyring` auf, den keine Plattform beantwortet. Im Standardmodus lässt sich die Datenbank so nicht öffnen. Zum Ausprobieren reicht der Portable-Modus.
3. **DSGVO-Export.** `S-07` zeigt den Knopf für JSON und Markdown. Kein Schritt erstellt den Export.
4. **Links, Audio und Dateiauswahl.** Die erlaubten Pakete können keine URL öffnen, keinen Ton abspielen und keine Datei auswählen. Betroffen sind die Schritte 11, 13 und 16.
5. **Anmeldung bei Google.** Schritt 16 liest ein OAuth-Token aus dem Keyring. Kein Schritt holt oder erneuert es.
6. **Geräte-ID.** Jedes Event braucht eine `deviceId`. Nirgends steht, wo sie entsteht und gespeichert wird. Sie darf nicht im Backup liegen, sonst teilen sich nach einem Restore zwei Geräte dieselbe ID.
7. **Sync anbinden.** Segmente, Replay und Merge gibt es einzeln. Kein Schritt liest fremde Segmente ein und speichert das Ergebnis.
