# Stand und Reihenfolge

Stand: 31.12.2026, Basis `e442b98`.

| Paket | Stand | Voraussetzung |
|---|---|---|
| Schritte 01–05 | fertig | |
| [Drei offene Funde](auftraege/drei_offene_funde.md) | offen | keine |
| Schritt 06 | fertig, abgenommen am 2.1.2027 | |
| Schritt 07 | fertig | |
| Schritte 08–09 | offen | 07 |
| Schritt 09b (Datenzugriff) | offen | 09 |
| Schritt 10 | offen | 09b |
| [Runde A](auftraege/runde_a_vor_schritt_11.md) | offen | drei offene Funde |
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

## Lücken in der Serie

Kein Schritt liefert diese Teile, spätere Schritte setzen sie aber voraus.

1. **Plattformordner.** `android/`, `ios/`, `windows/`, `macos/` und `linux/` fehlen, `flutter run` hat also kein Ziel. Anlegen mit `flutter create --platforms=windows,macos,linux,android,ios .` und danach prüfen, dass `pubspec.yaml`, `lib/` und `test/` unverändert sind.
2. **Native Seite des Keyrings.** `MethodChannelKeyringStore` ruft den Kanal `lernapp/keyring` auf, den keine Plattform beantwortet. Im Standardmodus lässt sich die Datenbank so nicht öffnen. Zum Ausprobieren reicht der Portable-Modus.
3. **DSGVO-Export.** `S-07` zeigt den Knopf für JSON und Markdown. Kein Schritt erstellt den Export.
4. **Links, Audio und Dateiauswahl.** Die erlaubten Pakete können keine URL öffnen, keinen Ton abspielen und keine Datei auswählen. Betroffen sind die Schritte 11, 13 und 16.
5. **Anmeldung bei Google.** Schritt 16 liest ein OAuth-Token aus dem Keyring. Kein Schritt holt oder erneuert es.
6. **Geräte-ID.** Jedes Event braucht eine `deviceId`. Nirgends steht, wo sie entsteht und gespeichert wird. Sie darf nicht im Backup liegen, sonst teilen sich nach einem Restore zwei Geräte dieselbe ID.
7. **Sync anbinden.** Segmente, Replay und Merge gibt es einzeln. Kein Schritt liest fremde Segmente ein und speichert das Ergebnis.
