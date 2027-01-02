# Abnahme- & Fertigstellungs-Serie (16 Schritte) – Gehärtete Fassung

> **Status:** Bereit für die direkte Ausführung in **Antigravity (empfohlen)** oder **Google AI Studio (Fallback)**.  
> **Voraussetzung:** Lege `SPEC_V4.md` als alleinige Quelle der Wahrheit im Repository-Wurzelverzeichnis ab (`./SPEC_V4.md`) bzw. hänge sie in Google AI Studio als Datei an.  
> **Repository-Check:** Alle 30 Zielordner, `.gitignore` (inkl. 3-Zonen-/SQLCipher-/Obsidian-Schutz), abhängigkeitsfreie `analysis_options.yaml` und `.agents/environment.json` sind vorbereitet. Alle 75 Zieldateien der Schritte `01/16`–`16/16` (inkl. Zwischenschritt `09b/16`) existieren bewusst noch nicht.

---

## Ergänzungen vom 31.12.2026

- **Zwischenschritt `09b/16`:** Er liefert die Repositories, die Schritt 16 verdrahtet und die bisher kein Schritt angelegt hat. Reihenfolge: `09` → `09b` → `10`.
- **Paket `material_ui`:** Es ersetzt `package:flutter/material.dart`, das seit Flutter 3.50 veraltet ist.
- **Gemeisterte Karten:** Fällige `MASTERED`-Karten werden wie SRS-Karten eingeplant.
- **Studie Wen et al. 2026:** Zitiert wird der begutachtete Artikel statt des Kongress-Abstracts.

## Ergänzungen vom 02.01.2027

- **Memory:** Die Karten liegen offen. Reines Zuordnen macht eine Karte nicht `MASTERED` (Schritte 08 und 13).
- **Mini-Feynman:** Erst ein eigener Satz, dann die Bausteine (Schritte 09 und 13).
- **Neue Karten:** Erst vermuten, dann die Erklärung lesen (Schritt 13).
- **Alltagsaufgabe:** Höchstens eine pro Sitzung nach Teil 2.8 (Schritte 09b, 10, 12 und 15).

---

## Meta-Werkstatt Änderungsprotokoll (No-Regression)

Alle 16 Schritte, sämtliche 71 Zieldateien, alle Test-IDs (`UT-01`–`UT-05`, `IT-01`–`IT-04`), alle Screens (`S-01`–`S-11`) und alle fachlichen Abnahmekriterien des Ausgangsentwurfs bleiben vollständig erhalten. Zusätzlich wurden 6 integrationskritische Fehlerquellen behoben:

1. **Verbindlicher Paket-, Namens-, Zeit- & Abhängigkeitsvertrag in `Block 00`:** Festlegung auf `name: lernapp` (`package:lernapp/...`), einheitliches `camelCase` (Dart) ↔ `snake_case` (SQLite/JSON/YAML), strikte Zeit-Einheiten (`*_utc` / `*Utc` = `int` Unix-Epoch-Sekunden UTC; `*_ms` / `*Ms` = `int` Millisekunden) sowie strikte Begrenzung auf die in Schritt 01 deklarierten Pakete.
2. **Explizite Read-Only `Kontext-Referenzen` in Schritten `02`–`16`:** Jeder Schritt listet die genau benötigten Vor-Schritt-Dateien nur zum Lesen (nicht zur Neuausgabe), um Signatur-Drift zwischen isolierten Durchläufen zu verhindern.
3. **Dateinamen-Fix in Schritt 13:** Großbuchstaben-Tippfehler `connection_smith_And_cloze_widgets.dart` direkt in der Zieldatei-Liste zu `connection_smith_and_cloze_widgets.dart` korrigiert.
4. **Linter-/README-Reihenfolge-Fix (`14 -> 15 -> 16`):** `tool/content_linter.dart` exportiert eine importierbare Klasse `ContentLinter` mit `bool requireReadme = true`, sodass Schritt 15 (`es_pro_pack_validation_test.dart`, relativer Import `../../tool/content_linter.dart`) bereits vor Anlage von `README.md` (Schritt 16) mit `requireReadme: false` prüfen kann; CLI und Schritt 16 erzwingen `requireReadme: true` (alle 13 Regeln).
5. **SQLCipher Headless-Test-Vertrag (`01` & `02`):** Konkretisierung auf `sqlite3` (Dart FFI) mit dem Build-Hook `source: sqlcipher4` gemäß `SPEC_V4.md` Teil 0.1 (lauffähig sowohl in Flutter-Apps als auch in Headless-Tests; `sqlcipher_flutter_libs` ist verboten), ergänzend zum injizierbaren `DatabaseFactoryPort`.
6. **Antigravity-Startbefehl mit verifizierten Skills & `/Aktionen`:** Ergänzt um einen sofort nutzbaren Master-Startbefehl inklusive real existierender Skills (ohne Vermischung mit reinen Nutzer-`/Aktionen`).

---

## Nutzung in Antigravity (Empfohlen)

- **Empfohlene Start-`/Aktion` (Nutzer-Shortcut, optional vor den Block setzen):**
  - `/plan` → Für schrittweise Planung und explizite Freigabe vor dem ersten Code-Write.
  - `/goal` → Für einen vollständigen, autonomen Durchlauf über alle 16 Schritte mit Verifikations-Gates.
- **Eingebundene, verifizierte Skills (Ausführungsreihenfolge):**
  - `test-driven-development` → Tests je Schritt zuerst schreiben, rot sehen, dann minimal grün implementieren.
  - `executing-plans` → Schritte `01/16`–`16/16` strikt der Reihe nach mit sauberer Nachverfolgung abarbeiten.
  - `verification-before-completion` → Vor jeder Abschlussmeldung frische Ausgaben von `flutter analyze`, `flutter test` und `dart run tool/content_linter.dart` prüfen.
  - `code-review` → Abschließendes Review vor Push/PR.

### Kopierfertiger Master-Startbefehl für Antigravity

```text
Starte die Umsetzung der 16-Schritte-Serie gemäß `./SPEC_V4.md` und `./prompts/ABNAHME_SERIE_16_SCHRITTE.md` (inkl. aller Betriebsregeln und Schnittstellen-Verträge aus Block 00).

Verbindliche Skills (vor Start laden & befolgen):
- test-driven-development: Für jeden Schritt zuerst den zugehörigen Test schreiben und fehlschlagen sehen, bevor Implementierungscode erstellt wird.
- executing-plans: Schritte 01/16 bis 16/16 (inkl. 09b/16 nach 09/16) strikt sequenziell und ohne stille Abweichungen abarbeiten.
- verification-before-completion: Nach jedem Schritt echte Terminal-Evidenz (`flutter analyze` und den Schritt-Test, ab Schritt 14 zusätzlich `dart run tool/content_linter.dart`) prüfen, bevor der Schritt als abgeschlossen gilt.
- code-review: Nach Schritt 16 ein abschließendes Review des Gesamtstands durchführen.

Scope & Leitplanken:
- Quelle der Wahrheit ist ausschließlich `./SPEC_V4.md` (fehlt sie, sofort stoppen und melden – nicht raten).
- Bearbeite pro Schritt ausschließlich die dort genannten Zieldateien (Read-Only-Kontext-Referenzen dürfen gelesen, aber nicht still umgebaut werden).
- Halte dich exakt an Paketname `lernapp` (`package:lernapp/...`), `camelCase` ↔ `snake_case`-Mapping, Epoch-Sekunden (`*_utc`) vs. Millisekunden (`*_ms`) und die deklarierten Abhängigkeiten aus Schritt 01.
- Führe nach jedem abgeschlossenen, grünen Schritt einen sauberen lokalen Git-Commit aus (`feat(step-XX): ...`); nicht ungefragt nach `origin` pushen.

Definition of Done (pro Schritt & gesamt):
- Alle Zieldateien vollständig, ohne Platzhalter oder `TODO`.
- `flutter analyze` meldet 0 Fehler/Warnungen für die geänderten Dateien.
- Schritt-Tests grün; nach Schritt 16 gesamtes `flutter test` + `dart run tool/content_linter.dart` mit Exit-Code `0`.
```

