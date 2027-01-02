# SPEC_V4.md — Verbindliche Gesamt-Spezifikation für `lernapp`

> **Status:** Verbindliche alleinige Quelle der Wahrheit (Single Source of Truth) für alle 16 Schritte und den Zwischenschritt `09b` in `prompts/ABNAHME_SERIE_16_SCHRITTE.md`  
> **Repository:** `https://github.com/Project-FJP/Lehr-App-Layout`  
> **Ziel-Stack:** Flutter 3.50+ / Dart 3.14+ (Material Design 3), natives SQLCipher (`sqlite3` 3.x mit Build-Hook `source: sqlcipher4`), Offline-First  
> **Stand:** 30. Dezember 2026

---

## Teil 0 — Vision, Schnittstellen-Vertrag & Sicherheitsprinzipien

### Teil 0.1 — Produktvision, Paketvertrag & Referenzdomäne

`lernapp` ist eine wissenschaftlich fundierte, vollständig offline-fähige Lern-App für langfristiges Verstehen und Behalten nach kognitionspsychologischen Prinzipien (FSRS-6, Retrieval Practice, Dual Coding, Generation Effect, Enactment Effect und Metakognition).

Verbindliche technische Verträge (gelten für alle 75 Zieldateien der Schritte `01/16`–`16/16` inkl. `09b/16`):

1. **Paketname & Imports:**
   - `pubspec.yaml` deklariert exakt `name: lernapp`.
   - Alle internen Dart-Imports nutzen ausschließlich `package:lernapp/...`.
   - Einzige Ausnahme: Tests dürfen das CLI-Tool `tool/content_linter.dart` über den relativen Pfad `../../tool/content_linter.dart` importieren.
2. **Zulässige Abhängigkeiten (Minimal-Prinzip, kein Bloat):**
   - `flutter` (SDK)
   - `material_ui` (`^1.14.0`, offizielles Material-Design-3-Paket des Flutter-Teams; ersetzt das seit Flutter 3.50 veraltete `package:flutter/material.dart`. UI-Code importiert ausschließlich `package:material_ui/material_ui.dart`; `package:flutter/material.dart` ist **verboten**, da jeder Import eine Analyzer-Meldung erzeugt)
   - `sqlite3` (`^3.9.5`, Dart FFI; liefert die SQLCipher-Laufzeit für App & Headless-Tests über den Build-Hook, dafür in `pubspec.yaml` auf oberster Ebene zwingend:)
     ```yaml
     hooks:
       user_defines:
         sqlite3:
           source: sqlcipher4
     ```
     Ohne diesen Eintrag lädt `sqlite3` unverschlüsseltes SQLite. `sqlcipher_flutter_libs` ist **verboten** (ab `0.7.0+eol` ohne Funktion, durch `sqlite3` 3.x ersetzt).
   - `cryptography` (Argon2id + AES-256-GCM + SHA-256)
   - `path`
   - `path_provider`
   - `yaml`
   - `uuid` (UUIDv7)
   - `dev_dependencies`: `flutter_test` (SDK) — **kein** `flutter_lints` (die bestehende `analysis_options.yaml` im Repo-Root ist eigenständig und abhängigkeitsfrei).
   - Alle weiteren Plattformfunktionen nutzen ausschließlich Dart-/Flutter-SDK-Bibliotheken (`dart:io` `HttpClient`, `MethodChannel`, `dart:math`, `dart:convert`). Undeklarierte Drittpakete für HTTP, State-Management oder Keyring sind verboten.
3. **Registrierte Asset-Ordner in `pubspec.yaml`:**
   - `assets/content/es_pro_a1_b1/`
   - `assets/audio/`
   - `assets/images/`
4. **Namens-Mapping (`camelCase` ↔ `snake_case`):**
   - Sämtliche Dart-Klassen, -Methoden und -Felder nutzen strikt idiomatisches `camelCase` (z. B. `timestampUtc`, `rawTimestampUtc`, `lastReviewUtc`, `nextReviewUtc`, `updatedAtUtc`, `fsrsRating`, `elaborationTimeMs`, `needsRecheck`, `lapsesSinceLeech`).
   - Sämtliche SQLite-Tabellen-/Spaltennamen sowie JSON-/YAML-Keys nutzen exakt die `snake_case`-Bezeichner aus dieser Spezifikation, konvertiert über `toMap()` / `fromMap()`.
5. **Zeit-Einheiten (strikt unvermischbar):**
   - **Alle `*_utc` / `*Utc`-Felder** sind `int` **Unix-Epoch-Sekunden (UTC)** (z. B. `+ 600` = 10 Minuten Learning-Step, `86400` = 1 Tag).
   - **Alle `*_ms` / `*Ms`-Felder** sind `int` **Millisekunden** (z. B. `20000` = 20 s Denkzeit-Sperre, `2000` = 2 s Obsidian-Debounce, `elaborationTimeMs`, `elapsedMs`).
6. **Referenz-Domainpaket (`es_pro_a1_b1`):**
   - Offline-Referenzmodul *Alltags- & Berufs-Spanisch (A1–B1)* mit mindestens 3 zyklenfreien `ConceptNodes`, mindestens 10 vollständigen `MicroChunks` (inkl. `es_a1_042_el_pato.md`), spielbarem 3×4-`deep_match_memory` und `concept_sorter` sowie mindestens 4 kuratierten `StudyNewsItem`-Einträgen.

### Teil 0.2 — Datenschutz, DSGVO & Anti-Neuromythen-Verpflichtung

1. **Zero-Account & Local-First:** Die App startet ohne Cloud-Konto, ohne Telemetrie und ohne Tracking. Alle personenbezogenen Lern- und Erinnerungsdaten verbleiben in einer SQLCipher-verschlüsselten lokalen Datenbank in Zone 3.
2. **Schlüssel-Isolation:** Datenbankschlüssel (DEK) und optionale OAuth-2.0-Tokens liegen ausschließlich im OS-Keyring (`KeyringStore`). Klartext-Schlüsseldateien, Token-Logging oder unverschlüsselte Exports von Credentials sind strikt untersagt. Ausnahme Portable-Modus: Der Datenbankschlüssel ist die Nutzer-Passphrase. Weitere Geheimnisse liegen nur für die laufende Sitzung im Arbeitsspeicher und werden nie auf Disk geschrieben.
3. **DSGVO-Rechte:** Die App bietet sowohl einen maschinenlesbaren DSGVO-Datenexport (`JSON + Markdown`) als auch einen zweistufig bestätigten, rückstandslosen **In-App-Komplett-Wipe** (`WipeService`), der auch iOS-/Android-Keychain-Einträge entfernt, einen verknüpften externen Obsidian-Vault jedoch niemals destruktiv verändert.
4. **Anti-Dark-Pattern & Anti-Neuromythen:**
   - Keine strafenden Streaks, keine Punkte-/XP-Ranglisten, kein Konfetti, keine Zeitdruck-Countdowns, keine Ablenkungen in Fokus-Zone B.
   - Wissenschaftliche Meldungen in `S-04` erfordern zwingend eine transparente Evidenz-Stufe (`human_rct`, `meta_analysis`, `observational`, `animal_preclinical`), Peer-Review-Nachweis und klare Trennung zwischen Tiermodell und Humanstudie.

---

## Teil 1 — Domänenmodell, SQLCipher-Schema v1 & Offline-Sync

### Teil 1.1 — `DomainPackageInterface` & Inhalts-Hierarchie

Die Inhalte gliedern sich hierarchisch in `Domain` → `Module` → `ConceptNode` (mit Prerequisite-DAG) → `MicroChunk` → `TaskVariant`.

`DomainPackageInterface` (`lib/domain_pack/domain_package_interface.dart`) definiert exakt folgende Verträge:

- `DomainManifest loadManifest()` — liefert Metadaten (`domainId`, `title`, `version`, `languageCode`, `modules`, `conceptNodes`, `prerequisites`, `chunks`, `studyNewsItems`).
- `DagValidationResult validatePrerequisiteDag()` — prüft den Prerequisite-Graphen des Pakets über `DagValidator` auf Selbstreferenzen, Zyklen und fehlende Zielknoten.
- `List<ConceptNode> getUnlockedConcepts(Map<String, String> conceptStates)` — liefert alle `ConceptNodes`, deren sämtliche Prerequisites im Zustand `IN_SRS` oder `MASTERED` sind.
- `List<TaskVariant> getTasksForChunk(String chunkId, {String? phase})` — liefert alle (oder nach `phase` gefilterten) `TaskVariant`s für einen `MicroChunk`.
- `MultiChunkGameSpec? composeMultiChunkGame({required String moduleId, required String gameType, required List<String> eligibleChunkIds})` — stellt Multi-Chunk-Aufgaben zusammen (insbesondere 6 kompatible Chunks für `deep_match_memory` oder 4–6 Chunks für `concept_sorter`).

### Teil 1.2 — SQLCipher-Schema v1 (13 Tabellen & 3 Indizes)

Bei **jeder** Datenbankverbindung gelten zwingend:
- `PRAGMA foreign_keys = ON;`
- Im Produktionsmodus (`requireEncryption: true`): Übergabe des Schlüssels (`PRAGMA key = ...;`) und anschließende Verifikation über `PRAGMA cipher_version;`. Liefert `PRAGMA cipher_version;` ein leeres Ergebnis oder `null`, muss `AppDatabase` zwingend eine `DatabaseSecurityException` werfen und die Verbindung sofort schließen.
- Für Headless-Tests ist ein `DatabaseFactoryPort` injizierbar (z. B. In-Memory-SQLite für reine Logik-Tests sowie das über `source: sqlcipher4` gebündelte SQLCipher für Verschlüsselungs-Tests).
- Mindestens ein nicht gemockter Verschlüsselungs-Test arbeitet mit einer echten Datei und beweist: `PRAGMA cipher_version;` ist nicht leer, die Datei beginnt nicht mit `SQLite format 3`, ein falscher Schlüssel wird abgelehnt.

#### Verbindliche Lebenszyklus- & Schutzregeln für Fremdschlüssel
- **KEIN `ON DELETE CASCADE` auf Nutzertabellen!** Alle Foreign Keys von `user_progress_state`, `mnemonic_card_state`, `mnemonic_card_history` und `review_events` auf `micro_chunks(chunk_id)` stehen zwingend auf **`ON DELETE RESTRICT`**.
- Alle `*_utc`-Spalten sind `INTEGER` (Unix-Epoch-Sekunden UTC). Alle `*_ms`-Spalten sind `INTEGER` (Millisekunden).

#### Alle 13 Tabellen (`lib/core/db/schema_v1.dart`)

1. **`domains`**
   ```sql
   CREATE TABLE IF NOT EXISTS domains (
     domain_id TEXT PRIMARY KEY,
     title TEXT NOT NULL,
     description TEXT NOT NULL,
     language_code TEXT NOT NULL,
     version TEXT NOT NULL,
     created_at_utc INTEGER NOT NULL,
     updated_at_utc INTEGER NOT NULL
   );
   ```

2. **`modules`**
   ```sql
   CREATE TABLE IF NOT EXISTS modules (
     module_id TEXT PRIMARY KEY,
     domain_id TEXT NOT NULL REFERENCES domains(domain_id) ON DELETE RESTRICT,
     title TEXT NOT NULL,
     description TEXT NOT NULL,
     sort_order INTEGER NOT NULL DEFAULT 0,
     updated_at_utc INTEGER NOT NULL
   );
   ```

3. **`concept_nodes`**
   ```sql
   CREATE TABLE IF NOT EXISTS concept_nodes (
     concept_id TEXT PRIMARY KEY,
     module_id TEXT NOT NULL REFERENCES modules(module_id) ON DELETE RESTRICT,
     title TEXT NOT NULL,
     summary_md TEXT NOT NULL,
     sort_order INTEGER NOT NULL DEFAULT 0,
     status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draft', 'archived')),
     updated_at_utc INTEGER NOT NULL
   );
   ```

4. **`concept_prerequisites`**
   ```sql
   CREATE TABLE IF NOT EXISTS concept_prerequisites (
     concept_id TEXT NOT NULL REFERENCES concept_nodes(concept_id) ON DELETE RESTRICT,
     prerequisite_concept_id TEXT NOT NULL REFERENCES concept_nodes(concept_id) ON DELETE RESTRICT,
     PRIMARY KEY (concept_id, prerequisite_concept_id),
     CHECK (concept_id <> prerequisite_concept_id)
   );
   ```

