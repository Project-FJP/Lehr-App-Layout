# Auftrag: Drei offene Nachaudit-Funde in der LernApp beheben

Du arbeitest im Repository `Project-FJP/Lehr-App-Layout` (Dart-Paket `lernapp`, Flutter, SQLCipher). Behebe genau die drei Funde unten und ergänze die fehlenden Regeln in `SPEC_V4.md`. `SPEC_V4.md` ist die Quelle der Wahrheit für das Verhalten.

Alle Angaben gelten für Commit `e442b98` auf `main`. Dort bestehen 50 von 50 Tests, und `flutter analyze` meldet nichts (geprüft mit Flutter 3.50.4 unter Linux). Alle drei Funde wurden auf diesem Stand mit Tests nachgestellt.

## Regeln

1. **Reihenfolge:** zuerst `SPEC_V4.md`, dann Fund 1, Fund 3 und Fund 2. Fund 2 baut auf Fund 3 auf.
2. **Je Fund:** Test schreiben, ausführen und rot sehen. Er muss an der beschriebenen Erwartung scheitern, nicht an einem Compilerfehler. Erst danach den Fix schreiben, bis der Test grün ist.
3. **Die Regel zu Fund 2 ist bestätigt** (Tuan, 31.12.2026). Setze sie wie beschrieben um.
4. **Bestehende Tests** nicht löschen, überspringen oder abschwächen. Einzige erlaubte Änderung ist die eine Zeile, die bei Fund 1 genannt ist.
5. **Umfang:** nur die genannten Dateien. Keine neuen Pakete, keine Änderung am Datenbankschema, kein Umbau nebenbei. Weitere Fehler nur melden.
6. **Kein `DateTime.now()`** in Replay und Applier. Passphrasen und Schlüssel dürfen nie in Fehlermeldungen oder Logs stehen.
7. **Kein Push, kein Pull Request und kein Merge ohne ausdrückliche Freigabe.** Lokale Commits auf einem eigenen Branch sind in Ordnung.
8. Falls `main` weiter ist als `e442b98`, prüfe zuerst jeden Fund neu. Zeilennummern können dann abweichen. Ist ein Fund schon behoben, melde das und lass ihn aus.

Neue Tests kommen nach `test/audit/nachaudit_offene_funde_test.dart`. Hilfsfunktionen für Zonen, Datenbanken und Events findest du als Vorlage in `test/audit/nachaudit_01_05_vor_schritt_06_test.dart`.

## Schritt 1: `SPEC_V4.md` ergänzen

**Teil 6.2, Punkt 2 (`BackupService`)**, neuer Unterpunkt:

> - **Pflicht zur Datenbank-Passphrase:** Im Portable-Modus ist `databasePassphrase` beim Export Pflicht. Beim Restore ist sie Pflicht, sobald das Ziel portabel ist oder das Backup `requires_passphrase_unlock = true` trägt. Fehlt sie oder ist sie leer, bricht der Vorgang mit `BackupVerificationException` ab, bevor eine Datei oder ein Schlüssel verändert wird. Jeder Export und jeder Restore öffnet die Datenbank vorher mit ihrem Schlüssel und prüft sie mit `PRAGMA integrity_check`.

**Teil 1.3, Content-Upsert-Vertrag**, neue Unterpunkte nach „Wiederkehrende Chunks“:

> - **Direkt archiviert ausgelieferte Chunks** (`status = 'archived'` im Paket): Ein vorhandener Lernstand wird `lifecycle_state = 'ARCHIVED'`, genau wie bei entfallenen Chunks. FSRS-Werte und Zähler bleiben unverändert.
> - **Umweg über `draft`:** Ein Wechsel nach `draft` ändert den `lifecycle_state` nicht. Ein archivierter Lernstand bleibt also `ARCHIVED`, ein aktiver behält seinen Zustand. Erst die Auslieferung als `active` reaktiviert einen archivierten Lernstand. Maßgeblich ist dabei `lifecycle_state = 'ARCHIVED'` und nicht der vorherige `micro_chunks.status`, damit auch `archived → draft → active` funktioniert.
> - **`updated_at_utc` läuft nie rückwärts:** Ein Content-Update setzt `user_progress_state.updated_at_utc` auf das Maximum aus dem gespeicherten und dem neuen Wert, da das Replay dieses Feld als Sperre gegen verspätete Events nutzt.

Die ersten beiden Regeln beschreiben, was der Code bereits tut. Sie brauchen keinen Fix, aber einen Test, der sofort grün sein darf: `active → draft` lässt den Lernstand vollständig unverändert.

Passe im Punkt „Wiederkehrende Chunks“ die Klammer „zuvor `micro_chunks.status = 'archived'`, erneut als …“ so an, dass sie dem Umweg über `draft` nicht widerspricht.

Trage hier auch die Regel zu Fund 2 ein. Ihr Wortlaut steht in Schritt 4.

## Schritt 2: Fund 1 (hoch), Backup ohne Datenbank-Passphrase

**Datei:** `lib/core/security/backup_service.dart`, Export ab Zeile 119 und Restore ab Zeile 492.