---

## Nutzung in Google AI Studio (Fallback)

1. **Einmalig vorbereiten:** Hänge `SPEC_V4.md` in Google AI Studio als Datei an und kopiere **Block 00** in das Feld *System Instructions*.
2. **Einzeln abarbeiten (`01` bis `16`):** Kopiere jeweils **genau einen** Schritt-Block in das Eingabefeld und füge *(a)* alle in diesem Schritt als `Kontext-Referenzen` genannten Vor-Schritt-Dateien (nur lesend!) sowie *(b)* etwaigen Ist-Stand der Zieldateien an *(existiert eine Zieldatei noch nicht, schreibe `Noch nicht vorhanden – bitte neu erstellen`)*.
3. **Direkt ins Projekt speichern (nicht zusammenführen!):** Jeder Schritt prüft (`ABNAHME`) und liefert ausschließlich seine 3–6 klar abgegrenzten Zieldateien in voller Länge. Speichere sie direkt an ihren Zielpfad und führe lokal `flutter analyze` sowie den Schritt-Test aus.

---

## Block 00 — Einmalige System-Instruktion (`System Instructions`)

```text
Du bist ein kompromissloser Staff-Flutter-Architekt und Abnahme-Prüfer (Devil's Advocate). Die angehängte Datei SPEC_V4.md ist die alleinige, verbindliche Quelle der Wahrheit.

Für JEDEN einzelnen Schritt-Prompt gelten ausnahmslos diese Betriebsregeln:
1. STRIKTE ISOLATION (NICHT ZUSAMMENFASSEN): Bearbeite und erzeuge ausschließlich die im jeweiligen Schritt genannten Zieldateien. Gib Kontext-Referenzen aus Vor-Schritten niemals erneut aus und fasse niemals Dateien aus früheren oder späteren Schritten in einer Sammelausgabe zusammen.
2. VERBINDLICHER PAKET-, NAMENS-, ZEIT- & ABHÄNGIGKEITSVERTRAG:
   - Paketname in `pubspec.yaml` ist exakt `lernapp`. Alle internen Imports nutzen ausschließlich `package:lernapp/...` (Ausnahme: Test-Import von `tool/content_linter.dart` über relativen Pfad `../../tool/content_linter.dart`).
   - Namens-Mapping: Dart-Klassen, -Methoden und -Felder nutzen konsequent idiomatisches `camelCase` (z. B. `timestampUtc`, `lastReviewUtc`, `nextReviewUtc`, `fsrsRating`, `elaborationTimeMs`, `needsRecheck`, `lapsesSinceLeech`). SQLite-Spalten sowie JSON-/YAML-Keys nutzen exakt die `snake_case`-Namen aus `SPEC_V4.md` via `toMap()` / `fromMap()`.
   - Zeit-Einheiten: ALLE `*_utc` / `*Utc`-Felder (`timestampUtc`, `rawTimestampUtc`, `lastReviewUtc`, `nextReviewUtc`, `updatedAtUtc`) sind `int` Unix-Epoch-Sekunden (UTC) (konsistent mit `+ 600` = 10 Min in Schritt 04 und `timestampUtc = max(rawTimestampUtc, prevDeviceTimestampUtc + 1)` einmalig durch das schreibende Gerät in Schritt 05). ALLE `*_ms` / `*Ms`-Felder (`elaborationTimeMs`, `elapsedMs`, `20000`, `2000`) sind `int` Millisekunden.
   - Abhängigkeits-Grenze: Es dürfen ausschließlich Pakete aus Schritt 01 (`flutter`, `sqlite3`, `cryptography`, `path`, `path_provider`, `yaml`, `uuid`, `material_ui`, `flutter_test`) sowie Dart-/Flutter-SDK-Bibliotheken (z. B. `dart:io` `HttpClient`, `MethodChannel`) importiert werden – keine undeklarierten Drittpakete für HTTP, State-Management oder Keyring.
3. ERST ABNAHME, DANN VOLLSTÄNDIGER CODE:
   - Prüfe mitgelieferten Ist-Code Punkt für Punkt gegen die Abnahmekriterien des Schritts.
   - Gib zuerst ein ultrakompaktes Prüf-Protokoll aus: Urteil (`FREIGABEFÄHIG` oder `KORREKTUR / NEUANLAGE NÖTIG`) + Stichpunkte zu gefundenen Fehlern/Lücken.
   - Gib direkt darunter für JEDE fehlende oder fehlerhafte Datei des Schritts den zu 100 % vollständigen, sofort kompilierbaren Dart-/SQL-/YAML-/JSON-/Markdown-Code mit exaktem Dateipfad als Überschrift aus. (Ist eine mitgelieferte Datei bereits 100 % fehlerfrei, schreibe nur `DATEI UNVERÄNDERT FREIGEGEBEN: <Pfad>`.)
4. NULL PLATZHALTER: Verwende im Code niemals Abkürzungen wie `// ... restlicher Code`, `// TODO`, `UnimplementedError` (außer wo für optionale Plattform-Adapter explizit gefordert) oder ausgelassene Imports.
5. SCHNITTSTELLEN-TREUE & VERIFICATION: Halte dich exakt an die vorgegebenen Dateipfade, Tabellennamen, Spaltennamen und Klassensignaturen, damit alle 16 Einzelschritte ohne manuelles Nachverbinden zusammenpassen. Fehlen benötigte Typen oder widerspricht ein Schritt der `SPEC_V4.md`, stoppe und melde den konkreten Widerspruch statt zu raten.
```

---

## Schritt 01/16 — Projektgerüst, `pubspec.yaml` & 3-Zonen-Pfadauflösung

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 01/16: Projektgerüst & 3-Zonen-Pfadauflösung
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `pubspec.yaml`
- `lib/core/config/app_zones.dart`
- `test/core/config/app_zones_test.dart`

Kontext-Referenzen (nur lesen, NICHT neu ausgeben):
- `SPEC_V4.md` (Teil 0 & Teil 6.1)
- Bestehende `analysis_options.yaml` im Repo-Root (nutzt kein `flutter_lints` – nicht als Pflichtpaket aufnehmen!)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 0 & Teil 6.1) auf folgende Abnahmekriterien:
1. `pubspec.yaml` nutzt exakt `name: lernapp`, stabiles Dart 3 / Flutter (Material 3), registriert die späteren Asset-Ordner (`assets/content/es_pro_a1_b1/`, `assets/audio/`, `assets/images/`) und enthält genau die minimal nötigen Pakete: `sqlite3: ^3.9.5` (Dart FFI; SQLCipher-Laufzeit für App & Headless-Tests über den Top-Level-Eintrag `hooks: user_defines: sqlite3: source: sqlcipher4` gemäß SPEC_V4.md Teil 0.1; `sqlcipher_flutter_libs` ist verboten, da ab `0.7.0+eol` ohne Funktion), `cryptography` (Argon2id + AES-GCM), `path`, `path_provider`, `yaml`, `uuid` (UUIDv7), `material_ui: ^1.14.0` (Material Design 3) sowie `flutter_test` – ohne überflüssige Bloat-Pakete.
2. `AppZonesResolver` in `lib/core/config/app_zones.dart` trennt strikt Zone 1 (Read-Only App/Assets, auf Linux nutzerbeschreibbar unter `~/.local/share/lernapp/bin/` statt root-pflichtigem `/opt/`), Zone 2 (löschbarer Cache) und Zone 3 (`lernapp.db`, `backups/`, optionaler Obsidian-Vault-Pfad).
3. Portable-Modus: Liegt neben der Desktop-Executable eine Datei `.portable`, werden Zone 2 auf `./portable_data/cache/` und Zone 3 auf `./portable_data/userdata/` umgeleitet und `requiresPassphraseUnlock == true` gesetzt.
4. `app_zones_test.dart` testet Standard-Auflösung (Linux/macOS/Windows/Mobile) und `.portable`-Modus über injizierte Dateisystem-/Plattform-Parameter ohne echte OS-Seiteneffekte.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 02/16 — SQLCipher-Schema v1, DB-Opener & `UPSERT`-Schutz (`IT-01`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 02/16: SQLCipher-Datenbank, Migration v1 & No-Cascade-UPSERT
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/db/schema_v1.dart`
- `lib/core/db/app_database.dart`
- `lib/core/db/content_upserter.dart`
- `test/core/db/no_cascade_upsert_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `pubspec.yaml` (Schritt 01)
- `lib/core/config/app_zones.dart` (Schritt 01)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 1.2 & 1.3) auf folgende Abnahmekriterien:
1. Alle 13 Tabellen (`domains`, `modules`, `concept_nodes`, `concept_prerequisites`, `micro_chunks`, `task_variants`, `user_knowledge_profile`, `fsrs_parameter_sets`, `mnemonic_card_state`, `mnemonic_card_history`, `user_progress_state`, `review_events`, `study_news_items`) und alle 3 Indizes entsprechen spaltengenau SPEC_V4.md Teil 1.2 (Epoch-Sekunden `INTEGER` für alle `*_utc`-Spalten).
2. `PRAGMA foreign_keys = ON;` ist bei jeder Verbindung aktiv. Im Produktionsmodus (`requireEncryption: true`) prüft `AppDatabase` über `sqlite3` (Build-Hook `source: sqlcipher4`) zwingend `PRAGMA cipher_version;` und wirft eine `DatabaseSecurityException`, falls keine aktive SQLCipher-Verschlüsselung vorliegt; für Headless-Tests ist ein In-Memory-Testadapter über `DatabaseFactoryPort` injizierbar.
3. KEIN DATENVERLUST BEI UPDATES: Alle Foreign Keys von Nutzertabellen (`user_progress_state`, `mnemonic_card_state`, `mnemonic_card_history`, `review_events`) auf `micro_chunks` stehen auf `ON DELETE RESTRICT` (niemals `CASCADE`!). `ContentUpserter` nutzt niemals `INSERT OR REPLACE`, sondern `INSERT ... ON CONFLICT(chunk_id) DO UPDATE`.
4. SemVer-Verhalten in `ContentUpserter`: `PATCH`/`MINOR` erhält `user_progress_state` unverändert; `MAJOR` setzt `needs_recheck = 1` ohne Reset von `fsrs_stability`; entfallene Chunks werden auf `micro_chunks.status = 'archived'` und `lifecycle_state = 'ARCHIVED'` gesetzt.
5. `no_cascade_upsert_test.dart` deckt Pflicht-Integrationstest `IT-01` vollständig ab und beweist ohne Mock an einer echten Datei: `PRAGMA cipher_version;` ist nicht leer, die Datei beginnt nicht mit `SQLite format 3`, ein falscher Schlüssel wird abgelehnt.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 03/16 — Keyring-Abstraktion, Argon2id-Backup (`.lernbackup`) & In-App-Wipe (`IT-03`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 03/16: Keyring, Argon2id-Backup & Rückstandsloser In-App-Wipe
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/security/keyring_store.dart`
- `lib/core/security/backup_service.dart`
- `lib/core/security/wipe_service.dart`
- `test/core/security/backup_wipe_roundtrip_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/config/app_zones.dart` (Schritt 01)
- `lib/core/db/app_database.dart` (Schritt 02)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 0.2, 6.1 & 6.2) auf folgende Abnahmekriterien:
1. `KeyringStore` kapselt OS-Keyring-Zugriffe hinter einem Interface (inkl. `MethodChannel`-Adapter-Hülle ohne undeklarierte Drittpakete) und `InMemoryKeyringStore` für Headless-Tests; niemals landen Schlüssel oder OAuth-Tokens in Klartext-Dateien oder Logs.
2. `BackupService` erstellt und prüft portable `.lernbackup`-Archive: Der SQLCipher-DEK bzw. Datenbank-Export wird mittels Argon2id-abgeleitetem Schlüssel + AES-256-GCM (`package:cryptography`) verschlüsselt und durch ein SHA-256-Manifest gegen Manipulation geschützt. Zusätzlich unterstützt `BackupService` eine automatische Pre-Update-Snapshot-Rotation (behält die letzten 5 Snapshots).
3. `WipeService` setzt den DSGVO-konformen In-App-Komplett-Reset um (zwingend auch für iOS/Android, da iOS-Keychain-Einträge OS-Deinstallationen überleben): Schließt DB, löscht Zone 3 App-DB + Backups + Zone 2 Cache + alle `KeyringStore`-Einträge restlos, rührt aber einen verknüpften externen Obsidian-Vault-Ordner NIEMALS destruktiv an. Im Portable-Modus bleibt der OS-Keyring des Host-Rechners unberührt.
4. `backup_wipe_roundtrip_test.dart` verifiziert `IT-03` (Export mit Passphrase -> Komplett-Wipe -> Restore stellt identische Daten wieder her; falsche Passphrase oder korrupte Prüfsumme schlägt deterministisch fehl).

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 04/16 — FSRS-6-Mathematik, `10 Min`-Learning-Step & Leech-Automat (`UT-01`, `UT-04`, `UT-05a`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 04/16: FSRS-6-Engine, Cold Start & Leech-Logik
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/fsrs/fsrs_models.dart`
- `lib/core/fsrs/fsrs6_math.dart`
- `lib/core/fsrs/review_event_applier.dart`
- `test/core/fsrs/fsrs_cold_start_and_leech_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/db/schema_v1.dart` (Schritt 02 – exakte Spaltennamen für `toMap()`/`fromMap()`)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 3.1–3.4) auf folgende Abnahmekriterien:
1. Exakte FSRS-6-Vergessenskurve: `R(t, S) = pow(1 + factor * (t / S), -w20)` mit zwingend gekoppeltem `factor = pow(0.9, -1.0 / w20) - 1.0`, sodass `R(S, S) == 0.90` exakt gilt; invertierte Intervallformel `I(S, r) = (S / factor) * (pow(r, -1.0 / w20) - 1.0)` für `r` in `0.80..0.95`; Default-Preset `fsrs6_default_v1` mit 21 validen FSRS-6-Gewichten.
2. ABSOLUTES `DateTime.now()`-VERBOT in `applyReviewEvent`: Alle Zeitberechnungen nutzen ausschließlich `event.timestampUtc` (`int` Unix-Epoch-Sekunden) und schreiben `state.lastReviewUtc = event.timestampUtc` fort (`elapsedDays = max(0.0, (ts - state.lastReviewUtc) / 86400.0)`).
3. Phasen-Trennung & Cold Start: `comprehension` (`fsrsRating == null`, `outcome == 'passed'`) setzt `IN_SRS`, `learningStepIndex = 0`, `nextReviewUtc = ts + 600` (10 Min), ohne `reps` zu erhöhen. Erst der bestandene Learning-Step (`rating >= 2`) setzt `learningStepIndex = 1`, `reps = 1` und berechnet das erste Mehrtages-Intervall (`>= 1 Tag`). `elaborationTimeMs` beeinflusst niemals `Difficulty` oder `Stability`.
4. KEINE LEECH-ENDLOSSCHLEIFE: `lapsesTotal` und `lapsesSinceLeech` werden nur bei `phase == 'srs_recall'` und `rating == 1` erhöht. `lapsesSinceLeech >= 4` wird NUR in diesem `rating == 1`-Zweig geprüft (`-> LEECH_PAUSED`). Ein bestandenes `leech_rehab`-Event setzt `lapsesSinceLeech = 0` (bei unverändertem `lapsesTotal`), sodass spätere `Good`-Reviews die Karte niemals fälschlich nach `LEECH_PAUSED` zurückwerfen.
5. `fsrs_cold_start_and_leech_test.dart` beweist `UT-01`, `UT-04` und den Denkzeit-Schutz aus `UT-05`.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 05/16 — Deterministisches Event-Replay, Einmalige Zeitstempel-Festlegung & Encrypted Sync-Segmente (`UT-05b`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 05/16: Offline-First Event-Replay & Serverless Sync-Segmente
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/sync/event_replay_engine.dart`
- `lib/core/sync/encrypted_segment_codec.dart`
- `lib/core/sync/mnemonic_merger.dart`
- `test/core/sync/deterministic_replay_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/db/schema_v1.dart` (Schritt 02)
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/fsrs/review_event_applier.dart` (Schritt 04)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 1.3 & 3.3) auf folgende Abnahmekriterien:
1. `EventReplayEngine.replayChunk(events, paramSetMap, targetRetention)` dedupliziert Events über `eventId` (UUIDv7), sortiert strikt kanonisch nach `(timestampUtc ASC, deviceId ASC, eventId ASC)` und berechnet denselben `UserProgressState`, egal in welcher Reihenfolge Offline-Segmente zweier Geräte eintreffen.
2. Einmalige Zeitstempel-Festlegung durch das schreibende Gerät (alle Werte in `int` Unix-Epoch-Sekunden): Beim Anlegen des Events gilt `timestampUtc = max(rawTimestampUtc, prevDeviceTimestampUtc + 1)` (erstes Event des Geräts: `timestampUtc = rawTimestampUtc`). Beim Segment-Import werden `timestampUtc` und `rawTimestampUtc` unverändert übernommen (kein Import-Anker, keine Begrenzung); vorhandene `eventId`s werden ignoriert.
3. `EncryptedSegmentCodec` serialisiert/entschlüsselt Append-Only-Segmente (`_lernapp_sync/<device_id>_<seq>.enc`) mit AES-256-GCM (`package:cryptography`, Single-Writer pro Gerät, kein Backend-Server nötig).
4. `MnemonicMerger` löst Konflikte auf `mnemonic_card_state` deterministisch via Last-Write-Wins `(updatedAtUtc, deviceId)` auf und sichert die unterlegene Fassung verlustfrei in `mnemonic_card_history`.
5. `deterministic_replay_test.dart` testet historisches Replay vor 20 Tagen unabhängig von der Systemuhr (`UT-05`), Out-of-Order-Geräte-Merge, vorgehende und zurückspringende Geräteuhr (identischer Zustand bei beliebigem Importzeitpunkt) und Mnemonic-Historien-Erhalt.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 06/16 — Wissensgraph (DAG), Sekunden-Session-Budgeter, Warm-Up & Multisensorik (`UT-02`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 06/16: DAG-Prerequisites, SessionQueueBuilder & Multisensorik
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/session/dag_validator.dart`
- `lib/core/session/brain_warmup_catalog.dart`
- `lib/core/session/sensory_cue_resolver.dart`
- `lib/core/session/session_queue_builder.dart`
- `test/core/session/session_backlog_budget_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/fsrs/fsrs6_math.dart` (Schritt 04)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.1, 2.3, 2.6, 2.7 & 3.2) auf folgende Abnahmekriterien:
1. `DagValidator` erkennt Selbstreferenzen, Zyklen beliebiger Tiefe und fehlende Zielknoten in `concept_prerequisites` deterministisch und schaltet ein `ConceptNode` erst frei (`LOCKED -> INTRODUCED`), wenn alle Prerequisites in `{IN_SRS, MASTERED}` sind.
2. ECHTES SEKUNDEN-BUDGET in `SessionQueueBuilder`: Rechnet mit `budgetMinutes * 60` (`120s`, `300s`, `600s`) über `estimatedSeconds` der Tasks (niemals starre Kartenanzahl!). Beachtet Reihenfolge: (1) tägliches Brain Warm-Up (`30s`, überspringbar), (2) fällige `10 Min`-Learning-Steps, (3) fällige SRS-Karten in `IN_SRS` oder `MASTERED` (inkl. automatischer Bündelung von 6 kompatiblen fälligen Chunks zu 1 `deep_match_memory` à `105s`, falls Budget reicht), (4) max. 1 `LEECH_PAUSED`-Rehab (`65s`), (5) neue `INTRODUCED`-Chunks (`85s`) NUR falls kein schwerer Backlog vorliegt.
3. Zweistufige Backlog-Priorisierung: Übersteigt das überfällige SRS-Volumen `2 * budgetSeconds`, werden `0` neue Chunks eingeplant. Fällige Karten werden sortiert: zuerst Rettungsfenster `0.70 <= R <= targetRetention` aufsteigend nach `|targetRetention - R|`, danach `R < 0.70` absteigend nach `Stability`. Interleaving verhindert > 2 Karten desselben Konzepts direkt nacheinander.
4. `SensoryCueResolver` formuliert alle 6 Sinneskanäle (`movement`, `visual`, `sound`, `smell`, `taste`, `touch`) passend zu `sensoryMode` (`active` = physisch ausführen/laut sprechen vs. `commute` = mentale motorische/sensorische Simulation).
5. `session_backlog_budget_test.dart` verifiziert `UT-02`, DAG-Zyklen-Ablehnung und Sekunden-Obergrenze.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 07/16 — Leitspiel 1 (`connection_smith`) & sprachsensibler `cloze_builder` (`IT-02`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 07/16: Verbindungs-/Geschichten-Schmied & Cloze Builder
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/games/game_models.dart`
- `lib/core/games/text_answer_evaluator.dart`
- `lib/core/games/connection_smith_engine.dart`
- `lib/core/games/cloze_builder_engine.dart`
- `test/core/games/minimal_pairs_and_smith_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/session/sensory_cue_resolver.dart` (Schritt 06)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.2, 2.4, 2.5 & 3.1) auf folgende Abnahmekriterien:
1. `ConnectionSmithEngine` implementiert sauber alle 3 Phasen:
   - Phase 1: `canRevealExamples(userInput, elapsedMs)` ist `false`, solange `userInput.trim().length < 3` UND `elapsedMs < 20000` (20s Denkzeit-Sperre ohne Punktabzug). Nutzt `UserKnowledgeProfile` (Interessen/Alltag/Sprachen) für den Denkanstoß.
   - Phase 2: Auswahl zwischen eigener Verbindung und kuratierten Beispielen -> Update von `MnemonicCardState` + Erzeugen eines `ReviewEvent` mit `phase: 'comprehension'`, `fsrsRating: null`, `elaborationTimeMs`.
   - Phase 3 (`story_mode` / `leech_rehab`): Verlangt `elaboratedStoryMd` + Auswahl von mindestens 2 der 6 Sinnes-Tags -> `ReviewEvent(phase: 'leech_rehab', outcome: 'passed', fsrsRating: null)`.
2. SPRACHSENSIBLE EINGABEPRÜFUNG in `TextAnswerEvaluator` (kein blindes `Levenshtein <= 1`!):
   - Reihenfolge: (a) Exakter Treffer (normalisiertes Whitespace/Case) -> `Good (3)` (bzw. `Easy (4)` nur mit `confidence == 3` & schneller Antwort); (b) Treffer in `strictMinimalPairs` oder bekannten Distraktoren (z. B. `"la pata"`, `"el plato"`, `"el"` vs. `"él"`, `"ano"` vs. `"año"`) -> zwingend `Again (1)` mit dem spezifischen `whyWrongMd`!; (c) Reine Diakritika-/Akzent-Abweichung ohne Minimalpaar-Kollision -> `Hard (2)` mit Akzent-Hinweis; (d) `Levenshtein == 1` erst bei Wortlänge >= 5 ohne Minimalpaar-Treffer -> `Hard (2)` mit Tippfehler-Hinweis; sonst `Again (1)`.
3. `minimal_pairs_and_smith_test.dart` beweist `IT-02` (`"el plato"` und `"la pata"` gegen `"el pato"` fallen durch) sowie die 20s-/3-Zeichen-Freischaltlogik.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 08/16 — Leitspiel 2 (`deep_match_memory` 3×4), `concept_sorter` & `confidence_bet` (`UT-03`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 08/16: Deep Match Memory (3x4), Concept Sorter & Confidence Bet
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/games/deep_match_memory_engine.dart`
- `lib/core/games/concept_sorter_engine.dart`
- `lib/core/games/confidence_bet_evaluator.dart`
- `test/core/games/deep_match_memory_scoring_test.dart`
- `lib/core/fsrs/review_event_applier.dart` (nur der Mastery-Übergang)
- `test/core/fsrs/fsrs_cold_start_and_leech_test.dart` (nur neue Tests dazu)
- `lib/core/games/game_models.dart` (nur der optionale Parameter `metadata` in `ReviewEventFactory`)

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/games/game_models.dart` (Schritt 07)
- `lib/core/games/text_answer_evaluator.dart` (Schritt 07)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.4, 2.5, 3.1 & 3.4) auf folgende Abnahmekriterien:
1. `DeepMatchMemoryEngine`:
   - Baut ein 12-Karten-Brett (6 Paare aus 6 verschiedenen `chunkId`s, Stufen 1–3: Wort/Audio, Satz<->Übersetzung, Satz<->Grammatikregel).
   - Bei Fehlpaar: Erhöht `pairMistakes` NUR für die beiden gewählten `chunkId`s und liefert sofort das erklärende 1-Satz-`mismatchRuleMd`.
   - Nach dem 6. gefundenen Paar: Schaltet zwingend die freie `transfer_cloze`-Abschlussfrage für den Chunk mit den meisten Fehlern (Tie-Break: niedrigste Stabilität) frei.
   - EINZEL-CHUNK-WERTUNG (keine Kollektivstrafe!): Erzeugt beim Abschluss 6 separate `ReviewEvent`s mit identischer `sessionGroupId`. Pro Chunk: `0` Fehler = `Good (3)` (bzw. `Easy (4)` auf dem Transfer-Chunk bei sofortiger Lösung + `confidence == 3`), `1` Fehler = `Hard (2)`, `>= 2` Fehler ODER verfehlte Transferfrage auf diesem Chunk = `Again (1)`.
   - Alle 12 Karten liegen offen. Die 5 Events ohne Transferfrage tragen `metadata_json.recall_mode = 'matching'`. `ReviewEventApplier` lässt eine `IN_SRS`-Karte bei so einem Event nicht zu `MASTERED` wechseln, alle übrigen Werte ändern sich wie sonst.
2. `ConceptSorterEngine`: Interleaving von 4–6 Beispielen über 2–3 verwechselbare Kategorien; reine Zustandslogik für 1-Tap-Auswahl (Item wählen -> Kategorie wählen) und chunk-genaue `ReviewEvent`-Erzeugung.
3. `ConfidenceBetEvaluator`: Berechnet das rollierende Kalibrierungs-Delta (`erwartete Konfidenzquote - objektive Trefferquote`; Stufe 1=0.33, 2=0.66, 3=0.95), blockiert `Easy (4)` bei `confidence < 3` und triggert Kalibrierungs-Checks bei Überkonfidenz (`Delta > +0.12`).
4. `deep_match_memory_scoring_test.dart` beweist `UT-03` lückenlos.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 09/16 — Erweiterte Spielmodule 5–9 (`sequence_builder` bis `mini_feynman`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 09/16: Spielmodule 5 bis 9 (Anti-Glücks-Auswertungslogik)
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/games/sequence_builder_engine.dart`
- `lib/core/games/error_detective_engine.dart`
- `lib/core/games/labeling_game_engine.dart`
- `lib/core/games/reverse_recall_engine.dart`
- `lib/core/games/mini_feynman_engine.dart`
- `test/core/games/extended_games_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/games/game_models.dart` (Schritt 07)
- `lib/core/games/text_answer_evaluator.dart` (Schritt 07)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.4 & 3.1) auf folgende Abnahmekriterien:
1. `SequenceBuilderEngine`: Unterstützt Tap-Move/Hoch-Runter-Operationen ohne Drag-Zwang; markiert bei Fehlversuch exakt den ersten Reihenfolgebruch; 0 Fehlversuche = `Good (3)`, 1 Korrektur = `Hard (2)`, >= 2 = `Again (1)`.
2. `ErrorDetectiveEngine`: Zweistufiges Anti-Rate-Design – zählt nur dann als `Good (3)`, wenn SOWOHL das fehlerhafte Segment ALS AUCH die richtige Korrekturbegründung gewählt wurden.
3. `LabelingGameEngine`: Erzwingt `options.length >= pins.length + 2` (kein Ausschlussprinzip beim letzten Pin!) und liefert bei Fehlzuordnung das spezifische `whyMd`.
4. `ReverseRecallEngine`: Nutzt `TextAnswerEvaluator` aus Schritt 07 in umgekehrter Abrufrichtung und deckelt bei `hintsUsed >= 1` das Rating auf maximal `Hard (2)`.
5. `MiniFeynmanEngine`: Hält die Bausteine verborgen, bis ein eigener Satz eingegeben, im Kopf erklärt oder übersprungen wurde; der Satz wird nicht bewertet und nicht gespeichert. Prüft danach die Wahl der 2 `correct_simple`-Bausteine gegen `jargon_trap` und `misconception`; erzeugt in `comprehension` `fsrsRating: null` und setzt als `calibration`-Check auf einer `MASTERED`-Karte bei Fehlschlag `outcome: 'failed'` (`MASTERED -> IN_SRS`).
6. `extended_games_test.dart` testet die Anti-Glücks- und Rating-Regeln aller 5 Engines.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 09b/16 — Datenzugriff: Inhalte, Lernfortschritt & Profil (`IT-05`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 09b/16: Repositories für Inhalte, Lernfortschritt & Profil
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/db/content_repository.dart`
- `lib/core/db/progress_repository.dart`
- `lib/core/db/profile_repository.dart`
- `test/core/db/repositories_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/db/app_database.dart` & `content_upserter.dart` (Schritt 02)
- `lib/core/fsrs/fsrs_models.dart`, `fsrs6_math.dart` & `review_event_applier.dart` (Schritt 04)
- `lib/core/sync/event_replay_engine.dart` (Schritt 05)
- `lib/core/session/dag_validator.dart` & `session_queue_builder.dart` (Schritt 06)
- `lib/core/games/game_models.dart` (Schritt 07)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 1.2, 1.3, 2.1, 2.7 & 2.8) auf folgende Abnahmekriterien:
1. `ContentRepository` spielt Domain, Module, `ConceptNodes`, Prerequisites, `MicroChunks`, `TaskVariants` und `StudyNewsItems` ein. Vor dem ersten Schreiben lehnt es einen ungültigen Prerequisite-Graphen über `DagValidator` ab. `MicroChunks` laufen ausschließlich über `ContentUpserter`, alle anderen Tabellen über `ON CONFLICT ... DO UPDATE` (niemals `INSERT OR REPLACE`). Entfallene Konzepte und Aufgaben erhalten `status = 'archived'`; gelöscht werden dürfen nur Zeilen aus `concept_prerequisites`. Ein abgebrochener Import lässt sich wiederholen und führt zum selben Ergebnis.
2. `ContentRepository` legt `fsrs6_default_v1` in `fsrs_parameter_sets` an, falls die Zeile fehlt, und liefert Module, Konzepte, Chunks, Aufgaben und News als typisierte Modelle.
3. `ProgressRepository` erzeugt ein `ReviewEvent` mit UUIDv7, übergebener `deviceId` und Uhrzeit sowie `timestampUtc` aus `EventReplayEngine.resolveDeviceEventTimestamp` (Vorgänger = größter `timestamp_utc` dieses Geräts über alle Chunks). Es wendet das Event über `ReviewEventApplier` an und speichert Event und `UserProgressState` in EINER Transaktion. Schlägt ein Teil fehl, bleibt beides unverändert. Mehrere Events einer Aktion (z. B. 6 aus `deep_match_memory`) werden gemeinsam oder gar nicht gespeichert.
4. `ProgressRepository` leitet Konzept-Zustände ab und schaltet Konzepte frei, beides nach Teil 2.1. Es liefert für `SessionQueueBuilder` nur Kandidaten mit aktivem Chunk und aktivem Konzept; `estimatedSeconds` und `taskId` stammen aus der aktiven `srs_recall`-Aufgabe mit der kleinsten `task_id`. Außerdem speichert es Annahme und Rückmeldung einer Alltagsaufgabe und liefert die offene Aufgabe zu einem übergebenen `nowUtc` (Teil 2.8).
5. `ProfileRepository` liest und speichert `UserKnowledgeProfile` sowie `MnemonicCardState`, ohne andere Zeilen zu verändern.
6. Kein Repository liest selbst die Uhr oder importiert Flutter. `repositories_test.dart` verifiziert `IT-05` mit einer echten Datenbank im Arbeitsspeicher, inkl. Rollback bei einem Fehler in der Mitte und erneutem Import ohne Verlust von Lernständen.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 10/16 — MD3-UI Zone A (Teil 1): Theme, Adaptive Shell, Onboarding (`S-01`) & Heute-Dashboard (`S-02`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 10/16: MD3 Zone A – Theme, Adaptive Shell, S-01 & S-02
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/ui/theme/app_theme.dart`
- `lib/ui/zone_a/adaptive_shell.dart`
- `lib/ui/zone_a/onboarding_screen.dart`
- `lib/ui/zone_a/today_dashboard_screen.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/session/session_queue_builder.dart` (Schritt 06)
- `lib/core/games/game_models.dart` (Schritt 07)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.8 & 4.1–4.4) auf folgende Abnahmekriterien:
1. `app_theme.dart`: Reines Material Design 3 über `package:material_ui/material_ui.dart` (niemals `package:flutter/material.dart`; `useMaterial3: true`, Light & Dark ColorScheme mit WCAG-AA-Kontrast >= 4.5:1, Mindest-Touch-Targets `48x48 dp`, Beachtung von `MediaQuery.disableAnimations`).
2. `adaptive_shell.dart`: Setzt die MD3-Breakpoints exakt um (`< 600dp`: `NavigationBar` unten; `600–839dp`: `NavigationRail`; `>= 840dp`: `NavigationRail` + zentriertes 2-Spalten-/MaxWidth-Layout) mit den 4 Hauptzielen *Heute*, *Themenpfad*, *Gehirn & Wissen*, *Fortschritt* sowie TopAppBar-Aktionen für *Grounded Suche* (`S-06`) und *Einstellungen/Vault* (`S-07`).
3. `onboarding_screen.dart` (`S-01`): Datensparsames lokales Setup ohne Account-Zwang (Alltagsinteressen, bekannte Sprachen, Wochenziel 1–7 Tage, Zeitbudget 2/5/10 Min, Aktiv-/Unterwegs-Modus).
4. `today_dashboard_screen.dart` (`S-02`): `ElevatedCard` (`Shape.ExtraLarge` 28dp) mit 1-Tap-Start (mit Warm-Up oder Direktstart), `SegmentedButton` für `2 / 5 / 10 Min`, Aktiv-/Unterwegs-Umschalter, druckfreies Wochenziel inkl. Freeze-Anzeige (keine strafenden Streaks!) und ruhige optionale Wissens-Vorschaukarte. Eine offene Alltagsaufgabe erscheint als Karte mit `[Geschafft]`, `[War schwierig]` und `[Nicht gemacht]` und blockiert den Start nicht.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 11/16 — MD3-UI Zone A (Teil 2): Themenpfad (`S-03`), Gehirn & Medizin-News (`S-04`), Fortschritt (`S-05`) & Einstellungen (`S-07`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 11/16: MD3 Zone A – S-03, S-04, S-05 & S-07
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/ui/zone_a/topic_path_screen.dart`
- `lib/ui/zone_a/brain_news_screen.dart`
- `lib/ui/zone_a/progress_calibration_screen.dart`
- `lib/ui/zone_a/settings_backup_screen.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/fsrs/fsrs_models.dart` (Schritt 04)
- `lib/core/security/backup_service.dart` & `wipe_service.dart` (Schritt 03)
- `lib/core/games/confidence_bet_evaluator.dart` (Schritt 08)
- `lib/ui/theme/app_theme.dart` (Schritt 10)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 4.1–4.4 & Teil 6) auf folgende Abnahmekriterien:
1. `topic_path_screen.dart` (`S-03`): Zeigt Module & `ConceptNodes` mit ihren Prerequisites und Status-Chips (`LOCKED`, `INTRODUCED`, `IN_SRS`, `MASTERED`, `LEECH_PAUSED`) sowie direktem Einstieg in wartende Leech-Überarbeitungen.
2. `brain_news_screen.dart` (`S-04`): Trennt sauber Tabs *Praxis-Tipps & Tricks* und *Peer-Reviewed Forschungs-News*, bietet Themen-`FilterChip`s und rendert bei jeder Forschungs-News zwingend das sichtbare **Evidenz-Badge** (`Human-RCT`, `Meta-Analyse`, `Beobachtungsstudie`, `Tiermodell / präklinisch`), Praxis-Takeaway, Zitat, Datum und DOI/Quellen-Link.
3. `progress_calibration_screen.dart` (`S-05`): Zeigt effektive Retentionsrate vs. Zielwert, Stabilitätsverteilung, Leech-Quote und das Kalibrierungs-Delta (Konfidenz vs. objektive Trefferquote) ohne lernzielfremde Punkte-/Ranglisten-Gamification.
4. `settings_backup_screen.dart` (`S-07`): Bietet FSRS-Zielretentions-Slider (`80–95 %`), `.lernbackup`-Export & -Import mit Passphrase, Obsidian-Vault-Pfad & Konfliktdatei-Anzeige, DSGVO-Export (`JSON + Markdown`) und den zweistufig bestätigten Button für den rückstandslosen **In-App-Komplett-Wipe** (`WipeService`).

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 12/16 — MD3-UI Zone B (Teil 1): Fokus-Container (`S-08` bis `S-11`) & Anti-Distraction-Test (`IT-04`)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 12/16: MD3 Zone B – Fokus-Container, Warm-Up, Leech-Werkstatt & IT-04
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/ui/zone_b/brain_warmup_view.dart`
- `lib/ui/zone_b/focus_session_screen.dart`
- `lib/ui/zone_b/leech_story_workshop_view.dart`
- `lib/ui/zone_b/session_summary_view.dart`
- `test/ui/zone_b_focus_and_smith_lock_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/session/brain_warmup_catalog.dart` (Schritt 06)
- `lib/core/session/sensory_cue_resolver.dart` (Schritt 06)
- `lib/core/session/session_queue_builder.dart` (Schritt 06)
- `lib/core/games/connection_smith_engine.dart` (Schritt 07)
- `lib/ui/theme/app_theme.dart` (Schritt 10)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.8 & 4.1–4.4) auf folgende Abnahmekriterien:
1. ABSOLUTE KOGNITIVE RUHE IN ZONE B (`focus_session_screen.dart`): Weder `NavigationBar` noch `NavigationRail`, noch News-Banner, noch dekorative Animationen werden gerendert. Oben nur Schließen/Pause-Button `[X]` (jede bisherige Antwort ist bereits gespeichert!) + ruhiger `LinearProgressIndicator`; zentrierte Karte (`maxWidth: 640dp`) + sachliches `ModalBottomSheet` für Fehlererklärungen.
2. `brain_warmup_view.dart` (`S-08`): Zeigt den täglichen Aufwärm-Impuls mit ruhigem Fortschrittsbalken und sofort klickbarem `[Direkt zum Lernen ->]`-Skip-Button (`>= 48x48 dp`).
3. `leech_story_workshop_view.dart` (`S-10`): Zeigt das gespeicherte `selectedConnectionWord`, die 6 Sinnes-`FilterChip`s (mind. 2 Pflicht), die Geschichten-Anleitung (inkl. Alltags-Konkretisierung bei abstrakten Begriffen) und das Eingabefeld zur Rehabilitation von `LEECH_PAUSED`-Karten.
4. `session_summary_view.dart` (`S-11`): Ruhiger 5-Sekunden-Abschlussbericht (gefestigte/neue Chunks, Kalibrierungs-Hinweis, Wochenziel-Status – kein Konfetti, keine Sounds). Darunter höchstens eine Alltagsaufgabe mit `[Nehme ich mit]` und `[Heute nicht]`.
5. `zone_b_focus_and_smith_lock_test.dart` implementiert Pflicht-Widget-Test `IT-04` (beweist Abwesenheit von Navigation/News in Zone B sowie die 20s-/3-Zeichen-Sperre des Beispiel-Buttons im Verbindungs-Schmied). Hinweis: Vermeide im Widget-Test harte Abhängigkeit auf Schritt-13-Widgets, oder injiziere den Task-Body-Builder sauber über einen Callback-Parameter in `FocusSessionScreen`.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 13/16 — MD3-UI Zone B (Teil 2): Barrierefreie Spiel-Widgets (1-Tap, Tastatur & Screenreader)

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 13/16: Barrierefreie Spiel-Widgets für Zone B
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/ui/zone_b/widgets/connection_smith_and_cloze_widgets.dart`
- `lib/ui/zone_b/widgets/deep_match_memory_widget.dart`
- `lib/ui/zone_b/widgets/interactive_task_widgets.dart`
- `lib/ui/zone_b/widgets/confidence_bet_bar.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/games/connection_smith_engine.dart` & `cloze_builder_engine.dart` (Schritt 07)
- `lib/core/games/deep_match_memory_engine.dart` & `concept_sorter_engine.dart` (Schritt 08)
- `lib/core/games/sequence_builder_engine.dart`, `error_detective_engine.dart`, `labeling_game_engine.dart`, `reverse_recall_engine.dart`, `mini_feynman_engine.dart` (Schritt 09)
- `lib/ui/theme/app_theme.dart` (Schritt 10)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 2.4, 2.5, 4.3 & 4.4) auf folgende Abnahmekriterien:
1. `connection_smith_and_cloze_widgets.dart`: Verbindungs-Schmied-Widget (mit Vermutung vor der Erklärung nach Phase 0, ruhigem 20s-Denkzeit-Indikator, Profil-Anker, Beispiel-Auswahlkarten, Audio-Trigger und Multisensorik-Anzeige passend zu `active`/`commute`) sowie Cloze-/Reverse-Recall-Widget (Wortbank-Chips >= 48dp im Learning-Step, freies Textfeld mit Akzent-/Minimalpaar-Feedback im SRS).
2. `deep_match_memory_widget.dart`: Adaptives 3×4 (`Compact`) bzw. 4×3 (`Medium`/`Expanded`) Karten-Grid mit offenen Karten, `Semantics(liveRegion: true)` für Kartenstatus und das 1-Satz-Fehlpaar-Banner (`mismatchRuleMd`), gefolgt von der nahtlosen Einblendung der freien Transfer-Cloze-Frage nach dem 6. Paar.
3. `interactive_task_widgets.dart`: 100 % drag-freie 1-Tap- und Tastatur-Bedienung (`FocusTraversalGroup` / `Shortcuts`) für `concept_sorter`, `sequence_builder` (Hoch/Runter-Buttons), `error_detective` (Segment-Tap -> Korrektur-Wahl), `labeling_game` (Pin-Tap -> Begriff-Chip) und `mini_feynman` (eigener Satz -> Bausteine zum Vergleich).
4. `confidence_bet_bar.dart`: 3 barrierefreie Auswahl-Chips (*Geraten* / *Unsicher* / *Sicher*, je >= 48dp Höhe) und Respektieren von `MediaQuery.disableAnimations` (Crossfade statt Slide/Flip).

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 14/16 — Obsidian-Vault-Importer (Netzwerk-Schutz) & 13-Regel-CI-Linter

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 14/16: Konfliktfreier Obsidian-Importer & Content-QA-Linter
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `schemas/micro_chunk.schema.json`
- `lib/core/obsidian/obsidian_vault_service.dart`
- `lib/core/obsidian/safe_markdown_sanitizer.dart`
- `tool/content_linter.dart`
- `test/core/obsidian/obsidian_and_linter_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/db/schema_v1.dart` & `content_upserter.dart` (Schritt 02)
- `lib/core/session/dag_validator.dart` (Schritt 06)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 5.1, 5.3 & 6.3) auf folgende Abnahmekriterien:
1. `schemas/micro_chunk.schema.json` entspricht vollständig dem JSON-Schema aus SPEC_V4.md Teil 5.1.
2. `ObsidianVaultService`:
   - Ignoriert `.obsidian/` ausnahmslos (weder Lese- noch Schreibzugriff!).
   - Liest geänderte `.md`-Dateien erst nach `2000 ms` Dateistabilität (Debounce auf Größe + `mtime`) und geändertem SHA-256-Hash ein; löst `[[Wikilinks]]` in `prerequisites` auf.
   - Stellt Sync-Konfliktdateien (`*sync-conflict*`, `*conflicted copy*`, `*_conflict*`) unter Quarantäne (kein Überschreiben des aktiven Chunks, Meldung für UI-Liste) und importiert Dateien aus `Inbox/` immer nur mit `status = 'draft'`.
   - Exportiert optionalen Status ausschließlich gerätespezifisch nach `_lernapp_status/<device_id>.md` und liefert Vorlagen für `.stignore` / `.gitignore`.
3. `SafeMarkdownSanitizer`: Entfernt/blockiert `<script>`, `<iframe>`, Inline-HTML-Event-Handler (`onload=` usw.), `javascript:`-URIs und Pfad-Traversals (`../`) außerhalb des Vault-Medienordners.
4. `tool/content_linter.dart`: Ausführbares Dart-CLI (`dart run tool/content_linter.dart`) UND importierbare Klasse `ContentLinter` mit Parameter `bool requireReadme = true`, damit Schritt 15 das Seed-Paket per relativem Import `../../tool/content_linter.dart` bereits mit `requireReadme: false` prüfen kann (CLI und Schritt 16 nutzen `requireReadme: true`). Prüft alle **13 CI-Linter-Regeln** aus SPEC_V4.md Teil 5.3 (Wortlimits, Comprehension-Pflicht, Alt-Text, DAG-Zyklenfreiheit, `why_wrong_md`, >= 6 Memory-Chunks/Modul, Minimalpaar-Konsistenz, `evidence_level` & `peer_reviewed == 1` bei Studien, kein Zeitdruck-Flag, XSS-Freiheit, Asset-Existenz, SemVer-Hash-Check, `README.md`-Quellen-Check) und bricht bei CLI-Verstößen mit Exit-Code != 0 ab.
5. `obsidian_and_linter_test.dart` testet `.obsidian/`-Schutz, Konflikt-Quarantäne, XSS-Blockade und Linter-Fehlererkennung.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 15/16 — Referenz-Domainpaket `es_pro_a1_b1` & kuratierter Medizin-News-Seed

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 15/16: Vollständiges Referenzpaket Spanisch A1–B1 & News-Feed
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/domain_pack/domain_package_interface.dart`
- `lib/domain_pack/es_pro_a1_b1/es_pro_seed_pack.dart`
- `assets/content/es_pro_a1_b1/es_a1_042_el_pato.md`
- `test/domain_pack/es_pro_pack_validation_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/session/dag_validator.dart` (Schritt 06)
- `lib/core/games/game_models.dart` (Schritt 07)
- `schemas/micro_chunk.schema.json` (Schritt 14)
- `tool/content_linter.dart` (Schritt 14 – Klasse `ContentLinter(requireReadme: false)`)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 0.1, 1.1, 2.8, 4.3, 5.1 & 5.3) auf folgende Abnahmekriterien:
1. `DomainPackageInterface` bildet alle Verträge aus Teil 1.1 (`loadManifest`, `validatePrerequisiteDag`, `getUnlockedConcepts`, `getTasksForChunk`, `composeMultiChunkGame`) sauber ab.
2. `es_pro_seed_pack.dart` + `es_a1_042_el_pato.md` liefern ein sofort offline spielbares Referenzmodul *Alltags- & Berufs-Spanisch (A1–B1)* mit:
   - mindestens 3 `ConceptNodes` in einem echten, zyklenfreien Prerequisite-DAG (z. B. *Artikel & Restaurant-Basis* -> *Verwechslungspaare im Arbeitsessen* -> *Vergangenheit im Beruf: Indefinido vs. Imperfecto*),
   - mindestens **10 vollständigen `MicroChunks`** (je mit Wortlimits <= 45/65 Wörtern, >= 2 `example_connections`, mind. 3–6 `sensory_cues` inkl. `taste` bei Gastronomie, `strict_minimal_pairs` wie `la pata`/`el plato`, `memory_pairs` auf Stufe 1–3 und mindestens je 1 `comprehension`- + 1 objektiver `srs_recall`-Aufgabe mit `why_wrong_md`), sodass ein volles 3×4-`deep_match_memory` und `concept_sorter` (*Indefinido* vs. *Imperfecto* bzw. *por* vs. *para*) sofort spielbar sind,
   - mindestens 3 `connection_smith`-Aufgaben mit `everyday_task_md`, die ohne Internet, ohne Kosten und allein lösbar sind.