5. **`micro_chunks`**
   ```sql
   CREATE TABLE IF NOT EXISTS micro_chunks (
     chunk_id TEXT PRIMARY KEY,
     concept_id TEXT NOT NULL REFERENCES concept_nodes(concept_id) ON DELETE RESTRICT,
     module_id TEXT NOT NULL REFERENCES modules(module_id) ON DELETE RESTRICT,
     title TEXT NOT NULL,
     explanation_md TEXT NOT NULL,
     context_md TEXT NOT NULL,
     example_connections_json TEXT NOT NULL,
     sensory_cues_json TEXT NOT NULL,
     strict_minimal_pairs_json TEXT NOT NULL DEFAULT '[]',
     memory_pairs_json TEXT NOT NULL DEFAULT '[]',
     media_assets_json TEXT NOT NULL DEFAULT '[]',
     content_version TEXT NOT NULL,
     content_hash TEXT NOT NULL,
     status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draft', 'archived')),
     source_path TEXT,
     updated_at_utc INTEGER NOT NULL
   );
   ```

6. **`task_variants`**
   ```sql
   CREATE TABLE IF NOT EXISTS task_variants (
     task_id TEXT PRIMARY KEY,
     chunk_id TEXT NOT NULL REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
     game_type TEXT NOT NULL CHECK (game_type IN (
       'connection_smith',
       'cloze_builder',
       'deep_match_memory',
       'concept_sorter',
       'sequence_builder',
       'error_detective',
       'labeling_game',
       'reverse_recall',
       'mini_feynman'
     )),
     phase TEXT NOT NULL CHECK (phase IN ('comprehension', 'srs_recall', 'leech_rehab', 'calibration')),
     estimated_seconds INTEGER NOT NULL CHECK (estimated_seconds > 0),
     payload_json TEXT NOT NULL,
     status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draft', 'archived')),
     updated_at_utc INTEGER NOT NULL
   );
   ```

7. **`user_knowledge_profile`**
   ```sql
   CREATE TABLE IF NOT EXISTS user_knowledge_profile (
     profile_id TEXT PRIMARY KEY,
     interests_json TEXT NOT NULL DEFAULT '[]',
     known_languages_json TEXT NOT NULL DEFAULT '[]',
     weekly_goal_days INTEGER NOT NULL DEFAULT 5 CHECK (weekly_goal_days BETWEEN 1 AND 7),
     weekly_freeze_available INTEGER NOT NULL DEFAULT 1 CHECK (weekly_freeze_available BETWEEN 0 AND 2),
     daily_budget_minutes INTEGER NOT NULL DEFAULT 5 CHECK (daily_budget_minutes IN (2, 5, 10)),
     sensory_mode TEXT NOT NULL DEFAULT 'active' CHECK (sensory_mode IN ('active', 'commute')),
     target_retention REAL NOT NULL DEFAULT 0.90 CHECK (target_retention >= 0.80 AND target_retention <= 0.95),
     leech_research_opt_in INTEGER NOT NULL DEFAULT 0 CHECK (leech_research_opt_in IN (0, 1)),
     obsidian_vault_path TEXT,
     onboarding_completed INTEGER NOT NULL DEFAULT 0 CHECK (onboarding_completed IN (0, 1)),
     updated_at_utc INTEGER NOT NULL
   );
   ```

8. **`fsrs_parameter_sets`**
   ```sql
   CREATE TABLE IF NOT EXISTS fsrs_parameter_sets (
     param_set_id TEXT PRIMARY KEY,
     name TEXT NOT NULL,
     weights_json TEXT NOT NULL,
     is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
     created_at_utc INTEGER NOT NULL
   );
   ```

9. **`mnemonic_card_state`**
   ```sql
   CREATE TABLE IF NOT EXISTS mnemonic_card_state (
     chunk_id TEXT PRIMARY KEY REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
     selected_connection_word TEXT NOT NULL DEFAULT '',
     custom_connection_md TEXT NOT NULL DEFAULT '',
     elaborated_story_md TEXT NOT NULL DEFAULT '',
     sensory_tags_json TEXT NOT NULL DEFAULT '[]',
     device_id TEXT NOT NULL,
     updated_at_utc INTEGER NOT NULL
   );
   ```

10. **`mnemonic_card_history`**
    ```sql
    CREATE TABLE IF NOT EXISTS mnemonic_card_history (
      history_id TEXT PRIMARY KEY,
      chunk_id TEXT NOT NULL REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
      selected_connection_word TEXT NOT NULL DEFAULT '',
      custom_connection_md TEXT NOT NULL DEFAULT '',
      elaborated_story_md TEXT NOT NULL DEFAULT '',
      sensory_tags_json TEXT NOT NULL DEFAULT '[]',
      device_id TEXT NOT NULL,
      updated_at_utc INTEGER NOT NULL,
      archived_at_utc INTEGER NOT NULL,
      archive_reason TEXT NOT NULL DEFAULT 'lww_conflict'
    );
    ```

11. **`user_progress_state`**
    ```sql
    CREATE TABLE IF NOT EXISTS user_progress_state (
      chunk_id TEXT PRIMARY KEY REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
      param_set_id TEXT NOT NULL REFERENCES fsrs_parameter_sets(param_set_id) ON DELETE RESTRICT,
      lifecycle_state TEXT NOT NULL DEFAULT 'LOCKED' CHECK (
        lifecycle_state IN ('LOCKED', 'INTRODUCED', 'IN_SRS', 'MASTERED', 'LEECH_PAUSED', 'ARCHIVED')
      ),
      learning_step_index INTEGER NOT NULL DEFAULT 0,
      fsrs_stability REAL NOT NULL DEFAULT 0.0,
      fsrs_difficulty REAL NOT NULL DEFAULT 5.0,
      reps INTEGER NOT NULL DEFAULT 0,
      lapses_total INTEGER NOT NULL DEFAULT 0,
      lapses_since_leech INTEGER NOT NULL DEFAULT 0,
      last_review_utc INTEGER,
      next_review_utc INTEGER,
      needs_recheck INTEGER NOT NULL DEFAULT 0 CHECK (needs_recheck IN (0, 1)),
      last_event_id TEXT,
      updated_at_utc INTEGER NOT NULL
    );
    ```

12. **`review_events`**
    ```sql
    CREATE TABLE IF NOT EXISTS review_events (
      event_id TEXT PRIMARY KEY,
      chunk_id TEXT NOT NULL REFERENCES micro_chunks(chunk_id) ON DELETE RESTRICT,
      task_id TEXT,
      session_group_id TEXT,
      device_id TEXT NOT NULL,
      phase TEXT NOT NULL CHECK (phase IN ('comprehension', 'srs_recall', 'leech_rehab', 'calibration')),
      outcome TEXT NOT NULL CHECK (outcome IN ('passed', 'failed', 'skipped')),
      fsrs_rating INTEGER CHECK (fsrs_rating IS NULL OR fsrs_rating BETWEEN 1 AND 4),
      confidence_level INTEGER CHECK (confidence_level IS NULL OR confidence_level BETWEEN 1 AND 3),
      elaboration_time_ms INTEGER NOT NULL DEFAULT 0 CHECK (elaboration_time_ms >= 0),
      param_set_id TEXT NOT NULL REFERENCES fsrs_parameter_sets(param_set_id) ON DELETE RESTRICT,
      raw_timestamp_utc INTEGER NOT NULL,
      timestamp_utc INTEGER NOT NULL,
      metadata_json TEXT NOT NULL DEFAULT '{}'
    );
    ```

13. **`study_news_items`**
    ```sql
    CREATE TABLE IF NOT EXISTS study_news_items (
      news_id TEXT PRIMARY KEY,
      category TEXT NOT NULL CHECK (category IN ('practice_tip', 'research')),
      topic_tag TEXT NOT NULL,
      title TEXT NOT NULL,
      summary_md TEXT NOT NULL,
      practice_takeaway_md TEXT NOT NULL,
      evidence_level TEXT NOT NULL CHECK (
        evidence_level IN ('practice_guideline', 'human_rct', 'meta_analysis', 'observational', 'animal_preclinical')
      ),
      peer_reviewed INTEGER NOT NULL DEFAULT 0 CHECK (peer_reviewed IN (0, 1)),
      citation TEXT NOT NULL,
      source_url TEXT NOT NULL,
      published_at_utc INTEGER NOT NULL,
      CHECK (category <> 'research' OR (peer_reviewed = 1 AND evidence_level <> 'practice_guideline'))
    );
    ```

#### Alle 3 Indizes (`lib/core/db/schema_v1.dart`)

```sql
CREATE INDEX IF NOT EXISTS idx_user_progress_due
  ON user_progress_state(lifecycle_state, next_review_utc);

CREATE INDEX IF NOT EXISTS idx_review_events_chunk_canonical
  ON review_events(chunk_id, timestamp_utc, device_id, event_id);

CREATE INDEX IF NOT EXISTS idx_study_news_category_evidence
  ON study_news_items(category, evidence_level, published_at_utc);
```

### Teil 1.3 — No-Cascade Content-Upsert & Offline-First Serverless Sync

#### Content-Upsert-Vertrag (`ContentUpserter`)
- Verwendet **niemals** `INSERT OR REPLACE` (da SQLite dies intern als `DELETE + INSERT` ausführt und Fremdschlüssel-Konflikte bzw. Datenverlust auslöst).
- Verwendet ausschließlich `INSERT INTO micro_chunks (...) VALUES (...) ON CONFLICT(chunk_id) DO UPDATE SET ...`.
- **SemVer-Regeln** beim Update eines bestehenden `chunk_id` (Vergleich `oldVersion` → `newVersion` im Format `MAJOR.MINOR.PATCH`):
  - **`PATCH` / `MINOR`:** `micro_chunks` wird aktualisiert; `user_progress_state` (inkl. `fsrs_stability`, `fsrs_difficulty`, `reps`, `next_review_utc`, `needs_recheck`) bleibt vollständig unverändert.
  - **`MAJOR`:** `micro_chunks` wird aktualisiert; in `user_progress_state` wird `needs_recheck = 1` gesetzt, **ohne** `fsrs_stability`, `fsrs_difficulty`, `reps` oder `lapses_total` zurückzusetzen.
  - **Entfallene Chunks** (in neuem Paket-Snapshot nicht mehr enthalten): Kein `DELETE`! Stattdessen `micro_chunks.status = 'archived'` und in `user_progress_state` `lifecycle_state = 'ARCHIVED'`.
  - **Wiederkehrende Chunks** (zuvor archiviert, auch über einen Umweg über `draft`, und erneut als `status = 'active'` ausgeliefert): Ein Lernstand in `user_progress_state` mit `lifecycle_state = 'ARCHIVED'` wird reaktiviert (`lapses_since_leech >= 4` → `'LEECH_PAUSED'`; sonst `last_review_utc IS NULL` → `'LOCKED'`; sonst `'IN_SRS'`). Sämtliche FSRS-Werte und Zähler bleiben unverändert; ein `MAJOR`-Update setzt weiterhin `needs_recheck = 1`. Ein so auf `'LOCKED'` gesetzter Chunk wird durch die Freischaltung nach dem Import (Teil 2.1) wieder `INTRODUCED`, sofern sein Konzept offen ist.
  - **Direkt archiviert ausgelieferte Chunks** (`status = 'archived'` im Paket): Ein vorhandener Lernstand wird `lifecycle_state = 'ARCHIVED'`, genau wie bei entfallenen Chunks. FSRS-Werte und Zähler bleiben unverändert.
  - **Umweg über `draft`:** Ein Wechsel nach `draft` ändert den `lifecycle_state` nicht. Ein archivierter Lernstand bleibt also `ARCHIVED`, ein aktiver behält seinen Zustand. Erst die Auslieferung als `active` reaktiviert einen archivierten Lernstand. Maßgeblich ist dabei `lifecycle_state = 'ARCHIVED'` und nicht der vorherige `micro_chunks.status`, damit auch `archived → draft → active` funktioniert.
  - **`updated_at_utc` läuft nie rückwärts:** Ein Content-Update setzt `user_progress_state.updated_at_utc` auf das Maximum aus dem gespeicherten und dem neuen Wert, da das Replay dieses Feld als Sperre gegen verspätete Events nutzt.

