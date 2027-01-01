# Auftrag: Runde A, vor Schritt 11

Behebe MITTEL-5, MITTEL-6, NIEDRIG-3 und NIEDRIG-2 aus dem Nachaudit. Voraussetzung: [Drei offene Funde](drei_offene_funde.md) sind umgesetzt. MITTEL-4 ist dort enthalten.

Fundstellen gelten für `e442b98` und können sich durch den vorherigen Auftrag verschieben. Prüfe jeden Fund zuerst neu.

## Regeln

1. Erst `SPEC_V4.md` ergänzen (Wortlaut unten, vor dem Commit von Tuan freigeben lassen), dann je Fund: roter Test, Fix, grüner Test.
2. Tests kommen nach `test/audit/nachaudit_runde_a_test.dart`. Vorlage ist [nachaudit_spaeter_test.dart.txt](nachaudit_spaeter_test.dart.txt). Übernimm nur die Tests dieser Runde und die Hilfen, die sie brauchen (Zeilen 1–164 und ab 528). Die Datei nie ganz übernehmen, sonst bleibt die Suite rot.
3. Bestehende Tests bleiben, wie sie sind. Keine neuen Pakete, kein Umbau nebenbei.
4. Schlüssel und Passphrasen stehen nie in Fehlermeldungen oder Logs.
5. Kein Push ohne Freigabe.

## MITTEL-5: Restore ist nicht absturzsicher

- **Dateien:** `lib/core/security/backup_service.dart:573-635`, `lib/core/security/wipe_service.dart:58-63`
- **Fehler:** Der neue Schlüssel wird vor dem Dateitausch gespeichert. Nach einem Absturz dazwischen passt kein gespeicherter Schlüssel zur Datenbank, oder sie fehlt. Scheitert das Löschen einer alten Nebendatei, gehen beide Datenbanken verloren. Der Wipe lässt Reste liegen.
- **Fix:**
  - Den neuen Schlüssel zuerst unter einem eigenen „ausstehend“-Eintrag im Keyring ablegen. Der alte Schlüssel bleibt, bis die neue Datenbank an ihrem Platz liegt.
  - Beim Start vor dem Öffnen der Datenbank einen unterbrochenen Restore erkennen und abschließen oder zurücknehmen.
  - Ein Fehler beim Aufräumen nach dem Tausch löst keinen Rollback aus.
  - Der Wipe löscht auch `.restore.tmp` und `.rollback.tmp`, jeweils auch für `-wal`, `-shm` und `-journal`, sowie den ausstehenden Schlüssel.
- **Tests:** Vorlage Zeilen 266–383. Der Fall „crash before the first keyring write“ ist schon vorher grün und muss es bleiben.
- **Zusätzlich testen:** Die Vorlage prüft nur, dass ein gespeicherter Schlüssel passt. Es fehlt ein Test, der nach dem Absturz die Wiederherstellung beim Start ausführt und die Datenbank danach mit `KeyringKeys.databaseKey` öffnet.
- **Spec, Teil 6.2, Punkt 2:** „Ein Restore ist absturzsicher: Zu jedem Zeitpunkt existiert eine vollständige Datenbank mit passendem Schlüssel im Keyring. Beim Start wird ein unterbrochener Restore vor dem Öffnen abgeschlossen oder zurückgenommen.“

## MITTEL-6: Schema-Version wird zurückgesetzt

- **Dateien:** `lib/core/db/schema_v1.dart:259`, aufgerufen in `lib/core/db/app_database.dart:128`
- **Fehler:** Jedes Öffnen setzt `user_version` auf 1, auch bei Version 2.
- **Fix:** Version zuerst lesen. Neuere Versionen mit einer eigenen Exception ablehnen, bevor etwas geschrieben wird. `user_version` nur bei einer neuen Datenbank setzen.
- **Test:** Vorlage ab Zeile 385. Ergänze die Erwartung, dass das Öffnen wirklich ablehnt, denn die Vorlage akzeptiert beides.
- **Spec, Teil 1.2:** „Beim Öffnen wird `user_version` zuerst gelesen. Ist sie höher als die der App, wird die Datenbank unverändert geschlossen und das Öffnen abgelehnt. Gesetzt wird sie nur bei einer neuen Datenbank oder am Ende einer Migration.“

## NIEDRIG-3: Teil der Passphrase in der Fehlermeldung

- **Datei:** `lib/core/db/app_database.dart:94-95`
- **Fix:** Enthält der Schlüssel ein NUL-Zeichen, vor dem Öffnen der Datei mit `DatabaseSecurityException` ohne den Wert ablehnen.
- **Test:** Vorlage ab Zeile 511.

## NIEDRIG-2: `needsRecheck` wird bei `Again` gelöscht

- **Datei:** `lib/core/fsrs/review_event_applier.dart:276`
- **Fix:** `needsRecheck: false` nur im `Again`-Zweig des Learning-Steps (`learningStepIndex == 0`) entfernen. Der gleiche Eintrag im regulären Recall (Zeile 316) bleibt, dort verlangt Teil 3.4 das Löschen.
- **Test:** Vorlage ab Zeile 483.

## Fertig, wenn

Alle Tests dieser Runde grün sind, `flutter analyze` nichts meldet, `flutter test -r failures-only` ganz grün ist und `docs/agent/STAND.md` die Runde als fertig führt.