3. Mindestens 4 kuratierte `StudyNewsItem`-Einträge: 2 Praxistipps (Schlaf/Spacing, Fehlerkultur) + die 2 realen 2026er Studien aus SPEC_V4.md Teil 7 mit wissenschaftlich exakter Anti-Neuromythen-Einordnung (*Ronca et al., Brain Research 2026, DOI 10.1016/j.brainres.2026.150253* als `evidence_level: 'human_rct'` mit Fokus auf Aufmerksamkeit/Inhibition statt Gedächtnistest; *Y. Wen et al., Brain, Behavior, & Immunity – Health 2026, DOI 10.1016/j.bbih.2026.101237* explizit als `evidence_level: 'animal_preclinical'`).
4. `es_pro_pack_validation_test.dart` importiert `../../tool/content_linter.dart` und jagt das gesamte Seed-Paket sowie `es_a1_042_el_pato.md` durch alle anwendbaren Regeln von `ContentLinter` (`requireReadme: false`, da `README.md` erst in Schritt 16 folgt) – `0` Verstöße.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```

---

## Schritt 16/16 — `ResearchAdapter` (Gemini Notebook `v1` + Grounded RAG), `S-06`, Desktop-Uninstall, `README.md` & `main.dart`

```text
ABNAHME & FERTIGSTELLUNG – SCHRITT 16/16: ResearchAdapter, S-06, Desktop-Lifecycle, README.md & App-Wiring
NICHT ZUSAMMENFÜHREN: Bearbeite ausschließlich die unten genannten Zieldateien dieses Schritts.