#### Serverless Event-Sourcing Sync (`lib/core/sync/`)
- **Append-Only-Segmente:** Jedes Gerät schreibt ausschließlich eigene verschlüsselte Segmentdateien nach `_lernapp_sync/<device_id>_<seq>.enc` (Single-Writer pro Gerät, kein Backend-Server erforderlich).
- **Verschlüsselung (`EncryptedSegmentCodec`):** AES-256-GCM via `package:cryptography` mit 96-Bit-Nonce, Authentifizierungs-Tag und JSON-Payload (`device_id`, `sequence_number`, `created_at_utc`, `events`, `mnemonic_updates`). Manipulation oder falscher Schlüssel führt deterministisch zu einer Authentifizierungs-Exception.
- **Kanonisches Replay (`EventReplayEngine.replayChunk`):**
  1. Deduplizierung über `eventId` (UUIDv7).
  2. Strikte kanonische Sortierung nach `(timestampUtc ASC, deviceId ASC, eventId ASC)`.
  3. Deterministische Neuberechnung von `UserProgressState` ausschließlich aus den sortierten Events — identisches Ergebnis unabhängig von der Ankunftsreihenfolge der Geräte-Segmente. Ausnahme sind die zwei inhaltlichen Felder aus Punkt 4.
  4. **Inhaltliche Felder beim vollen Replay (`EventReplayEngine.replayFullChunk`):** FSRS-Werte, Zähler und Fälligkeit entstehen ausschließlich aus den Events. Zwei Felder hängen zusätzlich vom Inhalt ab:
     - **`ARCHIVED` folgt `micro_chunks.status`:** Bei `archived` ist das Ergebnis `ARCHIVED`. Bei `active` gilt der Zustand aus den Events. Bei `draft` bleibt ein gespeichertes `ARCHIVED` erhalten, sonst gilt der Zustand aus den Events.
     - **`needs_recheck` bleibt bis zur nächsten bewerteten Abfrage:** Eine gespeicherte Markierung löscht nur ein `srs_recall`, das nach den Regeln aus Teil 3.4 wirksam ist und dessen `timestampUtc` größer ist als das gespeicherte `updated_at_utc`. Ältere, übersprungene und wirkungslose Events löschen sie nicht.
     - **`updated_at_utc`** ist das Maximum aus dem gespeicherten Wert und dem Ergebnis des Replays.
     - Der Vergleich mit dem gespeicherten `updated_at_utc` entspricht der Sperre im inkrementellen Replay und kommt ohne neue Spalte aus. Bewusst akzeptierte Grenze: Liegt nach dem Content-Update schon ein späteres unbewertetes Event vor, löscht eine verspätet eintreffende Bewertung von davor die Markierung nicht. Schlimmstenfalls wird eine Karte einmal zu viel geprüft.
- **Einmalige Zeitstempel-Festlegung durch das schreibende Gerät:**
  - Alle Zeitwerte in `int` Unix-Epoch-Sekunden (UTC).
  - Das schreibende Gerät legt `timestampUtc` genau einmal beim Anlegen des Events fest, bevor es lokal gespeichert, repliziert oder in ein Segment geschrieben wird. `rawTimestampUtc` ist die abgelesene Geräteuhr, `prevDeviceTimestampUtc` der größte bisher vergebene `timestampUtc` desselben Geräts über alle Chunks (`null` beim ersten Event):
    ```dart
    timestampUtc = prevDeviceTimestampUtc == null
        ? rawTimestampUtc
        : max(rawTimestampUtc, prevDeviceTimestampUtc + 1);
    ```
  - Importierende Geräte übernehmen `timestampUtc` und `rawTimestampUtc` **unverändert**. Neuberechnung, Begrenzung oder ein Import-Anker sind verboten, da sonst jedes Gerät einen anderen Lernstand berechnet.
  - Bereits vorhandene `eventId`s werden beim Import ignoriert und nie überschrieben.
  - `rawTimestampUtc` bleibt unverändert gespeichert (Audit-Nachvollziehbarkeit).
  - Bewusst akzeptierte Grenze: Eine falsch gestellte Geräteuhr wird nicht korrigiert, wirkt aber auf allen Geräten identisch. Nach einem Rücksprung der Uhr steigen die Zeitstempel in 1-Sekunden-Schritten, bis die Uhr den letzten Wert überholt.
- **Mnemonic-Konfliktauflösung (`MnemonicMerger`):**
  - Deterministisches Last-Write-Wins nach `(updatedAtUtc DESC, deviceId DESC)` (bei gleichem `updatedAtUtc` gewinnt die lexikographisch größere `deviceId`).
  - Die unterlegene Fassung wird **verlustfrei** in `mnemonic_card_history` mit `archive_reason = 'lww_conflict'` gesichert.

---

## Teil 2 — Didaktik, Wissensgraph, Session-Budgeter & 9 Lernspiele

### Teil 2.1 — Wissensgraph (DAG) & Prerequisite-Freischaltung

- `DagValidator` (`lib/core/session/dag_validator.dart`) prüft `concept_nodes` und `concept_prerequisites` mittels deterministischer Tiefensuche / Kahn-Algorithmus:
  - Erkennt **Selbstreferenzen** (`concept_id == prerequisite_concept_id`),
  - Erkennt **Zyklen beliebiger Tiefe** (`A -> B -> C -> A`),
  - Erkennt **fehlende Zielknoten** (`prerequisite_concept_id` existiert nicht in `concept_nodes`).
- **Freischaltregel:** Ein `ConceptNode` wechselt erst dann von `LOCKED` auf `INTRODUCED`, wenn **alle** seine direkten Prerequisites im Zustand `IN_SRS` oder `MASTERED` sind (Knoten ohne Prerequisites starten direkt in `INTRODUCED`).
- **Zustand eines `ConceptNode`** (wird nicht gespeichert, sondern aus `user_progress_state` seiner Chunks mit `micro_chunks.status = 'active'` abgeleitet; ein Chunk ohne Zeile zählt als `LOCKED`):
  1. alle Chunks `MASTERED` → `MASTERED`,
  2. sonst alle Chunks in `{IN_SRS, MASTERED, LEECH_PAUSED}` → `IN_SRS` (eine pausierte Leech-Karte wurde bereits gelernt und blockiert Folgekonzepte nicht),
  3. sonst mindestens ein Chunk nicht `LOCKED` → `INTRODUCED`,
  4. sonst, auch ohne aktive Chunks → `LOCKED`.
- Beim Freischalten eines `ConceptNode` erhalten seine aktiven Chunks ohne Zeile oder im Zustand `LOCKED` den Zustand `INTRODUCED`. Bereits freigeschaltete Chunks werden nie wieder gesperrt; die einzige Ausnahme steht im nächsten Punkt.
- **Freischaltung nach jedem Content-Import:** Sobald alle Module eingespielt sind, läuft die Freischaltung erneut. Dabei erhalten auch in jedem `ConceptNode`, dessen Zustand nicht `LOCKED` ist, alle aktiven Chunks ohne Zeile oder im Zustand `LOCKED` den Zustand `INTRODUCED`, unabhängig von den Prerequisites. Das gilt für neue Chunks und für wiederkehrende, nie bewertete Chunks (Teil 1.3). Ist der `ConceptNode` selbst `LOCKED`, gilt die Freischaltregel. Ein wiederkehrender, nie bewerteter Chunk bleibt deshalb nur dann gesperrt, wenn in seinem Konzept kein anderer aktiver Chunk freigeschaltet ist und ein Prerequisite fehlt.

### Teil 2.2 — Personalisierung (`UserKnowledgeProfile`)

- Lokales Profil ohne Account-Zwang: Alltagsinteressen (`interests`), bekannte Sprachen (`knownLanguages`), Wochenziel (`1–7` Tage + druckfreies Freeze-Kontingent ohne strafende Streaks), Tages-Zeitbudget (`2`, `5` oder `10` Minuten), `sensoryMode` (`active` vs. `commute`), FSRS-Zielretention (`0.80..0.95`), optionaler `obsidianVaultPath` und explizites Opt-In `leechResearchOptIn` (Standard: `false`/`0`).
- `ConnectionSmithEngine` nutzt `interests` und `knownLanguages` für personalisierte Denkanstöße in Phase 1.

### Teil 2.3 — Tägliches Brain Warm-Up (`brain_warmup_catalog.dart`)

- Ein ruhiger täglicher Aufwärm-Impuls (`30` Sekunden veranschlagt, z. B. Atem-/Fokus-Ausrichtung, kurzes Kategorien-Aktivieren oder visuelles Einstimmen).
- Immer **sofort überspringbar** über `[Direkt zum Lernen ->]` (`>= 48x48 dp`), ohne jede Strafe oder Bewertung.

### Teil 2.4 — Alle 9 Lernspiele & `ConfidenceBetEvaluator`

Alle Spiel-Engines liegen als reine, UI-unabhängige Dart-Zustandslogik unter `lib/core/games/`.

1. **`connection_smith` (`ConnectionSmithEngine`) — Leitspiel 1 (Verbindungs- & Geschichten-Schmied):**
   - **Phase 0 (Erst vermuten, dann lesen):**
     - Zeigt bei einer Karte im Zustand `INTRODUCED` zuerst nur `title` und die Frage `guess_prompt_md` (fehlt sie: „Was könnte das bedeuten?“). `explanation_md`, `context_md`, Sinnesanker und Beispiele bleiben verborgen.
     - Weiter geht es mit einer getippten Vermutung oder sofort mit `[Weiß ich nicht]`. Bei `sensoryMode == 'commute'` genügt `[Im Kopf beantwortet]`. Es gibt keine Wartezeit.
     - Danach erscheinen Erklärung und Kontext neben der eigenen Vermutung. Die Vermutung wird weder bewertet noch gespeichert, erzeugt kein `ReviewEvent` und zählt nicht als Eingabe für Phase 1. `elapsedMs` beginnt erst mit Phase 1.
     - Die geplante Dauer der Aufgabe bleibt `85 s` (Teil 2.7), damit eine neue Karte nach dem Warm-Up weiter in das 2-Minuten-Budget passt.
   - **Phase 1 (Eigener Denkanstoß / Generation Effect):**
     - `canRevealExamples(userInput, elapsedMs)` gibt **`false`** zurück, solange `userInput.trim().length < 3` **UND** `elapsedMs < 20000` (20 Sekunden Denkzeit-Sperre ohne Punktabzug).
     - Sobald mindestens 3 getrimmte Zeichen eingegeben wurden ODER `elapsedMs >= 20000` erreicht ist, werden die kuratierten Beispielverbindungen freigeschaltet.
     - Zeigt personalisierten Impuls aus `UserKnowledgeProfile` (`interests`, `knownLanguages`).
   - **Phase 2 (Auswahl & Verankerung):**
     - Wahl zwischen eigener Verbindung und kuratierten Beispielen (`example_connections`).
     - Aktualisiert `MnemonicCardState` (`selectedConnectionWord`, `customConnectionMd`) und erzeugt ein `ReviewEvent(phase: 'comprehension', outcome: 'passed', fsrsRating: null, elaborationTimeMs: elapsedMs)`.
   - **Phase 3 (`story_mode` / `leech_rehab`):**
     - Für Karten in `LEECH_PAUSED` (oder optionale Vertiefung).
     - Verlangt eine nicht-leere `elaboratedStoryMd` **UND** die Auswahl von mindestens **2 der 6 Sinnes-Tags** (`movement`, `visual`, `sound`, `smell`, `taste`, `touch`).
     - Bei abstrakten Begriffen wird eine Alltags-Konkretisierung angeleitet.
     - Erfolg erzeugt `ReviewEvent(phase: 'leech_rehab', outcome: 'passed', fsrsRating: null, elaborationTimeMs: elapsedMs)` und aktualisiert `MnemonicCardState`.

2. **`cloze_builder` (`ClozeBuilderEngine`):**
   - Im `10 Min`-Learning-Step: Wortbank-Chips (`>= 48 dp` Touch-Target) zur gestützten Festigung.
   - Im regulären `srs_recall`: Freies Textfeld, ausgewertet über `TextAnswerEvaluator` (Teil 2.5) mit sofortigem Minimalpaar-/Akzent-Feedback (`whyWrongMd`).

3. **`deep_match_memory` (`DeepMatchMemoryEngine`) — Leitspiel 2 (3×4 / 4×3):**
   - Baut ein **12-Karten-Brett** (6 Paare aus 6 **verschiedenen** `chunkId`s).
   - Unterstützt 3 Progressionsstufen aus `memory_pairs`: Stufe 1 (Wort/Audio ↔ Bedeutung), Stufe 2 (Satz ↔ Übersetzung), Stufe 3 (Satz ↔ Grammatikregel).
   - **Offenes Brett:** Alle 12 Karten zeigen ihren Inhalt von Anfang an. Verdeckte Karten sind verboten, weil ein Fehlpaar dann auch aus vergessenen Kartenpositionen entsteht und nicht nur aus fehlendem Wissen.
   - **Fehlpaar-Behandlung:** Erhöht `pairMistakes` **ausschließlich** für die beiden gewählten `chunkId`s und liefert sofort das erklärende 1-Satz-`mismatchRuleMd`.
   - **Zwingende Transfer-Abschlussfrage:** Nach dem 6. gefundenen Paar schaltet die Engine zwingend eine freie `transfer_cloze`-Frage (ausgewertet via `TextAnswerEvaluator`) für genau den Chunk mit den **meisten** `pairMistakes` frei (Tie-Break: **niedrigste `fsrsStability`**; sekundärer Tie-Break: lexikographisch kleinste `chunkId` für Determinismus).
   - **Einzel-Chunk-Wertung (keine Kollektivstrafe!):** Beim Abschluss werden exakt **6 separate `ReviewEvent`s** mit identischer `sessionGroupId` erzeugt:
     - `0` Fehler auf Chunk → `Good (3)` (bzw. `Easy (4)` ausschließlich auf dem Transfer-Chunk bei sofortiger exakter Lösung **UND** `confidence == 3`),
     - `1` Fehler auf Chunk → `Hard (2)`,
     - `>= 2` Fehler auf Chunk **ODER** verfehlte Transferfrage auf dem Transfer-Chunk → `Again (1)`.
   - **Zuordnen ist kein freier Abruf:** Die 5 Events ohne Transferfrage tragen `metadata_json.recall_mode = 'matching'`. Das Event des Transfer-Chunks trägt den Schlüssel nicht. Die Wirkung steht in Teil 3.4 (Mastery-Übergang).

