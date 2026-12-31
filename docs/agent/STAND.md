# Stand und Reihenfolge

Stand: 31.12.2026, Basis `e442b98`.

| Paket | Stand | Voraussetzung |
|---|---|---|
| Schritte 01–05 | fertig | |
| [Drei offene Funde](auftraege/drei_offene_funde.md) | offen | keine |
| Schritt 06 | Code und Test liegen bereit, Abnahme offen | keine |
| Schritte 07–09 | offen | 06 |
| Datenzugriff (Lücke 1) | offen, nicht in der Serie | 09, Entscheidung C |
| Schritt 10 | offen | Entscheidung A |
| [Runde A](auftraege/runde_a_vor_schritt_11.md) | offen | drei offene Funde |
| Schritte 11–14 | offen | Runde A |
| Schritt 15 | offen | Entscheidung D |
| Schritt 16 | offen | Lücken 1 bis 3 |
| [Runde B](auftraege/runde_b_vor_sync.md) | offen | vor dem Anbinden des Syncs |

## Offene Entscheidungen

Vorschläge, noch nicht von Tuan bestätigt.

- **A. Material-Paket (Schritt 10):** `package:flutter/material.dart` ist seit Flutter 3.50 veraltet. Jeder Import erzeugt in `flutter analyze` eine Meldung. Die Spezifikation verlangt null Meldungen, erlaubt aber keine weiteren Pakete. Vorschlag: `material_ui: ^1.14.0` in Teil 0.1 der Spezifikation und in `pubspec.yaml` aufnehmen.
- **B. Gemeisterte Karten (Schritt 06):** Teil 2.7 plant nur fällige Karten mit `IN_SRS`. Karten mit `MASTERED` haben ein Fälligkeitsdatum, kommen aber nie wieder dran. Vorschlag: fällige `MASTERED`-Karten wie fällige SRS-Karten behandeln. Der vorbereitete Code folgt bis dahin der Spezifikation.
- **C. Datenzugriff (Lücke 1):** Vorschlag: eigener Schritt 09b zwischen 09 und 10.
- **D. Studie Wen 2026 (Schritte 15 und 16):** Die zitierte Quelle ist ein Kongress-Abstract. Es gibt einen Volltext derselben Gruppe. Vorschlag: Zitat ersetzen, siehe [studien.md](recherche/studien.md).

## Lücken in der Serie

Kein Schritt liefert diese Teile, spätere Schritte setzen sie aber voraus.

1. **Datenzugriff.** Schritt 16 soll „alle Repositories“ verdrahten, aber kein Schritt erstellt sie. Es fehlen: Event anlegen, anwenden und zusammen mit dem Lernstand in einer Transaktion speichern, Profil und Merksätze lesen und schreiben, Kandidaten für `SessionQueueBuilder` laden, Module, Konzepte, Aufgaben und News einspielen. `ContentUpserter` schreibt nur `micro_chunks`. Außerdem legt niemand die Zeile `fsrs6_default_v1` in `fsrs_parameter_sets` an. Ohne sie scheitert jedes Event am Fremdschlüssel.
2. **Plattformordner.** `android/`, `ios/`, `windows/`, `macos/` und `linux/` fehlen, `flutter run` hat also kein Ziel. Anlegen mit `flutter create --platforms=windows,macos,linux,android,ios .` und danach prüfen, dass `pubspec.yaml`, `lib/` und `test/` unverändert sind.
3. **Native Seite des Keyrings.** `MethodChannelKeyringStore` ruft den Kanal `lernapp/keyring` auf, den keine Plattform beantwortet. Im Standardmodus lässt sich die Datenbank so nicht öffnen. Zum Ausprobieren reicht der Portable-Modus.
4. **DSGVO-Export.** `S-07` zeigt den Knopf für JSON und Markdown. Kein Schritt erstellt den Export.
5. **Zustand eines Konzepts.** Die Freischaltung braucht ihn, gespeichert wird nur der Zustand je Chunk. Die Ableitung fehlt in der Spezifikation.
6. **Links, Audio und Dateiauswahl.** Die erlaubten Pakete können keine URL öffnen, keinen Ton abspielen und keine Datei auswählen. Betroffen sind die Schritte 11, 13 und 16.
7. **Anmeldung bei Google.** Schritt 16 liest ein OAuth-Token aus dem Keyring. Kein Schritt holt oder erneuert es.