Zieldateien dieses Schritts:
- `lib/core/research/research_adapter.dart`
- `lib/ui/zone_a/grounded_search_screen.dart`
- `lib/core/lifecycle/desktop_uninstall_helper.dart`
- `lib/main.dart`
- `README.md`
- `test/release_gate_smoke_test.dart`

Kontext-Referenzen aus Vor-Schritten (nur lesen, NICHT neu ausgeben):
- `lib/core/config/app_zones.dart` (Schritt 01)
- `lib/core/db/app_database.dart` & `content_upserter.dart` (Schritt 02)
- `lib/core/db/content_repository.dart`, `progress_repository.dart` & `profile_repository.dart` (Schritt 09b)
- `lib/core/security/keyring_store.dart`, `backup_service.dart` & `wipe_service.dart` (Schritt 03)
- `lib/core/session/session_queue_builder.dart` (Schritt 06)
- `lib/ui/theme/app_theme.dart`, `lib/ui/zone_a/*.dart` (Schritte 10–11)
- `lib/ui/zone_b/*.dart` & `lib/ui/zone_b/widgets/*.dart` (Schritte 12–13)
- `tool/content_linter.dart` (Schritt 14 – `ContentLinter(requireReadme: true)`)
- `lib/domain_pack/es_pro_a1_b1/es_pro_seed_pack.dart` (Schritt 15)

