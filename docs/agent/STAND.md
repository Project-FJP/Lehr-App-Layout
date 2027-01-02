# Stand und Reihenfolge

Stand: 2.1.2027, Basis `d5ad73e` mit den Korrekturen aus dem Gegenaudit 2A.

| Paket | Stand | Voraussetzung |
|---|---|---|
| Schritte 01–05 | fertig | |
| [Drei offene Funde](auftraege/drei_offene_funde.md) | fertig, PR #4 | |
| Schritt 06 | fertig, abgenommen am 2.1.2027. Das Gegenaudit 2A fand hier nur die Spec-Frage 2A-N5 | |
| Gegenaudit 2A (Schritte 01–06) | 2A-M1, 2A-N1 bis 2A-N4 und 2A-N7 behoben, Tests in `test/audit/gegenaudit_2a_test.dart`. 2A-N5 und 2A-N6 warten auf Tuan | keine |
| Schritt 07 | fertig | |
| Schritte 08–09 | offen | 07 |
| Schritt 09b (Datenzugriff) | offen | 09, Entscheidung zu 2A-N6 |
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

## Offen für Tuan

Zwei Stellen, an denen die Spec sich selbst widerspricht. Der Code bleibt, wie er ist, bis Tuan entscheidet.

1. **2A-N5: Interleaving und Reihenfolge der Kategorien.** Teil 2.7 erlaubt nie mehr als zwei Einzel-Karten desselben Konzepts hintereinander, sofern andere Konzepte verfügbar sind. Dieselbe Stelle legt die Planungsreihenfolge fest: Learning-Steps, dann SRS-Karten, dann Leech-Rehab, dann neue Chunks. `SessionQueueBuilder` sucht Alternativen nur in der laufenden Kategorie (`lib/core/session/session_queue_builder.dart:359-384`). Drei fällige Learning-Steps von Konzept A und eine SRS-Karte von Konzept B ergeben deshalb `a_step0, a_step1, a_step2, b_srs`. `docs/agent/schritte/06.md` sagt: „Die Reihenfolge der Kategorien geht vor.“ In der Spec steht das nicht. Vorschlag: den Satz in Teil 2.7 aufnehmen. Der Code bleibt dann, wie er ist.
2. **2A-N6: Reaktivierter Chunk ohne Review wird wieder gesperrt.** Teil 1.3 verlangt für einen archivierten Chunk, der zurückkommt: `last_review_utc IS NULL` → `'LOCKED'`. `lib/core/db/content_upserter.dart:244-251` setzt das so um. Teil 2.1 sagt dagegen: „Bereits freigeschaltete Chunks werden nie wieder gesperrt.“ Ein freigeschalteter, nie bewerteter Chunk, der aus dem Paket fällt und zurückkommt, bleibt deshalb gesperrt, bis die Freischaltung wieder läuft. Vorschlag: Schritt 09b ruft nach jedem `syncModuleSnapshot` `DagValidator.unlockConcepts` auf, und Teil 1.3 erwähnt das.

## Lücken in der Serie

Kein Schritt liefert diese Teile, spätere Schritte setzen sie aber voraus.

1. **Plattformordner.** `android/`, `ios/`, `windows/`, `macos/` und `linux/` fehlen, `flutter run` hat also kein Ziel. Anlegen mit `flutter create --platforms=windows,macos,linux,android,ios .` und danach prüfen, dass `pubspec.yaml`, `lib/` und `test/` unverändert sind.
2. **Native Seite des Keyrings.** `MethodChannelKeyringStore` ruft den Kanal `lernapp/keyring` auf, den keine Plattform beantwortet. Im Standardmodus lässt sich die Datenbank so nicht öffnen. Zum Ausprobieren reicht der Portable-Modus.
3. **DSGVO-Export.** `S-07` zeigt den Knopf für JSON und Markdown. Kein Schritt erstellt den Export.
4. **Links, Audio und Dateiauswahl.** Die erlaubten Pakete können keine URL öffnen, keinen Ton abspielen und keine Datei auswählen. Betroffen sind die Schritte 11, 13 und 16.
5. **Anmeldung bei Google.** Schritt 16 liest ein OAuth-Token aus dem Keyring. Kein Schritt holt oder erneuert es.
6. **Geräte-ID.** Jedes Event braucht eine `deviceId`. Nirgends steht, wo sie entsteht und gespeichert wird. Sie darf nicht im Backup liegen, sonst teilen sich nach einem Restore zwei Geräte dieselbe ID.
7. **Sync anbinden.** Segmente, Replay und Merge gibt es einzeln. Kein Schritt liest fremde Segmente ein und speichert das Ergebnis.