**Problem:** `databasePassphrase` ist im Portable-Modus optional. Fehlt sie, wird nur geprüft, ob die Datei leer oder unverschlüsselt ist.
- Der Export einer beschädigten Datenbank meldet Erfolg.
- Der Restore ersetzt eine intakte Datenbank ungeprüft, auch durch eine beschädigte oder eine mit unbekannter Passphrase.

**Rote Tests:**
1. Portabler Export einer beschädigten Datenbank ohne `databasePassphrase` wirft `BackupVerificationException`, und es entsteht keine Ausgabedatei.
2. Dasselbe mit einer intakten Datenbank.
3. Portabler Restore ohne `databasePassphrase` wirft `BackupVerificationException`. Die vorhandene Datenbank ist danach Byte für Byte gleich. Prüfe das mit einem intakten Backup und mit einem, dessen Datenbank auf 5000 Byte gekürzt ist. Das gekürzte Archiv musst du im Test selbst bauen, Vorlage ist `_writeAuthenticBackupArchive` in `test/core/security/backup_wipe_roundtrip_test.dart`.

**Zusätzlich, darf sofort grün sein:** Export und Restore mit richtiger Passphrase funktionieren, eine falsche wird abgelehnt, und der Host-Keyring wird im Portable-Modus nie gelesen oder beschrieben.

**Fix:**
- Fehlende und leere Passphrase im Portable-Modus ablehnen, bei Export und Restore. Der Parameter bleibt `String?`, weil der Standardmodus ihn nicht braucht.
- `verificationKey` ist danach nie mehr `null`. Mach ihn nicht-nullable und entferne die überflüssigen `null`-Prüfungen sowie `_sqlitePlaintextHeader` und `_startsWithBytes`, sonst meldet `flutter analyze` Warnungen. Die Prüfung auf eine leere Datei bleibt.

**Erlaubte Teständerung:** In `backup_wipe_roundtrip_test.dart` exportiert der Test „aborts export with BackupVerificationException when database key is missing unless requiresPassphraseUnlock is true“ im Abschnitt 3 (ab Zeile 540) portabel ohne Passphrase. Ergänze dort `databasePassphrase: dek`.

Dieser Fund deckt auch den zurückgestellten Befund MITTEL-4 ab.

## Schritt 3: Fund 3 (niedrig), Content-Update setzt die Replay-Sperre zurück

**Datei:** `lib/core/db/content_upserter.dart`, vier Stellen: Zeilen 236, 250, 261 und 329.

**Problem:** Alle vier `UPDATE user_progress_state` schreiben den Zeitstempel des Inhalts ungeprüft in `updated_at_utc`. Ist er älter als das letzte Event, sinkt der Wert. `EventReplayEngine.replayChunk` nutzt ihn mit `initialState` als Sperre und nimmt dann ein verspätetes Event an, das ein volles Replay bräuchte.

**Rote Tests:**
1. Je ein Fall für die vier Wege: `MAJOR`-Update, direkt archiviert, reaktiviert, im Snapshot entfallen. Nach einem Update mit älterem Zeitstempel ist `updated_at_utc` unverändert.
2. Folgefehler, mit `t0` als Startzeit:
   - `comprehension` bestanden bei `t0`, `srs_recall` Good bei `t0 + 600`
   - je ein `srs_recall` Again an Tag 1 bis 4, danach ist die Karte `LEECH_PAUSED`
   - `srs_recall` Good an Tag 10, wirkungslos, weil die Karte pausiert ist
   - Zustand speichern, dann `MAJOR`-Update mit Zeitstempel Tag 5
   - Jetzt trifft ein bestandenes `leech_rehab` von Tag 7 verspätet ein. `replayChunk` mit dem gespeicherten Zustand als `initialState` muss `ArgumentError` werfen.

   Heute wird das Event angenommen, und das Ergebnis weicht vom vollen Replay ab: `learningStepIndex` 0 statt 1 und `reps` 1 statt 2.

**Fix:** an allen vier Stellen `updated_at_utc = MAX(updated_at_utc, ?)`. `micro_chunks.updated_at_utc` bleibt, wie es ist.

## Schritt 4: Fund 2 (mittel), volles Replay verliert `ARCHIVED` und `needs_recheck`

> **Status der Regel: bestätigt** von Tuan am 31.12.2026.

**Datei:** `lib/core/sync/event_replay_engine.dart`, `replayChunk` ab Zeile 57, Startzustand in den Zeilen 113 bis 118.

**Problem:** Ohne `initialState` beginnt das Replay mit `INTRODUCED` und `needsRecheck = false`. Beide Angaben stammen aber aus Content-Updates und nicht aus Events. Nach einem vollen Replay ist eine archivierte Karte deshalb wieder `IN_SRS` und fällig, und die Markierung „neu prüfen“ ist weg.

**Regel für `SPEC_V4.md`, Teil 1.3, beim kanonischen Replay:**