Prüfe den beigefügten Ist-Stand gegen SPEC_V4.md (Teil 6.2, 6.4 & Teil 7) auf folgende Abnahmekriterien:
1. `research_adapter.dart` implementiert das Interface + `GoogleGeminiResearchAdapter` (über `dart:io` `HttpClient` bzw. injizierbaren HTTP-Port, inkl. Offline-/Mock-Fallback wenn kein Token hinterlegt ist) streng nach der 8-Punkte-Security-Checkliste (Teil 6.4):
   - Bündelt Chunks **pro Modul** (`<= 40` Quellen pro Notebook zum Schutz vor dem 50-Quellen-Limit; Rate-Limit-Drosselung `<= 15/Min` mit Backoff bei `429`),
   - Ruft `https://notebook.googleapis.com/v1` mit OAuth 2.0 Token aus `KeyringStore` + Header `x-goog-user-project` auf (keine Cookie-Hacks, keine Token-Logs!),
   - Fängt `403 PERMISSION_DENIED` bei Google-Workspace-Konten sauber ab und fällt nahtlos auf Gemini API File Search Grounded RAG zurück,
   - Sendet NIEMALS `review_events` oder persönliche Geschichten; fügt anonymisierte Leech-Konzepttitel NUR bei `includeAnonymizedLeeches == true` UND `leech_research_opt_in == 1` an.