4. **`concept_sorter` (`ConceptSorterEngine`):**
   - Interleaving von **4–6 Beispielen** über **2–3 verwechselbare Kategorien** (z. B. *Indefinido* vs. *Imperfecto* oder *por* vs. *para*).
   - Reine Zustandslogik für drag-freie 1-Tap-Auswahl (`selectItem` → `assignCategory`) mit sofortiger Erklärung (`whyWrongMd`) bei Fehlzuordnung und chunk-genauer `ReviewEvent`-Erzeugung (0 Fehler = `Good (3)`, 1 Fehler = `Hard (2)`, `>= 2` Fehler = `Again (1)`).

5. **`sequence_builder` (`SequenceBuilderEngine`):**
   - Unterstützt Tap-Move und Hoch-/Runter-Operationen (`moveUp`, `moveDown`, `swap`) ohne Drag-Zwang.
   - Markiert bei einem Fehlversuch exakt den **ersten Reihenfolgebruch** (Index der ersten abweichenden Position).
   - Rating: `0` Fehlversuche = `Good (3)`, `1` Korrektur = `Hard (2)`, `>= 2` Fehlversuche = `Again (1)`.

6. **`error_detective` (`ErrorDetectiveEngine`):**
   - Zweistufiges Anti-Rate-Design: Der Lernende muss (1) das fehlerhafte Segment markieren **UND** (2) die richtige Korrekturbegründung wählen.
   - Zählt **nur dann** als `Good (3)`, wenn **beide** Stufen im ersten Anlauf korrekt gelöst wurden; nur eine Stufe korrekt nach Korrektur = `Hard (2)`; falsche Identifikation oder falsche Begründung = `Again (1)`.

7. **`labeling_game` (`LabelingGameEngine`):**
   - Erzwingt strukturell `options.length >= pins.length + 2` (verhindert Ausschlussprinzip beim letzten Pin; wirft bei Verletzung `ArgumentError`).
   - Liefert bei jeder Fehlzuordnung das spezifische `whyMd` des gewählten Distraktors/Pins.
   - Rating: `0` Fehlzuordnungen = `Good (3)`, `1` Fehlzuordnung = `Hard (2)`, `>= 2` = `Again (1)`.

8. **`reverse_recall` (`ReverseRecallEngine`):**
   - Nutzt `TextAnswerEvaluator` (Teil 2.5) in umgekehrter Abrufrichtung (z. B. Deutsch → Spanisch inkl. Artikel).
   - Deckelt bei `hintsUsed >= 1` das resultierende Rating zwingend auf maximal `Hard (2)` (ein `Good (3)` oder `Easy (4)` wird auf `Hard (2)` herabgestuft; `Again (1)` bleibt `Again (1)`).

9. **`mini_feynman` (`MiniFeynmanEngine`):**
   - **Stufe 1 (Selbst erklären):** Der Lernende erklärt das Thema zuerst in einem eigenen Satz. Die Bausteine bleiben verborgen, bis der getrimmte Text nicht leer ist oder `[Überspringen]` gewählt wurde. Bei `sensoryMode == 'commute'` genügt `[Im Kopf erklärt]`.
   - Der eigene Satz wird nicht automatisch bewertet und nicht gespeichert. Überspringen ändert weder `outcome` noch Rating.
   - **Stufe 2 (Vergleichen):** Präsentiert neben dem eigenen Satz Erklärbausteine der Typen `correct_simple` (genau 2), `jargon_trap` und `misconception`.
   - Prüft die Auswahl der genau 2 `correct_simple`-Bausteine. Nur diese Auswahl bestimmt `outcome`.
   - Nach der Auflösung fragt die App „Was hat in deinem Satz gefehlt?“. Der Lernende beantwortet das für sich, ohne Eingabe.
   - `estimated_seconds` der Aufgabe enthält die Zeit für den eigenen Satz.
   - In `phase == 'comprehension'`: erzeugt `ReviewEvent(phase: 'comprehension', outcome: passed ? 'passed' : 'failed', fsrsRating: null)`.
   - Als `phase == 'calibration'`-Check auf einer `MASTERED`-Karte: bei Erfolg `outcome: 'passed'`, `fsrsRating: null`; bei Fehlschlag `outcome: 'failed'`, `fsrsRating: null`, was im `ReviewEventApplier` den Rückstufungsübergang `MASTERED -> IN_SRS` auslöst.

10. **`ConfidenceBetEvaluator` (`confidence_bet_evaluator.dart`):**
    - Konfidenzstufen vor dem Aufdecken: `1` (*Geraten*) = `0.33`, `2` (*Unsicher*) = `0.66`, `3` (*Sicher*) = `0.95`.
    - Berechnet das rollierende Kalibrierungs-Delta über die letzten `N` bewerteten Events:
      $$\Delta = \text{erwartete Konfidenzquote} - \text{objektive Trefferquote}$$
      (wobei ein Treffer `fsrsRating >= 2` bzw. `outcome == 'passed'` ist).
    - Blockiert `Easy (4)` zwingend bei `confidence < 3` (stuft auf `Good (3)` herunter).
    - Triggert Kalibrierungs-Checks (`shouldTriggerCalibrationCheck == true`), sobald Überkonfidenz vorliegt (`Delta > +0.12` bei ausreichender Stichprobe, Standard mind. 5 Events).

### Teil 2.5 — Sprachsensible Eingabeprüfung (`TextAnswerEvaluator`)

Blindes `Levenshtein <= 1` ist **verboten**, weil es bedeutungsunterscheidende Minimalpaare falsch-positiv durchlässt. `TextAnswerEvaluator` prüft streng in dieser Reihenfolge:

1. **(a) Exakter Treffer** (nach Whitespace-Trimming/Kollabieren & Case-Folding):
   - → `Good (3)` (bzw. `Easy (4)` **nur** wenn `confidence == 3` **und** schnelle Antwort, z. B. `responseTimeMs <= 4000`, und keine Hinweise genutzt).
2. **(b) Minimalpaar- oder Distraktor-Treffer** (Vergleich gegen `strictMinimalPairs` und bekannte Distraktoren, z. B. `"la pata"`, `"el plato"` gegen `"el pato"`, `"el"` vs. `"él"`, `"ano"` vs. `"año"`):
   - → zwingend **`Again (1)`** mit dem spezifischen `whyWrongMd` dieses Eintrags!
3. **(c) Reine Diakritika-/Akzent-Abweichung** (Diakritika-normalisierte Antwort stimmt mit Zielantwort überein UND kollidiert mit keinem `strictMinimalPair`):
   - → **`Hard (2)`** mit klarem Akzent-/Diakritika-Hinweis.
4. **(d) Isolierter Tippfehler (`Levenshtein == 1`)** — **erst** ab normalisierter Wortlänge **`>= 5`** Zeichen und nur ohne Minimalpaar-Treffer:
   - → **`Hard (2)`** mit Tippfehler-Hinweis.
5. **(e) Alle übrigen Abweichungen:**
   - → **`Again (1)`** mit fachlichem Hinweis.

### Teil 2.6 — Multisensorik (`SensoryCueResolver`)

Unterstützt alle **6 Sinneskanäle**: `movement`, `visual`, `sound`, `smell`, `taste`, `touch`.
- `sensoryMode == 'active'`: formuliert konkrete physische Ausführung / lautes Aussprechen / Gestik (Enactment Effect).
- `sensoryMode == 'commute'`: formuliert stille, innere motorische/sensorische Simulation (Mental Imagery für Bus/Bahn/Büro).

### Teil 2.7 — Sekunden-Session-Budgeter (`SessionQueueBuilder`)

Rechnet strikt in **Sekunden** über `budgetSeconds = budgetMinutes * 60` (`120 s`, `300 s`, `600 s`) auf Basis der `estimatedSeconds` jedes Tasks (niemals starre Kartenanzahl!). Die Summe der geplanten Task-Sekunden überschreitet `budgetSeconds` nicht (Ausnahme: eine einzelne unabdingbare erste Aufgabe, falls sie größer als ein sehr kleines Restbudget ist, wird nicht doppelt eingeplant; regulär strikt `totalSeconds <= budgetSeconds`).

#### Verbindliche Planungsreihenfolge
1. **Tägliches Brain Warm-Up:** `30 s` (einmal pro Tag, wenn noch nicht absolviert und vom Nutzer nicht übersprungen).
2. **Fällige `10 Min`-Learning-Steps** (`lifecycleState == 'IN_SRS' && learningStepIndex == 0 && nextReviewUtc <= nowUtc`).
3. **Fällige SRS-Karten** (`lifecycleState` in `{'IN_SRS', 'MASTERED'}`, `learningStepIndex >= 1` und `nextReviewUtc <= nowUtc`). Gemeisterte Karten werden bei Fälligkeit wie jede andere SRS-Karte abgefragt und zählen auch zum Backlog:
   - Falls mindestens **6 kompatible fällige Chunks** desselben Moduls mit `memory_pairs` vorliegen und mindestens `105 s` Budget verbleiben, werden 6 davon automatisch zu **1 `deep_match_memory`** (`105 s`) gebündelt.
   - Übrige fällige SRS-Karten werden einzeln nach ihren `estimatedSeconds` eingeplant.
4. **Maximal 1 `LEECH_PAUSED`-Rehab** (`65 s`), falls Budget reicht.
5. **Neue `INTRODUCED`-Chunks** (`85 s` für `connection_smith`), **NUR** wenn kein schwerer Backlog vorliegt.

#### Zweistufige Backlog-Priorisierung & Interleaving
- **Backlog-Schutz:** Übersteigt die geschätzte Gesamtzeit aller überfälligen SRS-Karten **`2 * budgetSeconds`**, werden zwingend **`0` neue Chunks** eingeplant.
- **Zweistufige Sortierung fälliger SRS-Karten** (über berechnetes `R = retrievability(elapsedDays, stability)`):
  1. **Stufe 1 (Rettungsfenster):** Alle Karten mit `0.70 <= R <= targetRetention`, sortiert **aufsteigend** nach `|targetRetention - R|` (Karten am nächsten am Zielretentions-Kippunkt zuerst retten).
  2. **Stufe 2 (Überfällig / kritisch):** Alle Karten mit `R < 0.70`, sortiert **absteigend** nach `fsrsStability` (wertvollste bereits aufgebaute Langzeit-Spuren zuerst sichern).
  3. *(Falls darüber hinaus noch fällige Karten mit `R > targetRetention` existieren, folgen diese aufsteigend nach `R`.)*
- **Interleaving-Regel:** Es dürfen niemals mehr als **2** Einzel-Karten desselben `conceptId` direkt hintereinander in der Queue stehen (sofern alternative Konzepte in der Kandidatenmenge verfügbar sind). Die Planungsreihenfolge der Kategorien geht vor: Alternativen werden nur innerhalb der laufenden Kategorie gesucht. Gezählt wird auch über die Grenze zwischen zwei Kategorien hinweg.

### Teil 2.8 — Alltagsaufgabe

Die Alltagsaufgabe holt das Gelernte aus der App heraus. Der Lernende spricht oder schreibt selbst, die App stellt nur die Aufgabe und fragt später nach.