> - **Inhaltliche Felder beim vollen Replay:** FSRS-Werte, Zähler und Fälligkeit entstehen ausschließlich aus den Events. Zwei Felder hängen zusätzlich vom Inhalt ab:
>   - **`ARCHIVED` folgt `micro_chunks.status`:** Bei `archived` ist das Ergebnis `ARCHIVED`. Bei `active` gilt der Zustand aus den Events. Bei `draft` bleibt ein gespeichertes `ARCHIVED` erhalten, sonst gilt der Zustand aus den Events.
>   - **`needs_recheck` bleibt bis zur nächsten bewerteten Abfrage:** Eine gespeicherte Markierung löscht nur ein `srs_recall`, das nach den Regeln aus Teil 3.4 wirksam ist und dessen `timestampUtc` größer ist als das gespeicherte `updated_at_utc`. Ältere, übersprungene und wirkungslose Events löschen sie nicht.
>   - `updated_at_utc` ist das Maximum aus dem gespeicherten Wert und dem Ergebnis des Replays.

Der Vergleich mit dem gespeicherten `updated_at_utc` entspricht der Sperre im inkrementellen Replay und kommt ohne neue Spalte aus. Bewusst akzeptierte Grenze: Liegt nach dem Content-Update schon ein späteres unbewertetes Event vor, löscht eine verspätet eintreffende Bewertung von davor die Markierung nicht. Schlimmstenfalls wird eine Karte einmal zu viel geprüft.

**Umsetzung:** Lass die Signatur und das Verhalten von `replayChunk` unverändert. Ergänze eine eigene Methode mit Pflichtparametern, damit kein Aufrufer die beiden Angaben vergessen kann:

```dart
UserProgressState replayFullChunk({
  required List<ReviewEvent> events,
  required Map<String, FsrsParameterSet> paramSetMap,
  required double targetRetention,
  required String chunkStatus,             // micro_chunks.status
  required UserProgressState? storedState, // null: noch kein Lernstand
})
```

- Die Methode bleibt rein und greift nicht auf die Datenbank zu.
- Das Löschen von `needsRecheck` entscheidet weiterhin der `ReviewEventApplier`. Setze die gespeicherte Markierung im Ablauf vor dem ersten Event ein, das neuer als `storedState.updatedAtUtc` ist, oder am Ende, falls es keines gibt. Baue die Löschregel nicht nach.
- Bei `storedState == null` gilt `needsRecheck = false`. `chunkStatus = 'archived'` ergibt auch dann `ARCHIVED`.
- Unbekannter `chunkStatus` oder ein `storedState` mit anderer `chunkId` wirft `ArgumentError`. Eine leere Event-Liste wirft wie bisher `ArgumentError`.
- Ergänze im Kommentar von `replayChunk`, dass es ohne `initialState` nur den Event-Anteil berechnet und für gespeicherte Lernstände `replayFullChunk` zu nutzen ist.

**Rote Tests:** Lege die Methode zuerst als Hülle an, die nur `replayChunk` aufruft. So scheitern die Tests an der Erwartung und nicht am Compiler. Die Fälle, die schon mit der Hülle bestehen, sind Gegenproben.
1. Gespeicherter Lernstand, Chunk danach archiviert: Das volle Replay ergibt `ARCHIVED`, die FSRS-Werte sind gleich.
2. `archived → draft`: bleibt `ARCHIVED`. `active → draft`: Zustand aus den Events. Status `active`: Zustand aus den Events.
3. `MAJOR`-Update, danach volles Replay mit denselben Events: `needsRecheck` bleibt `true`, das Ergebnis ist gleich dem gespeicherten Zustand. Ein zweites Replay auf dieses Ergebnis ändert nichts.
4. Markierung bleibt bei: neuem übersprungenem Event und verspäteter Bewertung mit älterem oder gleichem Zeitstempel wie `updated_at_utc`.
5. Neue Bewertung nach dem Update löscht die Markierung. Nutze dafür eine Karte mit `learningStepIndex >= 1`.
6. Die Reihenfolge der übergebenen Events ändert das Ergebnis nicht.

## Schritt 5: Abschluss

1. `flutter analyze`: keine Meldungen.
2. `flutter test`: die ganze Suite ist grün.
3. Melde dich mit folgendem Bericht und warte auf die Freigabe zum Push:
   - je Fund: roter Test mit Fehlermeldung, Fix mit Datei und Zeile, grüner Test
   - die Änderungen an `SPEC_V4.md` im Wortlaut
   - Ergebnis von `flutter analyze` und `flutter test` mit Anzahl der Tests
   - alles, was du nicht umgesetzt oder nicht geprüft hast

## Nicht Teil dieses Auftrags

Diese Punkte sind bekannt. Ändere sie nicht:
- Der Restore ist bei einem Absturz mitten im Dateitausch nicht abgesichert (MITTEL-5).
- `Again` im 10-Minuten-Schritt löscht `needsRecheck`, obwohl die Spec das nur ab `Hard` vorsieht (NIEDRIG-2, `review_event_applier.dart:276`).
- Inkrementelles Replay auf einen `ARCHIVED`-Zustand ignoriert Bewertungen, die ein volles Replay mitzählt. Ein bestehender Test legt das so fest.
- Nach einer Reaktivierung steht eine früher gemeisterte Karte auf `IN_SRS`, ein volles Replay ergibt `MASTERED`.