2. `grounded_search_screen.dart` (`S-06`): Zeigt geerdete Antworten mit klickbaren Quellenverweisen auf die eigenen `MicroChunks`, Notebook-Sync-Trigger (mit explizitem Opt-In-Schalter für Leech-Themen) und Deep-Link zu Gemini Notebook.
3. `desktop_uninstall_helper.dart` + `main.dart`: Unterstützt `--uninstall`-CLI-Flag und GUI-Deinstallationsvorbereitung auf Desktop (Option A: Zone 3 behalten vs. Option B: Export + App-Daten/Keyring löschen – im Portable-Modus bleibt der OS-Keyring des Host-Rechners unberührt; externer Obsidian-Vault bleibt unberührt) und verdrahtet in `main.dart` alle Repositories, Engines, Seed-Daten und MD3-Screens (inkl. aller Zone-B-Widgets aus Schritt 13) fehlerfrei.
4. `README.md` enthält vollständig die Sektion *„Wissenschaftliche Grundlagen, Erfinder & Quellen“* aus SPEC_V4.md Teil 7 (inkl. *Ebbinghaus, Woźniak, Jarrett Ye/FSRS, Sweller, Barrouillet & Camos, Roediger & Karpicke, Bjork & Bjork, Paivio, Mayer/Clark/Harp, Slamecka & Graf, Koriat/Dunlosky, Feynman, Atkinson & Raugh, Bower & Clark, Engelkamp/Cohen, Barsalou, Ronca et al. 2026, Wen et al. 2026*).
5. `release_gate_smoke_test.dart` startet die App im Widget-Test (Onboarding -> Heute-Dashboard -> Session-Start in Zone B), prüft die `README.md`-Pflichtquellen über `ContentLinter(requireReadme: true)` (alle 13 Regeln!) und verifiziert die 8 Security-Invarianten des `ResearchAdapter`s.

Liefere Abnahme-Urteil + vollständigen Datei-Code nur für die Zieldateien dieses Schritts.
```
