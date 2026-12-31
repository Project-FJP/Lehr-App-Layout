# LernApp: Regeln für Coding-Agenten

Flutter-App `lernapp`, Offline-First, SQLCipher. `SPEC_V4.md` bestimmt das Verhalten. Antworte auf Deutsch.

## Kontext holen

`SPEC_V4.md` und `prompts/ABNAHME_SERIE_16_SCHRITTE.md` haben zusammen 120 KB. Hole nur den Teil, den du brauchst:

- `dart tool/kontext.dart 07`: alles für Schritt 07 (Auftrag, Hinweise, Spec-Teile, Signaturen)
- `dart tool/kontext.dart spec 2.5 3.1`: einzelne Spec-Teile
- `dart tool/kontext.dart api lib/core/fsrs`: öffentliche Signaturen ohne Rümpfe

Lies eine Quelldatei erst dann ganz, wenn du sie änderst oder ihr Rumpf zählt.

Weitere Dateien:
- `docs/agent/STAND.md`: vor jedem neuen Arbeitspaket lesen. Reihenfolge, offene Entscheidungen, bekannte Lücken.
- `docs/agent/auftraege/`: fertige Aufträge für die offenen Audit-Funde.
- `docs/agent/recherche/`: geprüfte Ergebnisse mit Quelle und Datum. Vor einer Websuche hier nachsehen.

## Prüfen

- Während der Arbeit: `flutter test -r failures-only <Testdatei>`
- Vor „fertig“: `flutter analyze` ohne Meldung, dann `flutter test -r failures-only`
- Zeilen mit `ERROR CORE sqlcipher` oder `ERROR CORE sqlite3Codec` in der Testausgabe sind erwartet. Sie kommen von Tests mit falschem Schlüssel.

## Verträge, die man leicht verletzt

- `*Utc` sind Unix-Sekunden, `*Ms` sind Millisekunden.
- Kein `DateTime.now()` in `lib/core/fsrs`, `lib/core/sync`, `lib/core/session` und `lib/core/games`. Zeit kommt als Parameter.
- `timestampUtc` eines neuen Events kommt aus `EventReplayEngine.resolveDeviceEventTimestamp`. Mehrere Events derselben Aktion liegen dadurch je 1 Sekunde auseinander.
- `lib/core/session`, `lib/core/games` und `lib/domain_pack` importieren kein Flutter, weil `dart run tool/content_linter.dart` sie ohne Flutter lädt.
- Neue Pakete, Änderungen an `SPEC_V4.md` und Push auf `main` nur nach Tuans Freigabe.
- Bei Fehlern zuerst ein roter Test, dann der Fix.