- **Inhalt:** optionaler Schlüssel `everyday_task_md` im Payload der `connection_smith`-Aufgabe eines Chunks (Teil 5.1), z. B. „Bitte heute einmal laut um la cuenta.“ Die Aufgabe ist ohne Internet, ohne Kosten und auch allein lösbar.
- **Auswahl:** höchstens **eine** pro Sitzung, in `S-11`. Infrage kommen Chunks der Sitzung mit `everyday_task_md`, die mit `fsrsRating >= 3` beantwortet wurden und nicht `ARCHIVED` sind. Es gewinnt die niedrigste `fsrsStability`, bei Gleichstand die kleinste `chunkId`. Ohne Treffer oder bei einer noch offenen Aufgabe erscheint keine neue.
- **Annehmen:** `[Nehme ich mit]` oder `[Heute nicht]`. Nur das Annehmen erzeugt ein Event.
- **Rückmeldung:** `S-02` zeigt die offene Aufgabe beim nächsten Start als ruhige Karte mit `[Geschafft]`, `[War schwierig]` und `[Nicht gemacht]`. Die Karte blockiert den Start der Sitzung nicht. Nach 7 Tagen ohne Antwort oder bei einem archivierten Chunk verschwindet sie ohne Event und ohne Hinweis.
- **Speicherung ohne neue Tabelle:** je ein `ReviewEvent` mit `phase: 'comprehension'`, `outcome: 'skipped'`, `fsrsRating: null`, `confidenceLevel: null` und `metadata_json.everyday_task` in `{'accepted', 'done', 'hard', 'not_done'}`. Nach Teil 3.1 ändert ein solches Event weder FSRS-Werte noch `lifecycleState`.
- **Offen** ist eine Aufgabe, wenn das kanonisch letzte Event mit `everyday_task` über alle Chunks den Wert `'accepted'` hat und höchstens `7 * 86400` Sekunden alt ist.
- **Keine Wertung:** Die Rückmeldung ist eine Selbstauskunft. Sie zählt weder für Trefferquote und Kalibrierung noch für das Wochenziel. Es gibt keine Erinnerung, keine Serie und keinen Tadel.

---

## Teil 3 — FSRS-6-Algorithmus, Zustandsautomat & Deterministisches Replay

### Teil 3.1 — Event-Phasen, Ratings & Denkzeit-Schutz

- Jede Lernaktion schreibt ein unveränderliches `ReviewEvent` mit:
  - `phase`: `'comprehension'` | `'srs_recall'` | `'leech_rehab'` | `'calibration'`
  - `outcome`: `'passed'` | `'failed'` | `'skipped'`
  - `fsrsRating`: `null` (bei `comprehension`, `leech_rehab`, `calibration` sowie bei `outcome == 'skipped'`) oder `1` (*Again*), `2` (*Hard*), `3` (*Good*), `4` (*Easy*) bei bewertetem `srs_recall`.
  - `elaborationTimeMs`: reine Verarbeitungs-/Denkzeit in Millisekunden.
- **Übersprungene Events (`outcome == 'skipped'`):** Ein Event mit `outcome == 'skipped'` (in jeder Phase, einschließlich `srs_recall` mit `fsrsRating == null`) ändert weder FSRS-Werte noch `lifecycleState` (deterministischer No-Op).
- **Denkzeit-Schutz-Invariante (`UT-05`):** `elaborationTimeMs` beeinflusst **niemals** `fsrsDifficulty` oder `fsrsStability`. Langsames, gründliches Nachdenken wird nicht bestraft.

### Teil 3.2 — Zielretention & Rettungsfenster

- Nutzer-Zielretention `r` liegt im geschlossenen Intervall `[0.80, 0.95]` (Standard: `0.90`).
- Das Rettungsfenster für `SessionQueueBuilder` ist `[0.70, r]`.

### Teil 3.3 — Determinismus & `DateTime.now()`-Verbot

- In `ReviewEventApplier.applyReviewEvent(...)` und `EventReplayEngine.replayChunk(...)` ist **`DateTime.now()` zu 100 % verboten**.
- Alle Zeitberechnungen nutzen ausschließlich `event.timestampUtc` (`int` Unix-Epoch-Sekunden) und schreiben `state.lastReviewUtc = event.timestampUtc` fort:
  ```dart
  final double elapsedDays = state.lastReviewUtc == null
      ? 0.0
      : math.max(0.0, (event.timestampUtc - state.lastReviewUtc!) / 86400.0);
  ```

### Teil 3.4 — Exakte FSRS-6-Mathematik, `10 Min`-Learning-Step & Leech-Automat

#### Default-Preset `fsrs6_default_v1` (21 Gewichte `w[0]..w[20]`)

```dart
const List<double> fsrs6DefaultWeights = <double>[
  0.212,  // w0:  S0(Again)
  1.2931, // w1:  S0(Hard)
  2.3065, // w2:  S0(Good)
  8.2956, // w3:  S0(Easy)
  6.4133, // w4:  D0 Basis
  0.8334, // w5:  D0 Skalierung
  3.0194, // w6:  Difficulty-Delta
  0.001,  // w7:  Mean-Reversion-Gewicht
  1.8722, // w8:  Recall-Stabilitätsfaktor (exp)
  0.1666, // w9:  Stabilitäts-Dämpfungsexponent
  0.796,  // w10: Retrievability-Einfluss (Recall)
  1.4835, // w11: Lapse-Basis
  0.0614, // w12: Lapse-Difficulty-Exponent
  0.2629, // w13: Lapse-Stability-Exponent
  1.6483, // w14: Lapse-Retrievability-Einfluss
  0.6014, // w15: Hard-Penalty
  1.8729, // w16: Easy-Bonus
  0.5425, // w17: Same-Day-Basis
  0.0912, // w18: Same-Day-Offset
  0.0658, // w19: Same-Day-Stabilitäts-Exponent
  0.1542, // w20: Power-Law-Vergessenskurven-Decay
];
```

#### Exakte FSRS-6-Formeln (`lib/core/fsrs/fsrs6_math.dart`)

1. **Gekoppelter Kurvenfaktor (erzwingt exakt `R(S, S) == 0.90`):**
   $$\text{factor} = 0.9^{-1.0 / w_{20}} - 1.0$$
2. **Vergessenskurve (`retrievability`):**
   $$R(t, S) = \left(1 + \text{factor} \cdot \frac{t}{S}\right)^{-w_{20}}$$
   Für $t = S$ gilt mathematisch exakt $R(S, S) = (0.9^{-1/w_{20}})^{-w_{20}} = 0.90$.
3. **Invertierte Intervallformel (`nextIntervalDays` für $r \in [0.80, 0.95]$):**
   $$I(S, r) = \frac{S}{\text{factor}} \cdot \left(r^{-1.0 / w_{20}} - 1.0\right)$$
4. **Initialzustand bei erster SRS-Wertung ($G \in \{1, 2, 3, 4\}$):**
   $$S_0(G) = w_{G-1}, \qquad D_0(G) = \operatorname{clamp}\!\left(w_4 - e^{w_5 \cdot (G - 1)} + 1.0,\; 1.0,\; 10.0\right)$$
5. **Schwierigkeits-Update (Folge-Reviews):**
   $$\Delta D(G) = -w_6 \cdot (G - 3), \qquad D' = D + \Delta D(G) \cdot \frac{10.0 - D}{9.0}$$
   $$D_{\text{new}} = \operatorname{clamp}\!\left(w_7 \cdot D_0(4) + (1.0 - w_7) \cdot D',\; 1.0,\; 10.0\right)$$
6. **Stabilitäts-Update:**
   - **Same-Day-Review ($t < 1.0$ Tag):**
     $$S_{\text{inc}} = e^{w_{17} \cdot (G - 3 + w_{18})} \cdot S^{-w_{19}}$$
     Für $G \ge 3$ gilt $S_{\text{inc}} = \max(1.0, S_{\text{inc}})$; $S_{\text{new}} = \max(0.01, S \cdot S_{\text{inc}})$.
   - **Recall ($t \ge 1.0$ Tag und $G \in \{2, 3, 4\}$):**
     $$S_{\text{new}} = S \cdot \left(e^{w_8} \cdot (11.0 - D) \cdot S^{-w_9} \cdot \left(e^{w_{10} \cdot (1.0 - R)} - 1.0\right) \cdot p_{\text{hard}} \cdot b_{\text{easy}} + 1.0\right)$$
     mit $p_{\text{hard}} = w_{15}$ für $G = 2$ (sonst $1.0$) und $b_{\text{easy}} = w_{16}$ für $G = 4$ (sonst $1.0$).
   - **Forgetting / Lapse ($t \ge 1.0$ Tag und $G = 1$):**
     $$S_f = w_{11} \cdot D^{-w_{12}} \cdot \left((S + 1.0)^{w_{13}} - 1.0\right) \cdot e^{w_{14} \cdot (1.0 - R)}$$
     $$S_{\text{new}} = \max\!\left(0.01,\; \min(S_f, S)\right)$$

#### Zustandsübergänge (`ReviewEventApplier.applyReviewEvent`)

1. **Cold Start — `phase == 'comprehension'` (`fsrsRating == null`):**
   - Bei `outcome == 'passed'`:
     - `lifecycleState = 'IN_SRS'`
     - `learningStepIndex = 0`
     - `lastReviewUtc = ts`
     - `nextReviewUtc = ts + 600` (exakt **10 Minuten**)
     - `reps` bleibt unverändert (`0`), `fsrsStability` und `fsrsDifficulty` werden noch nicht durch ein SRS-Intervall verändert.
   - Bei `outcome == 'failed'` oder `'skipped'`: Zustand bleibt unverändert (nur `lastEventId`/`updatedAtUtc` nachführen).

2. **`10 Min`-Learning-Step — `phase == 'srs_recall'` bei `learningStepIndex == 0`:**
   - Bei `rating >= 2` (`Hard`/`Good`/`Easy`):
     - `learningStepIndex = 1`
     - `reps = state.reps + 1` (wird `1` beim Cold Start; behält historischen Zähler bei Post-Leech-Wiedereinstieg)
     - Berechnet initiale FSRS-6-Werte `S = S_0(rating)` und `D = D_0(rating)` (bei Post-Leech-Wiedereinstieg wird `S` sicher auf `S_0(rating)` neu initialisiert, `lapsesTotal` bleibt unverändert).
     - Berechnet das erste Mehrtages-Intervall `intervalDays = max(1.0, I(S, targetRetention))` (`>= 1 Tag`).
     - `nextReviewUtc = ts + (intervalDays * 86400).round()`, `lastReviewUtc = ts`, `needsRecheck = false`.
   - Bei `rating == 1` (`Again`):
     - `learningStepIndex` bleibt `0`, `nextReviewUtc = ts + 600` (erneuter 10-Min-Schritt).
     - **Leech-Zählung:** `lapsesTotal += 1`, `lapsesSinceLeech += 1`; falls `lapsesSinceLeech >= 4`, dann `lifecycleState = 'LEECH_PAUSED'`.

3. **Regulärer SRS-Recall — `phase == 'srs_recall'` bei `learningStepIndex >= 1`:**
   - Berechnet `elapsedDays = max(0.0, (ts - lastReviewUtc) / 86400.0)` und `R = retrievability(elapsedDays, S)`.
   - Aktualisiert `D_new` und `S_new` gemäß FSRS-6-Formeln, setzt `lastReviewUtc = ts`, `needsRecheck = false`.
   - **Wenn `rating == 1` (`Again`):**
     - `lapsesTotal += 1`
     - `lapsesSinceLeech += 1`
     - **NUR in diesem `rating == 1`-Zweig** wird geprüft: `if (lapsesSinceLeech >= 4) lifecycleState = 'LEECH_PAUSED'`.
     - Falls nicht `LEECH_PAUSED`: `lifecycleState = 'IN_SRS'`, `nextReviewUtc = ts + 600` (Relearning-Schritt).
   - **Wenn `rating >= 2` (`Hard`/`Good`/`Easy`):**
     - `reps += 1`
     - `lapsesTotal` und `lapsesSinceLeech` werden **NICHT** verändert und es erfolgt **KEINE** `LEECH_PAUSED`-Prüfung!
     - `intervalDays = max(1.0, I(S_new, targetRetention))`
     - `nextReviewUtc = ts + (intervalDays * 86400).round()`
     - **Mastery-Übergang:** Erreicht eine Karte in `IN_SRS` `S_new >= 21.0` Tage **und** `reps >= 4` **und** `rating >= 3`, wechselt sie zu `lifecycleState = 'MASTERED'`. Trägt das Event `metadata_json.recall_mode == 'matching'` (Teil 2.4), bleibt die Karte in `IN_SRS`; FSRS-Werte, `reps` und Fälligkeit ändern sich wie sonst. Den Wechsel löst dann der nächste passende Abruf ohne diesen Schlüssel aus. Eine bereits gemeisterte Karte bleibt nach erfolgreichem Zuordnen `MASTERED`.

4. **Leech-Rehabilitation — `phase == 'leech_rehab'` (`fsrsRating == null`):**
   - Bei `outcome == 'passed'`:
     - `lifecycleState = 'IN_SRS'`
     - `lapsesSinceLeech = 0` (**`lapsesTotal` bleibt unverändert!**)
     - `learningStepIndex = 0`
     - `lastReviewUtc = ts`
     - `nextReviewUtc = ts + 600` (10-Min-Festigung nach neuer Geschichte).
   - Da `lapsesSinceLeech` auf `0` zurückgesetzt wurde und `>= 4` nur bei `rating == 1` geprüft wird, kann eine rehabilitierte Karte bei späteren `Good`-Reviews niemals fälschlich zurück in `LEECH_PAUSED` fallen.

5. **Kalibrierungs-Check — `phase == 'calibration'` (`fsrsRating == null`):**
   - Bei `outcome == 'failed'` auf einer `MASTERED`-Karte: Rückstufung `MASTERED -> IN_SRS`, `nextReviewUtc = ts + 86400`, `lastReviewUtc = ts`.
   - Bei `outcome == 'passed'`: `lifecycleState` bleibt unverändert (`lastReviewUtc = ts`).

---

## Teil 4 — Material Design 3 UI-Architektur (Zone A & Zone B)

### Teil 4.1 — MD3-Theme & Barrierefreiheits-Tokens (`app_theme.dart`)

- Reines Material Design 3 (`useMaterial3: true`), Light & Dark `ColorScheme` mit WCAG-AA-Kontrast `>= 4.5:1`.
- Mindest-Touch-Target für alle interaktiven Elemente: `48x48 dp` (`MaterialTapTargetSize.padded`, `minimumSize: Size(48, 48)`).
- Respektiert konsequent `MediaQuery.disableAnimations` (Crossfade / unmittelbarer Wechsel statt Slide/Flip).

### Teil 4.2 — Adaptive Shell & Breakpoints (`adaptive_shell.dart`)

- `< 600 dp` (*Compact*): `NavigationBar` unten.
- `600–839 dp` (*Medium*): `NavigationRail` links.
- `>= 840 dp` (*Expanded*): `NavigationRail` links + zentriertes 2-Spalten-/MaxWidth-Layout (`maxWidth: 1120 dp`).
- **4 Hauptziele:** *Heute* (`S-02`), *Themenpfad* (`S-03`), *Gehirn & Wissen* (`S-04`), *Fortschritt* (`S-05`).
- **TopAppBar-Aktionen:** *Grounded Suche* (`S-06`) und *Einstellungen/Vault* (`S-07`).

### Teil 4.3 — Screen-Katalog (`S-01` bis `S-11`)

#### Zone A — Orientierung, Planung & Wissen
- **`S-01` (`onboarding_screen.dart`):** Datensparsames lokales Setup ohne Account-Zwang (Alltagsinteressen, bekannte Sprachen, Wochenziel 1–7 Tage, Zeitbudget 2/5/10 Min, Aktiv-/Unterwegs-Modus).
- **`S-02` (`today_dashboard_screen.dart`):** `ElevatedCard` (`RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))` / `Shape.ExtraLarge`) mit 1-Tap-Start (mit Warm-Up oder Direktstart), `SegmentedButton` für `2 / 5 / 10 Min`, Aktiv-/Unterwegs-Umschalter, druckfreies Wochenziel inkl. Freeze-Anzeige (keine strafenden Streaks!) und ruhige optionale Wissens-Vorschaukarte. Eine offene Alltagsaufgabe erscheint als eigene Karte mit drei Antworten (Teil 2.8).
- **`S-03` (`topic_path_screen.dart`):** Module & `ConceptNodes` mit ihren Prerequisites, Status-Chips (`LOCKED`, `INTRODUCED`, `IN_SRS`, `MASTERED`, `LEECH_PAUSED`) und direktem Einstieg in wartende Leech-Überarbeitungen.
- **`S-04` (`brain_news_screen.dart`):** Saubere Tab-Trennung *Praxis-Tipps & Tricks* vs. *Peer-Reviewed Forschungs-News*, Themen-`FilterChip`s, und bei jeder Forschungs-News zwingend sichtbares **Evidenz-Badge** (`Human-RCT`, `Meta-Analyse`, `Beobachtungsstudie`, `Tiermodell / präklinisch`), Praxis-Takeaway, Zitat, Datum und DOI/Quellen-Link.
- **`S-05` (`progress_calibration_screen.dart`):** Effektive Retentionsrate vs. Zielwert, Stabilitätsverteilung, Leech-Quote und Kalibrierungs-Delta (Konfidenz vs. objektive Trefferquote) — ohne Punkte-/Ranglisten-Gamification.
- **`S-06` (`grounded_search_screen.dart`):** Geerdete Antworten mit klickbaren Quellenverweisen auf die eigenen `MicroChunks`, Notebook-Sync-Trigger (mit explizitem Opt-In-Schalter für anonymisierte Leech-Themen) und Deep-Link zu Gemini Notebook.
- **`S-07` (`settings_backup_screen.dart`):** FSRS-Zielretentions-Slider (`80–95 %`), `.lernbackup`-Export & -Import mit Passphrase, Obsidian-Vault-Pfad & Quarantäne-Konfliktdatei-Anzeige, DSGVO-Export (`JSON + Markdown`) und zweistufig bestätigter Button für den rückstandslosen **In-App-Komplett-Wipe** (`WipeService`).

#### Zone B — Absolute kognitive Ruhe (Lern-Session)
- **`S-08` (`brain_warmup_view.dart`):** Täglicher Aufwärm-Impuls mit ruhigem Fortschrittsbalken und sofort klickbarem `[Direkt zum Lernen ->]`-Skip-Button (`>= 48x48 dp`).
- **`S-09` (`focus_session_screen.dart`):** Rendert **weder** `NavigationBar` **noch** `NavigationRail`, **keine** News-Banner, **keine** dekorativen Animationen. Oben ausschließlich Schließen/Pause-Button `[X]` (Hinweis: jede bisherige Antwort ist bereits gespeichert!) + ruhiger `LinearProgressIndicator`. Inhalt in zentrierter Karte (`maxWidth: 640 dp`) + sachliches `ModalBottomSheet` für Fehlererklärungen. Akzeptiert einen injizierbaren Task-Body-Builder-Callback für entkoppelte Widget-Tests (`IT-04`).
- **`S-10` (`leech_story_workshop_view.dart`):** Zeigt das gespeicherte `selectedConnectionWord`, die 6 Sinnes-`FilterChip`s (mind. 2 Pflicht), Geschichten-Anleitung (inkl. Alltags-Konkretisierung bei abstrakten Begriffen) und Texteingabefeld zur Rehabilitation von `LEECH_PAUSED`-Karten.
- **`S-11` (`session_summary_view.dart`):** Ruhiger 5-Sekunden-Abschlussbericht (gefestigte/neue Chunks, Kalibrierungs-Hinweis, Wochenziel-Status — kein Konfetti, keine Sounds). Darunter höchstens eine Alltagsaufgabe mit `[Nehme ich mit]` und `[Heute nicht]` (Teil 2.8).

### Teil 4.4 — Barrierefreie Spiel-Widgets in Zone B (`lib/ui/zone_b/widgets/`)

1. `connection_smith_and_cloze_widgets.dart`: Verbindungs-Schmied mit Vermutung vor der Erklärung (Phase 0), ruhigem 20s-Denkzeit-Indikator, Profil-Anker, Beispiel-Auswahlkarten, Audio-Trigger und Multisensorik-Anzeige (`active`/`commute`) sowie Cloze-/Reverse-Recall-Widget (Wortbank-Chips `>= 48 dp` im Learning-Step, freies Textfeld mit Akzent-/Minimalpaar-Feedback im SRS).
2. `deep_match_memory_widget.dart`: Adaptives `3×4` (*Compact*) bzw. `4×3` (*Medium*/*Expanded*) Karten-Grid mit offenen Karten, `Semantics(liveRegion: true)` für Kartenstatus und 1-Satz-Fehlpaar-Banner (`mismatchRuleMd`), gefolgt von der nahtlosen Einblendung der freien Transfer-Cloze-Frage nach dem 6. Paar.
3. `interactive_task_widgets.dart`: 100 % drag-freie 1-Tap- und Tastatur-Bedienung (`FocusTraversalGroup` / `Shortcuts`) für `concept_sorter`, `sequence_builder` (Hoch/Runter-Buttons), `error_detective` (Segment-Tap → Korrektur-Wahl), `labeling_game` (Pin-Tap → Begriff-Chip) und `mini_feynman` (eigener Satz → Bausteine zum Vergleich).
4. `confidence_bet_bar.dart`: 3 barrierefreie Auswahl-Chips (*Geraten* / *Unsicher* / *Sicher*, je `>= 48 dp` Höhe), respektiert `MediaQuery.disableAnimations`.

---

## Teil 5 — Content-Schema, Obsidian-Format & 13-Regel-CI-Linter

### Teil 5.1 — JSON-Schema `schemas/micro_chunk.schema.json`

Das verbindliche JSON-Schema (Draft 2020-12) für jeden `MicroChunk`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://lernapp.local/schemas/micro_chunk.schema.json",
  "title": "LernApp MicroChunk",
  "type": "object",
  "additionalProperties": false,
  "required": [
    "chunk_id",
    "concept_id",
    "module_id",
    "title",
    "explanation_md",
    "context_md",
    "content_version",
    "content_hash",
    "status",
    "prerequisites",
    "example_connections",
    "sensory_cues",
    "strict_minimal_pairs",
    "memory_pairs",
    "media_assets",
    "task_variants"
  ],
  "properties": {
    "chunk_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "concept_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "module_id": { "type": "string", "pattern": "^[a-z0-9_]+$" },
    "title": { "type": "string", "minLength": 1, "maxLength": 120 },
    "explanation_md": { "type": "string", "minLength": 1 },
    "context_md": { "type": "string", "minLength": 1 },
    "content_version": { "type": "string", "pattern": "^[0-9]+\\.[0-9]+\\.[0-9]+$" },
    "content_hash": { "type": "string", "pattern": "^[a-f0-9]{64}$" },
    "status": { "type": "string", "enum": ["active", "draft", "archived"] },
    "prerequisites": {
      "type": "array",
      "items": { "type": "string" }
    },
    "tags": {
      "type": "array",
      "items": { "type": "string" }
    },
    "example_connections": {
      "type": "array",
      "minItems": 2,
      "items": {
        "type": "object",
        "required": ["keyword", "bridge_md"],
        "additionalProperties": false,
        "properties": {
          "keyword": { "type": "string", "minLength": 1 },
          "bridge_md": { "type": "string", "minLength": 1 }
        }
      }
    },
    "sensory_cues": {
      "type": "array",
      "minItems": 3,
      "maxItems": 6,
      "items": {
        "type": "object",
        "required": ["channel", "active_prompt_md", "commute_prompt_md"],
        "additionalProperties": false,
        "properties": {
          "channel": {
            "type": "string",
            "enum": ["movement", "visual", "sound", "smell", "taste", "touch"]
          },
          "active_prompt_md": { "type": "string", "minLength": 1 },
          "commute_prompt_md": { "type": "string", "minLength": 1 }
        }
      }
    },
    "strict_minimal_pairs": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["distractor", "why_wrong_md"],
        "additionalProperties": false,
        "properties": {
          "distractor": { "type": "string", "minLength": 1 },
          "why_wrong_md": { "type": "string", "minLength": 1 }
        }
      }
    },
    "memory_pairs": {
      "type": "array",
      "minItems": 1,
      "items": {
        "type": "object",
        "required": ["level", "front_md", "back_md", "mismatch_rule_md"],
        "additionalProperties": false,
        "properties": {
          "level": { "type": "integer", "minimum": 1, "maximum": 3 },
          "front_md": { "type": "string", "minLength": 1 },
          "back_md": { "type": "string", "minLength": 1 },
          "mismatch_rule_md": { "type": "string", "minLength": 1 }
        }
      }
    },
    "media_assets": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["type", "path", "alt_text"],
        "additionalProperties": false,
        "properties": {
          "type": { "type": "string", "enum": ["image", "audio"] },
          "path": { "type": "string", "minLength": 1 },
          "alt_text": { "type": "string", "minLength": 1 }
        }
      }
    },
    "task_variants": {
      "type": "array",
      "minItems": 2,
      "items": {
        "type": "object",
        "required": ["task_id", "game_type", "phase", "estimated_seconds", "payload"],
        "additionalProperties": false,
        "properties": {
          "task_id": { "type": "string", "minLength": 1 },
          "game_type": {
            "type": "string",
            "enum": [
              "connection_smith",
              "cloze_builder",
              "deep_match_memory",
              "concept_sorter",
              "sequence_builder",
              "error_detective",
              "labeling_game",
              "reverse_recall",
              "mini_feynman"
            ]
          },
          "phase": {
            "type": "string",
            "enum": ["comprehension", "srs_recall", "leech_rehab", "calibration"]
          },
          "estimated_seconds": { "type": "integer", "minimum": 5, "maximum": 300 },
          "payload": { "type": "object" }
        }
      }
    }
  }
}
```

#### Verbindliche `snake_case`-Payload-Schlüssel für `task_variants.payload` (Schritte 07–09, 14 & 15)
- `connection_smith`: `prompt_md`, `abstract_hint_md` (optional), `guess_prompt_md` (optional, Teil 2.4), `everyday_task_md` (optional, Teil 2.8)
- `cloze_builder` / `reverse_recall`: `prompt_md`, `expected_answer`, `word_bank` (Liste für Learning-Step), `distractors` (Liste von `{ "text": "...", "why_wrong_md": "..." }`), `hints` (optional)
- `concept_sorter`: `categories` (2–3 Einträge), `items` (4–6 Einträge mit `chunk_id`, `text_md`, `correct_category`, `why_wrong_md`)
- `sequence_builder`: `prompt_md`, `ordered_steps` (Liste von `{ "step_id": "...", "label_md": "..." }`)
- `error_detective`: `segments` (Liste mit `segment_id`, `text_md`, `is_error`), `correction_reasons` (Liste mit `reason_id`, `label_md`, `is_correct`, `why_wrong_md`)
- `labeling_game`: `image_asset_path`, `alt_text`, `pins` (Liste mit `pin_id`, `label_hint`, `correct_option_id`), `options` (mind. `pins.length + 2` Einträge mit `option_id`, `label_md`, `why_md`)
- `mini_feynman`: `prompt_md`, `blocks` (Liste mit `block_id`, `text_md`, `kind` in `{'correct_simple', 'jargon_trap', 'misconception'}`, `why_wrong_md`)

### Teil 5.2 — Markdown + YAML-Frontmatter-Konvention

Jede `.md`-Inhaltsdatei (z. B. `assets/content/es_pro_a1_b1/es_a1_042_el_pato.md`) beginnt mit einem YAML-Frontmatter (`--- ... ---`), das alle `snake_case`-Schlüssel aus Teil 5.1 enthält (inkl. `prerequisites`, die auch als `[[Wikilinks]]` notiert sein dürfen), gefolgt vom lesbaren Markdown-Body für Obsidian.

### Teil 5.3 — Alle 13 CI-Linter-Regeln (`tool/content_linter.dart`)

`tool/content_linter.dart` ist sowohl als CLI (`dart run tool/content_linter.dart`, Exit-Code `0` bei Erfolg, `!= 0` bei Verstößen) als auch als importierbare Klasse `ContentLinter({bool requireReadme = true})` nutzbar:

1. **Regel 01 (Wortlimits):** `explanation_md` max. **45 Wörter**; `context_md` und `ConceptNode.summary_md` max. **65 Wörter**.
2. **Regel 02 (Comprehension- & Elaborations-Pflicht):** Jeder aktive `MicroChunk` besitzt mindestens **1 `comprehension`-Aufgabe**, mindestens **1 objektive `srs_recall`-Aufgabe**, mindestens **2 `example_connections`** und mindestens **3 `sensory_cues`**.
3. **Regel 03 (Alt-Text-Pflicht):** Jedes Bild/Medium in `media_assets` sowie jede Markdown-Bildreferenz `![alt](...)` besitzt einen nicht-leeren `alt_text`.
4. **Regel 04 (DAG-Zyklenfreiheit):** Keine Selbstreferenzen, keine Zyklen beliebiger Tiefe und keine fehlenden Zielknoten in `concept_prerequisites`.
5. **Regel 05 (`why_wrong_md`-Pflicht):** Jeder Distraktor in `task_variants`, jedes Element in `strict_minimal_pairs` und jede Fehlzuordnung besitzt eine nicht-leere Erklärung `why_wrong_md` (bzw. `why_md` / `mismatch_rule_md`).
6. **Regel 06 (`>= 6` Memory-Chunks pro Modul):** Jedes Modul enthält mindestens **6** aktive `MicroChunks` mit validen `memory_pairs` (Stufen 1–3), sodass ein volles 3×4-`deep_match_memory` jederzeit bildbar ist.
7. **Regel 07 (Minimalpaar-Konsistenz):** Kein Eintrag in `strict_minimal_pairs` darf (case-/whitespace-normalisiert) identisch mit der Zielantwort (`expected_answer`) einer Aufgabe desselben Chunks sein; alle Minimalpaare müssen nicht-leeres `why_wrong_md` besitzen.
8. **Regel 08 (Evidenz- & Peer-Review-Hygiene bei Studien):** Jeder `StudyNewsItem`-Eintrag mit `category == 'research'` muss `peer_reviewed == 1`, ein gültiges `evidence_level` in `{'human_rct', 'meta_analysis', 'observational', 'animal_preclinical'}`, ein nicht-leeres `citation`, `published_at_utc > 0` sowie einen DOI-/Quellen-Link enthalten. (Insbesondere muss *Ronca et al. 2026* als `human_rct` und *Wen et al. 2026* als `animal_preclinical` klassifiziert sein.)
9. **Regel 09 (Kein Zeitdruck-Flag):** Keine Aufgabe oder Payload darf verbotene Zeitdruck- oder Straf-Schlüssel enthalten (`time_limit_ms`, `timed_countdown`, `countdown_seconds`, `streak_penalty`, `leaderboard_points`).
10. **Regel 10 (XSS- & Path-Traversal-Freiheit):** Keine Text-/Markdown-Felder dürfen `<script`, `<iframe`, Inline-Event-Handler (`onload=`, `onerror=`, `onclick=` usw.), `javascript:`-URIs oder Pfad-Traversals (`../`) enthalten.
11. **Regel 11 (Asset-Existenz):** Alle in `media_assets` oder Markdown referenzierten lokalen Pfade müssen valide sein (kein `../`, keine leeren Pfade) und, sofern ein Asset-Root-Verzeichnis geprüft wird, dort auflösbar/registriert sein.
12. **Regel 12 (SemVer- & Content-Hash-Check):** `content_version` muss streng dem Muster `MAJOR.MINOR.PATCH` entsprechen; `content_hash` muss ein gültiger 64-stelliger hexadezimaler SHA-256-Hash des kanonischen Chunk-Inhalts sein.
13. **Regel 13 (`README.md`-Pflichtquellen-Check, aktiv bei `requireReadme == true`):** `README.md` existiert und enthält die Sektion *„Wissenschaftliche Grundlagen, Erfinder & Quellen“* mit sämtlichen 18 Pflichtquellen aus Teil 7 (inkl. *Ebbinghaus, Woźniak, Jarrett Ye/FSRS, Sweller, Barrouillet & Camos, Roediger & Karpicke, Bjork & Bjork, Paivio, Mayer/Clark/Harp, Slamecka & Graf, Koriat/Dunlosky, Feynman, Atkinson & Raugh, Bower & Clark, Engelkamp/Cohen, Barsalou, Ronca et al. 2026, Wen et al. 2026*).

---

## Teil 6 — 3-Zonen-Filesystem, Sicherheit, Obsidian & ResearchAdapter

### Teil 6.1 — 3-Zonen-Pfadauflösung & Portable-Modus (`app_zones.dart`)

`AppZonesResolver` trennt strikt:
- **Zone 1 (Read-Only App & gebündelte Assets):**
  - Linux: nutzerbeschreibbar unter `~/.local/share/lernapp/bin/` (ausdrücklich **nicht** root-pflichtiges `/opt/`).
  - macOS / Windows / Android / iOS: jeweiliger OS-Standard-App-/Bundle-Pfad über injizierbare Plattform-Parameter.
- **Zone 2 (Löschbarer Cache):** OS-Cache-Verzeichnis (`cache/`).
- **Zone 3 (Persistente Nutzerdaten):** `lernapp.db`, `backups/`, optional verknüpfter externer `obsidianVaultPath`.
- **Portable-Modus:** Existiert neben der Desktop-Executable eine Marker-Datei `.portable`, werden umgeleitet:
  - Zone 2 → `<executableDir>/portable_data/cache/`
  - Zone 3 → `<executableDir>/portable_data/userdata/`
  - `requiresPassphraseUnlock == true` (da kein fester Host-OS-Keyring vorausgesetzt werden kann).
  - Der Portable-Modus liest, schreibt und löscht niemals Einträge im OS-Keyring des Host-Rechners, da sie zu einer installierten App gehören können. Das gilt für Export, Restore, Wipe und Uninstall.

### Teil 6.2 — Keyring, `.lernbackup`, In-App-Wipe & Desktop-Uninstall

1. **`KeyringStore` (`keyring_store.dart`):**
   - Abstraktes Interface (`read`, `write`, `delete`, `deleteAll`).
   - `MethodChannelKeyringStore` (dünne Plattform-Hülle über `MethodChannel('lernapp/keyring')`, ohne Drittpakete).
   - `InMemoryKeyringStore` für Headless-Tests.
   - Niemals Klartext-Persistenz auf Disk oder Ausgabe von Geheimnissen in `toString()` / Logs.
2. **`BackupService` (`backup_service.dart`):**
   - Erstellt portable `.lernbackup`-Archive: Schlüsselableitung via **Argon2id** aus Nutzer-Passphrase + zufälligem Salt, Verschlüsselung der Datenbank-/Export-Payload mit **AES-256-GCM** (`package:cryptography`) und Integritätsprüfung über ein **SHA-256-Manifest** (`format_version`, `created_at_utc`, `salt_b64`, `nonce_b64`, `payload_sha256`, `manifest_sha256`).
   - Falsche Passphrase oder manipulierte Bytes schlagen deterministisch mit spezifischer `BackupVerificationException` fehl.
   - **Pflicht zur Datenbank-Passphrase:** Im Portable-Modus ist `databasePassphrase` beim Export Pflicht. Beim Restore ist sie Pflicht, sobald das Ziel portabel ist oder das Backup `requires_passphrase_unlock = true` trägt. Fehlt sie oder ist sie leer, bricht der Vorgang mit `BackupVerificationException` ab, bevor eine Datei oder ein Schlüssel verändert wird. Jeder Export und jeder Restore öffnet die Datenbank vorher mit ihrem Schlüssel und prüft sie mit `PRAGMA integrity_check`.
   - **Pre-Update-Snapshot-Rotation:** Vor Schema-/Content-Updates wird automatisch ein Snapshot in `backups/` abgelegt; es bleiben stets maximal die **letzten 5 Snapshots** erhalten (älteste werden rotiert).
3. **`WipeService` (`wipe_service.dart`):**
   - Schließt `AppDatabase` geordnet.
   - Löscht restlos: Zone 3 App-DB (`lernapp.db`, `-wal`, `-shm`, `-journal`), `backups/`, Zone 2 Cache und **alle** `KeyringStore`-Einträge (essentiell auf iOS/Android, da iOS-Keychain-Einträge App-Deinstallationen überleben). Im Portable-Modus bleibt der OS-Keyring des Host-Rechners unberührt.
   - **Tabu:** Ein konfigurierter externer `obsidianVaultPath` wird **niemals** gelöscht oder modifiziert.
4. **`DesktopUninstallHelper` (`desktop_uninstall_helper.dart`):**
   - Unterstützt das CLI-Flag `--uninstall` sowie eine GUI-Vorbereitung auf Desktop:
     - **Option A:** Nur App/Zone 1 + Zone 2 entfernen, Zone 3 (`lernapp.db` & `backups/`) behalten.
     - **Option B:** Optionales `.lernbackup` exportieren + Zone 2, Zone 3 App-Daten und `KeyringStore` rückstandslos löschen; ein externer Obsidian-Vault bleibt garantiert unberührt. Im Portable-Modus bleibt der OS-Keyring des Host-Rechners unberührt.

### Teil 6.3 — Obsidian-Vault-Importer & Markdown-Sanitizer

1. **`ObsidianVaultService` (`obsidian_vault_service.dart`):**
   - **`.obsidian/`-Tabu:** Das Verzeichnis `.obsidian/` wird ausnahmslos ignoriert (weder Lese- noch Schreibzugriff!).
   - **Dateistabilitäts-Debounce:** Geänderte `.md`-Dateien werden erst eingelesen, wenn Dateigröße + `mtime` mindestens **`2000 ms`** stabil geblieben sind **und** sich der SHA-256-Hash geändert hat.
   - **Wikilinks:** Löst `[[Wikilinks]]` bzw. `[[target|alias]]` im Feld `prerequisites` sauber in kanonische `concept_id`-/`chunk_id`-Referenzen auf.
   - **Sync-Konflikt-Quarantäne:** Dateien mit Mustern `*sync-conflict*`, `*conflicted copy*` oder `*_conflict*` (case-insensitiv) werden **niemals** importiert und überschreiben keinen aktiven Chunk; sie werden in eine Quarantäne-Liste für `S-07` gemeldet.
   - **Inbox-Regel:** Dateien unter `Inbox/` werden ausnahmslos nur mit `status = 'draft'` importiert.
   - **Gerätespezifischer Status-Export:** Optionaler Lernstatus-Export schreibt ausschließlich nach `_lernapp_status/<device_id>.md` (Single-Writer pro Gerät).
   - **Ignore-Vorlagen:** Stellt fertige Vorlagen für `.stignore` (Syncthing) und `.gitignore` bereit.
2. **`SafeMarkdownSanitizer` (`safe_markdown_sanitizer.dart`):**
   - Entfernt bzw. blockiert `<script>`, `<iframe>`, Inline-HTML-Event-Handler (`onload=`, `onerror=`, `onclick=`, usw.), `javascript:`-URIs sowie Pfad-Traversals (`../`, `..\\`, URL-kodiert `%2e%2e`) außerhalb des Vault-Medienordners.

### Teil 6.4 — `ResearchAdapter` & 8-Punkte-Security-Checkliste (`research_adapter.dart`)

`ResearchAdapter` definiert die optionale Anbindung an Gemini Notebook / Grounded RAG; `GoogleGeminiResearchAdapter` implementiert sie über `dart:io` `HttpClient` bzw. einen injizierbaren HTTP-Port (mit sauberem Offline-/Mock-Fallback, wenn kein OAuth-Token hinterlegt ist).

**Verbindliche 8-Punkte-Security- & Privacy-Checkliste:**
1. **Modul-Bündelung (`<= 40` Quellen):** Chunks werden **pro Modul** gebündelt (maximal `40` Quellen pro Notebook als Sicherheitsabstand zum 50-Quellen-Limit).
2. **Rate-Limit-Drosselung & Backoff:** Maximal **`15` Requests pro Minute** mit exponentiellem Backoff bei HTTP `429`.
3. **Offizieller API-Endpunkt + Keyring-OAuth:** Ruft ausschließlich `https://notebook.googleapis.com/v1` mit OAuth-2.0-Bearer-Token aus dem `KeyringStore` auf — keine Cookie-Hacks, keine inoffiziellen Web-Sessions.
4. **Pflicht-Header `x-goog-user-project`:** Jeder Request an `notebook.googleapis.com/v1` sendet den Header `x-goog-user-project`.
5. **Zero-Token-Leakage:** OAuth-Tokens erscheinen niemals in Klartext-Dateien, Exceptions, UI-Fehlermeldungen oder Logs.
6. **Workspace-`403`-Fallback:** HTTP `403 PERMISSION_DENIED` (z. B. bei gesperrten Google-Workspace-Konten) wird sauber abgefangen und fällt nahtlos auf Gemini API File Search Grounded RAG zurück.
7. **Striktes Datenminimierungs-Verbot:** Es werden **niemals** `review_events`, `user_progress_state` oder persönliche Geschichten (`elaborated_story_md`, `custom_connection_md`) an externe APIs übertragen.
8. **Doppeltes Leech-Opt-In:** Anonymisierte Leech-Konzepttitel (ausschließlich Titel, ohne Nutzerdaten) werden **nur** angehängt, wenn **beide** Bedingungen erfüllt sind: `includeAnonymizedLeeches == true` **UND** `leech_research_opt_in == 1`.

---

## Teil 7 — Wissenschaftliche Grundlagen, Erfinder & Quellen + Test-Matrix

### Teil 7.1 — Pflichtquellen für `README.md` (Regel 13) & `StudyNewsItem`-Seed

Die Sektion *„Wissenschaftliche Grundlagen, Erfinder & Quellen“* in `README.md` dokumentiert verpflichtend alle 18 folgenden Grundlagen und Studien:

1. **Hermann Ebbinghaus (1885):** *Über das Gedächtnis* — Erste experimentelle Beschreibung der Vergessenskurve und des Spacing-Effekts.
2. **Piotr Woźniak (1987):** *SuperMemo / SM-2* — Pionierarbeit zu algorithmischer Spaced Repetition.
3. **Jarrett Ye (2022–2025):** *FSRS / FSRS-6 (Free Spaced Repetition Scheduler)* — DSR-Modell (Difficulty, Stability, Retrievability) mit optimierbarer Power-Law-Vergessenskurve (`w20`, 21 Gewichte).
4. **John Sweller (1988):** *Cognitive Load Theory (CLT)* — Begrenzung intrinsischer und Vermeidung extrinsischer Arbeitsgedächtnisbelastung (Grundlage für Wortlimits und Fokus-Zone B).
5. **Pierre Barrouillet & Valérie Camos (2004–2015):** *Time-Based Resource-Sharing (TBRS)* — Zeitbasierte kognitive Kapazitätsgrenzen im Arbeitsgedächtnis (Grundlage für echte Sekunden-Budgetierung).
6. **Henry L. Roediger III & Jeffrey D. Karpicke (2006):** *Test-Enhanced Learning (Testing Effect / Retrieval Practice)* — Aktiver Abruf stärkt Langzeitgedächtnis stärker als wiederholtes Lesen.
7. **Robert A. Bjork & Elizabeth L. Bjork (1994/2011):** *Desirable Difficulties & Interleaving* — Produktive Erschwernisse, zeitliche Verteilung und gemischtes Üben verwechselbarer Konzepte (`concept_sorter`).
8. **Allan Paivio (1971/1986):** *Dual Coding Theory* — Kombination verbaler und bildlich-sensorischer Kodierung.
9. **Richard E. Mayer, Ruth Colvin Clark & Shannon F. Harp (1998/2009):** *Cognitive Theory of Multimedia Learning & Seductive Details Effect* — Verzicht auf dekorative Ablenkungen, Konfetti und irrelevante Illustrationen in Zone B.
10. **Norman J. Slamecka & Peter Graf (1978):** *Generation Effect* — Selbst erzeugte Eselsbrücken haften besser als passiv gelesene (Grundlage der 20-Sekunden-Denkzeit-Sperre im `connection_smith`).
11. **Asher Koriat & John Dunlosky (1997/2007):** *Metacognition, Judgments of Learning (JOL) & Calibration* — Abbau von Kompetenzillusionen durch Konfidenz-Wetten (`ConfidenceBetEvaluator`).
12. **Richard P. Feynman:** *Feynman-Technik* — Echtes Verständnis zeigt sich durch einfache, jargonfreie Erklärung (`mini_feynman`).
13. **Richard C. Atkinson & Michael R. Raugh (1975):** *Keyword Method* — Klang- und Bedeutungsbrücken beim Vokabelerwerb (`connection_smith`).
14. **Gordon H. Bower & Michal C. Clark (1969):** *Narrative Chaining* — Einbettung schwieriger Begriffe in zusammenhängende, konkrete Geschichten (`leech_rehab`).
15. **Johannes Engelkamp & Ronald L. Cohen (1980er–1990er):** *Enactment Effect (Subject-Performed Tasks)* — Motorische Ausführung verbessert die Gedächtnisspur (`sensoryMode: active`).
16. **Lawrence W. Barsalou (1999/2008):** *Grounded Cognition / Perceptual Symbol Systems* — Multimodale und mental simulierte Verankerung über Sinneskanäle (`sensoryMode: commute`).
17. **Flaminia Ronca et al. (2026):** *BDNF relates to prefrontal cortex activity in the context of physical exercise*, *Brain Research*, Vol. 1881, 150253, DOI: `10.1016/j.brainres.2026.150253` — **`evidence_level: 'human_rct'`**, `peer_reviewed: 1`. Wissenschaftliche Anti-Neuromythen-Einordnung: 12-wöchiges Ausdauertraining verstärkte akute BDNF-Anstiege und modulierte die präfrontale Aktivität bei **Aufmerksamkeits- und Inhibitionsaufgaben** — es handelte sich explizit **nicht** um einen direkten Langzeit-Gedächtnistest.
18. **Y. Wen et al. (2026):** *Short-Term Exercise Ameliorates Cognitive Deficits and Upregulates the Hippocampal BDNF Pathway in Rats with Chronic Sleep Deprivation*, *Brain, Behavior, & Immunity – Health*, 101237, DOI: `10.1016/j.bbih.2026.101237` — **`evidence_level: 'animal_preclinical'`**, `peer_reviewed: 1`. Wissenschaftliche Anti-Neuromythen-Einordnung: Präklinisches **Tiermodell (18 männliche Ratten)** zur Rolle von chronischem Schlafmangel, kurzfristigem Laufbandtraining und dem hippokampalen BDNF-Signalweg — Ergebnisse sind mechanistisch wertvoll, dürfen aber nicht als direkte klinische Human-Evidenz dargestellt werden.

### Teil 7.2 — Verbindliche Abnahme-Test-Matrix (`UT-01`–`UT-05` & `IT-01`–`IT-05`)

| Test-ID | Schritt | Testdatei | Verifiziertes Kernverhalten |
|---|---|---|---|
| `IT-01` | 02/16 | `test/core/db/no_cascade_upsert_test.dart` | `PRAGMA foreign_keys = ON`, `ON DELETE RESTRICT` auf Nutzertabellen, `ON CONFLICT(chunk_id) DO UPDATE`, SemVer `PATCH`/`MINOR`/`MAJOR`/`ARCHIVED` ohne Datenverlust, `DatabaseSecurityException` ohne SQLCipher |
| `IT-03` | 03/16 | `test/core/security/backup_wipe_roundtrip_test.dart` | `.lernbackup` (Argon2id + AES-256-GCM + SHA-256-Manifest) → Komplett-Wipe (`WipeService`, Obsidian unberührt) → Restore identisch; falsche Passphrase / korrupte Prüfsumme schlägt deterministisch fehl |
| `UT-01` | 04/16 | `test/core/fsrs/fsrs_cold_start_and_leech_test.dart` | Exaktes `R(S, S) == 0.90`, Cold Start `comprehension` → `10 Min` (`+ 600` s) Learning-Step ohne `reps`-Erhöhung → bestandener Step setzt `reps = 1` & Mehrtages-Intervall `>= 1 Tag` |
| `UT-04` | 04/16 | `test/core/fsrs/fsrs_cold_start_and_leech_test.dart` | Leech-Automat: 4× `srs_recall` `rating == 1` → `LEECH_PAUSED`; `leech_rehab` setzt `lapsesSinceLeech = 0` bei unverändertem `lapsesTotal`; spätere `Good`-Reviews werfen nie nach `LEECH_PAUSED` zurück |
| `UT-05a` | 04/16 | `test/core/fsrs/fsrs_cold_start_and_leech_test.dart` | Denkzeit-Schutz (`elaborationTimeMs` beeinflusst niemals `Difficulty` oder `Stability`) & striktes `DateTime.now()`-Verbot |
| `UT-05b` | 05/16 | `test/core/sync/deterministic_replay_test.dart` | Historisches Replay vor 20 Tagen unabhängig von Systemuhr, Out-of-Order-Geräte-Merge, einmalige Zeitstempel-Festlegung durch das schreibende Gerät (Import unverändert, identischer Zustand bei beliebigem Importzeitpunkt), AES-256-GCM-Segmente & Mnemonic-Historien-Erhalt |
| `UT-02` | 06/16 | `test/core/session/session_backlog_budget_test.dart` | DAG-Zyklen-Ablehnung, echtes Sekunden-Budget (`120s`/`300s`/`600s`), `0` neue Chunks bei Backlog `> 2 * budgetSeconds`, zweistufige Retentions-Sortierung & Interleaving |
| `IT-02` | 07/16 | `test/core/games/minimal_pairs_and_smith_test.dart` | Minimalpaar-Vorrang (`"el plato"` und `"la pata"` gegen `"el pato"` → `Again (1)` mit `whyWrongMd`) + 20s-/3-Zeichen-Denkzeit-Sperre |
| `UT-03` | 08/16 | `test/core/games/deep_match_memory_scoring_test.dart` | `DeepMatchMemoryEngine` Einzel-Chunk-Wertung (6 Events, gleiche `sessionGroupId`, keine Kollektivstrafe, Transfer-Cloze auf fehlerreichstem Chunk), `ConceptSorter` & `ConfidenceBetEvaluator` |
| `IT-05` | 09b/16 | `test/core/db/repositories_test.dart` | Inhaltsimport ohne Datenverlust und wiederholbar, Event + Lernstand atomar in einer Transaktion, `fsrs6_default_v1` vorhanden, Konzept-Freischaltung nach Teil 2.1, Kandidaten für `SessionQueueBuilder` |
| `IT-04` | 12/16 | `test/ui/zone_b_focus_and_smith_lock_test.dart` | Absolute kognitive Ruhe in Zone B (weder `NavigationBar`/`NavigationRail` noch News-Banner) + 20s-/3-Zeichen-Sperre im Widget-Test |
