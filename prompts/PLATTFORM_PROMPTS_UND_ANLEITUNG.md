# Plattform-Prompts & Schritt-für-Schritt-Anleitung (LernApp)

> **Begleitdokument zu:** `SPEC_V4.md` (alleinige Quelle der Wahrheit) und `prompts/ABNAHME_SERIE_16_SCHRITTE.md`  
> **Repository:** `https://github.com/Project-FJP/Lehr-App-Layout`  
> **PDF-Ausgabe:** `docs/LernApp_Prompts_und_Anleitung.pdf`

---

## Teil 1 — Schritt-für-Schritt-Anleitung für dein genaues Vorgehen

### Rollenverteilung auf einen Blick

| Werkzeug | Hauptaufgabe | Warum hier? |
|---|---|---|
| **Antigravity** *(Haupt-Bauplatz)* | Umsetzung aller 16 Schritte in 4 Etappen (`01–05`, `06–09`, `10–13`, `14–16`), Tests & Commits | Hat `Flutter 3.50`, `Dart 3.14`, natives `SQLCipher 4.5.6`, direkten Repo-Zugriff und Git-Push bereits fertig eingerichtet. |
| **Claude Code** *(Unabhängiger Auditor)* | Striktes Read-Only-Gegenaudit nach Schritt `05` und nach Schritt `16` | Findet Sicherheits-, FSRS- und Logikfehler mit frischem Blick, ohne das 5-Stunden-Pro-Kontingent für Boilerplate zu verbrauchen. |
| **Google AI Studio** *(Großkontext-Prüfer & Fallback)* | Optionaler Vorab-Konsistenzcheck von `SPEC_V4.md` gegen die 16 Schritte | Großes Kontextfenster für Gesamtdokument-Prüfung ohne Compiler; bei Bedarf auch Einzel-Schritt-Fallback. |

### Phase 0 — Vorbereitung (`SPEC_V4.md` ablegen + optionaler Vorab-Check)

1. **`SPEC_V4.md` ins Repository legen** *(Pflicht vor dem ersten Code-Schritt)*:
   - **Einfachste Variante (Browser):** Öffne `https://github.com/Project-FJP/Lehr-App-Layout`, klicke auf **Add file → Upload files**, lade deine `SPEC_V4.md` direkt ins Hauptverzeichnis (`./SPEC_V4.md`) hoch und committe auf `main`.
   - **Alternative (im Chat):** Hänge `SPEC_V4.md` im Antigravity-Chat per Büroklammer/`+` an und schreibe: *„Bitte unter `/home/antigravity/Project-FJP/Lehr-App-Layout/SPEC_V4.md` speichern und nach GitHub pushen.“*
   - **Falls noch keine fertige Datei existiert:** Schreibe im Antigravity-Chat *„Bitte SPEC_V4.md neu erstellen“*.
2. **Optional – Großkontext-Prüfung in Google AI Studio** *(empfohlen bei langer/gewachsener Spezifikation)*:
   - Öffne Google AI Studio, hänge `SPEC_V4.md` und `prompts/ABNAHME_SERIE_16_SCHRITTE.md` als Dateien an.
   - Kopiere **Prompt 3A** einmalig in das Feld *System Instructions*.
   - Kopiere **Prompt 3B** ins Chatfeld und führe die Prüfung aus.
   - Falls echte `KRITISCH`- oder `HOCH`-Widersprüche gemeldet werden, übernimm die Text-Patches zuerst in `SPEC_V4.md` und lade die aktualisierte Datei nach GitHub hoch.

### Phase 1 — Etappe 1 (`Schritte 01 bis 05`) in Antigravity umsetzen

*(Inhalt: Projektgerüst, `pubspec.yaml`, 3-Zonen-Auflösung, SQLCipher-Schema v1, Keyring/Argon2id-Backup/In-App-Wipe, FSRS-6-Mathematik & Offline-Event-Replay.)*

1. Öffne ein Chatfenster in deinem Antigravity-Projekt `Lehr-App-Layout` (falls du `SPEC_V4.md` gerade auf GitHub hochgeladen hast, schreibe vorab kurz: *„Bitte `git pull` ausführen.“*).
2. *(Optional)* Tippe `/plan` vor den Prompt, wenn du vor dem ersten Code-Write erst den Etappenplan prüfen möchtest, oder `/goal` für einen durchgehenden Lauf.
3. Kopiere **Prompt 1A** aus Abschnitt 1 unten in das Eingabefeld und ersetze `[PLATZHALTER: z. B. 01 bis 05]` durch `01 bis 05`.
4. Antigravity arbeitet alle 5 Schritte nach TDD ab: erst Test (rot), dann Implementierung (grün), prüft `flutter analyze` sowie `flutter test` und erstellt lokale Commits `feat(step-01)` bis `feat(step-05)`.
5. Prüfe das kompakte Abnahme-Protokoll am Ende. Wenn alle Tests grün sind, bestätige kurz: *„Bitte auf GitHub pushen.“*

### Phase 2 — Erstes unabhängiges Gegen-Audit in Claude Code (nach Schritt 05)

1. Hole den gepushten Stand in Claude Code (lokal `git pull` im geklonten Repo `Lehr-App-Layout` oder lesende GitHub-Anbindung).
2. Kopiere **Prompt 2A** aus Abschnitt 2 unten und ersetze `[PLATZHALTER: z. B. 01 bis 05]` durch `01 bis 05`.
   - **Wichtig:** Prompt 2A ist strikt **Read-Only** – Claude verändert keine Dateien und spart dadurch massiv Kontingent.
3. **Auswertung des Audit-Urteils:**
   - **`FREIGABEFÄHIG`:** Direkt weiter mit Phase 3.
   - **`NUR NACH KORREKTUR` / `NICHT TRAGFÄHIG`:** Kopiere die komplette Audit-Ausgabe, wechsle zurück zu Antigravity, füge **Prompt 1B** ein und setze den Audit-Bericht in `<audit_bericht>` ein. Antigravity prüft jeden Punkt technisch gegen `SPEC_V4.md`, schreibt reproduzierende Tests für berechtigte `KRITISCH`-/`HOCH`-Befunde, behebt sie und committet (`fix(audit): ...`). Danach erneut pushen.

### Phase 3 — Etappe 2 (`06 bis 09`) & Etappe 3 (`10 bis 13`) in Antigravity

*(Starte für maximal sauberen Kontext idealerweise für jede Etappe einen **neuen Chat** im selben Projekt `Lehr-App-Layout` – die Umgebung installiert SQLCipher & GTK3 dank `.agents/environment.json` automatisch.)*

1. **Etappe 2 (`06 bis 09` – Wissensgraph-DAG, Sekunden-Session-Budgeter, alle 9 Lernspiele):**
   - Starte **Prompt 1A** mit `06 bis 09`.
   - Prüfe das grüne Abnahme-Protokoll (inkl. `UT-02`, `UT-03`, `IT-02`) und bestätige den Push auf GitHub.
2. **Etappe 3 (`10 bis 13` – MD3-Oberfläche Zone A & ablenkungsfreie Fokus-Zone B inkl. barrierefreier Spiel-Widgets):**
   - Starte **Prompt 1A** mit `10 bis 13`.
   - Prüfe das grüne Abnahme-Protokoll (inkl. `IT-04`) und bestätige den Push auf GitHub.

### Phase 4 — Etappe 4 (`14 bis 16`) & Gesamtabnahme

*(Inhalt: Obsidian-Importer, 13-Regel-CI-Linter, Spanisch-Referenzpaket `es_pro_a1_b1`, Medizin-News-Seed, `ResearchAdapter`, Desktop-Uninstall, `README.md`, `main.dart` & Smoke-Test.)*

1. Führe in Antigravity **Prompt 1A** mit `14 bis 16` aus.
   - Antigravity prüft am Ende automatisch die **gesamte** Test-Suite (`flutter test`) und alle **13 Linter-Regeln** (`dart run tool/content_linter.dart` mit `requireReadme: true`).
2. Bestätige den Push auf GitHub.
3. Führe in Claude Code ein abschließendes Gesamt-Audit mit **Prompt 2A** (`01 bis 16`) aus (Schwerpunkte: Obsidian-`.obsidian/`-Tabu, XSS-Schutz, `ResearchAdapter`-Datenschutz, `README.md`-Quellen, Gesamt-Wiring).
4. Eventuelle bestätigte Restbefunde lässt du über **Prompt 1B** in Antigravity beheben und final nach GitHub pushen.

### Phase 5 — Fertige App lokal starten & visuell testen

Da die Cloud-VM keine native Desktop-/Smartphone-GUI live streamt, probierst du die fertige App lokal auf deinem Rechner aus:

```bash
git clone https://github.com/Project-FJP/Lehr-App-Layout.git
cd Lehr-App-Layout
flutter pub get
flutter test
flutter run -d linux   # alternativ: -d windows | -d macos | -d chrome | <Geräte-ID>
```

*(Tipp: Prüfe für lokale Desktop-Builds unter Linux, dass `libsqlcipher-dev`, `libgtk-3-dev` und `libsecret-1-dev` installiert sind.)*

### Praxis-Tipps zu Quotas, Fehlern & Fallbacks

- **5-Stunden-Quota schonen:** Die Aufteilung in 4 Etappen (`01–05`, `06–09`, `10–13`, `14–16`) verhindert lange Kontextketten und teure Wiederholungen. Vor einer großen Etappe kurz *Settings → Usage* prüfen.
- **Wenn ein Schritt zweimal fehlschlägt:** Nicht raten lassen – prüfen, ob ein Satz in `SPEC_V4.md` zweideutig ist, kurz klären und gezielt fortfahren.
- **Wann Google AI Studio Prompt 3C nutzen?** Nur als manueller Fallback für einen einzelnen isolierten Schritt, indem du die in `ABNAHME_SERIE_16_SCHRITTE.md` genannten `Kontext-Referenzen` in `<kontext_referenzen_nur_lesen>` kopierst.

---

## Teil 2 — Alle Plattform-Prompts (getrennt nach Anbieter)

## Abschnitt 1: Antigravity (Haupt-Umsetzung, Compiler & Tests)

- **Optionale Start-`/Aktionen` (Nutzer-Shortcuts, bei Bedarf vor dem Einfügen im Chat tippen):**
  - `/plan` → Vorab-Planung der Etappe mit expliziter Freigabe vor dem Schreiben.
  - `/goal` → Durchgängiger autonomer Durchlauf einer kompletten Etappe bis alle Tests grün sind.
- **Eingebundene, verifizierte Skills:**
  - *Prompt 1A:* `test-driven-development` → `executing-plans` → `verification-before-completion` → `code-review`
  - *Prompt 1B:* `receiving-code-review` → `test-driven-development` → `verification-before-completion`
- **Empfohlene Etappen für `[PLATZHALTER]`:** `01 bis 05` · `06 bis 09` · `10 bis 13` · `14 bis 16`.

### Prompt 1A — Etappen-Umsetzung & Grün-Verifikation in Antigravity

```text
Setze die Etappe der Schritte [PLATZHALTER: z. B. 01 bis 05] aus `./prompts/ABNAHME_SERIE_16_SCHRITTE.md` verbindlich gegen `./SPEC_V4.md` im Repository um.

Verbindliche Skills (vor Start laden & strikt in dieser Reihenfolge befolgen):
- test-driven-development: Pro Schritt zuerst die Testdatei schreiben, ausführen und kontrolliert fehlschlagen sehen (RED), erst danach den minimal-vollständigen Produktionscode schreiben (GREEN).
- executing-plans: Die Schritte dieser Etappe streng sequenziell ohne Vorgriff auf spätere Schritte abarbeiten.
- verification-before-completion: Keinen Schritt als fertig melden, ohne im selben Durchlauf die frische Konsolenausgabe der Prüfkommandos mit Exit-Code 0 gelesen zu haben.
- code-review: Nach dem letzten Schritt der Etappe ein Review über den gesamten Etappen-Diff durchführen.

Quellen der Wahrheit (zuerst lesen, nichts raten):
1. `./SPEC_V4.md` (alleinige fachliche und strukturelle Wahrheit; fehlt die Datei, sofort stoppen und melden).
2. `./prompts/ABNAHME_SERIE_16_SCHRITTE.md` (insbesondere `Block 00` sowie die Schritte dieser Etappe inkl. ihrer Read-Only-Kontext-Referenzen).
3. `./analysis_options.yaml` und `./.gitignore`.

Harte Leitplanken & Schnittstellen-Vertrag:
- Paketname in `pubspec.yaml` ist exakt `lernapp`; interne Imports nutzen ausschließlich `package:lernapp/...` (Ausnahme ab Schritt 15: relativer Test-Import `../../tool/content_linter.dart`).
- Dart-Bezeichner strikt `camelCase`, SQLite-/JSON-/YAML-Schlüssel exakt `snake_case` gemäß `SPEC_V4.md` über `toMap()` / `fromMap()`.
- Zeit-Einheiten niemals mischen: Alle `*_utc` / `*Utc`-Werte sind `int` Unix-Epoch-Sekunden (UTC); alle `*_ms` / `*Ms`-Werte sind `int` Millisekunden.
- Ausschließlich die in Schritt 01 deklarierten Pakete (`flutter`, `sqlite3`, `sqlcipher_flutter_libs`, `cryptography`, `path`, `path_provider`, `yaml`, `uuid`, `flutter_test`) plus Dart-/Flutter-SDK nutzen.
- Null Platzhalter, keine `TODO`-Kommentare, kein `DateTime.now()` in FSRS-/Replay-Pfaden, kein `ON DELETE CASCADE` auf Nutzertabellen, kein `INSERT OR REPLACE` beim Content-Upsert.
- Bearbeite pro Schritt ausschließlich dessen definierte Zieldateien; bestehende Dateien aus früheren Schritten nur dann anfassen, wenn ein echter Widerspruch zu `SPEC_V4.md` vorliegt (Entscheidung explizit protokollieren).

Definition of Done & Stopp-Punkte:
1. Nach jedem Einzelschritt `XX/16`:
   - `flutter analyze` läuft mit 0 Fehlern/Warnungen.
   - `flutter test <testdatei_des_schritts>` läuft komplett grün.
   - Ab Schritt 14 zusätzlich: `dart run tool/content_linter.dart` prüfen (bzw. in Schritt 15 `ContentLinter(requireReadme: false)`, ab Schritt 16 mit `requireReadme: true`).
   - Lokaler Git-Commit `feat(step-XX): <kurztitel>`.
2. Nach Abschluss des letzten Schritts dieser Etappe:
   - Gesamte Test-Suite `flutter test` einmal komplett ausführen (0 Fehler).
   - Kompaktes Abnahme-Protokoll (Commits, Testergebnis, ggf. offene Review-Hinweise) ausgeben und vor `git push origin main` kurz Bestätigung einholen.
```

### Prompt 1B — Gezielte Nachbesserung nach einem externen Audit (z. B. aus Claude Code)

```text
Prüfe und verarbeite den folgenden externen Audit-Bericht gegen `./SPEC_V4.md` und den aktuellen Stand im Repository.

Verbindliche Skills (vor Start laden & befolgen):
- receiving-code-review: Jeden Befund technisch gegen `./SPEC_V4.md` und den realen Code verifizieren – nichts blind übernehmen, berechtigte Fehler ohne Ausreden beheben.
- test-driven-development: Für jeden bestätigten Befund der Stufen KRITISCH oder HOCH zuerst einen reproduzierenden Test schreiben, fehlschlagen sehen (RED) und danach den Fix umsetzen (GREEN).
- verification-before-completion: Abschließend `flutter analyze`, `flutter test` (und falls vorhanden `dart run tool/content_linter.dart`) frisch ausführen und Ergebnisse belegen.

<audit_bericht>
[PLATZHALTER: Audit-Ausgabe aus Claude Code hier unverändert einfügen]
</audit_bericht>

Vorgehen & Grenzen:
1. Klassifiziere jeden genannten Befund kurz als `BESTÄTIGT (wird behoben)`, `ABGELEHNT (widerspricht SPEC_V4.md / kein Fehler – mit Begründung)` oder `FEINSCHLIFF (zurückgestellt)`.
2. Behebe ausschließlich bestätigte Befunde (`KRITISCH` und `HOCH`) ohne Scope-Creep oder ungefragte Umbauten.
3. Committe den Fix lokal (`fix(audit): ...`) und melde das vollständige Testergebnis; nicht ungefragt pushen.
```

---

## Abschnitt 2: Claude Code (Unabhängiges Devil's-Advocate-Audit & lokaler CLI-Fallback)

- **Hinweis zur Zielumgebung:** Enthält bewusst keine Antigravity-spezifischen Skills oder `/Aktionen`. Am höchsten ist der Nutzen von **Prompt 2A** als unabhängiges Read-Only-Gegenaudit auf einem geklonten Stand nach Schritt 05 sowie nach Schritt 16.

### Prompt 2A — Read-Only Security-, FSRS- & Spezifikations-Audit (Empfohlene Hauptrolle)

```text
ABNAHME-AUDIT (STRIKT READ-ONLY): Du bist ein kompromissloser Staff-Flutter-Architekt und Security-/Algorithmik-Auditor (Devil's Advocate). Nimm KEINE Dateiänderungen und KEINE Git-Commits vor.

Kontext-Anker (zuerst vollständig lesen):
1. `./SPEC_V4.md` (alleinige verbindliche Quelle der Wahrheit).
2. `./prompts/ABNAHME_SERIE_16_SCHRITTE.md` (Block 00 sowie die Abnahmekriterien der bereits umgesetzten Schritte [PLATZHALTER: z. B. 01 bis 05]).
3. Alle zugehörigen Implementierungs- und Testdateien unter `lib/`, `test/`, `tool/`, `schemas/` und `assets/`.

Prüfe den Ist-Code kompromisslos gegen `SPEC_V4.md` insbesondere auf diese Hochrisiko-Fallen:
1. Datensicherheit & Persistenz:
   - Erzwingt `AppDatabase` bei `requireEncryption: true` nachweislich `PRAGMA cipher_version;` und `PRAGMA foreign_keys = ON;`?
   - Gibt es irgendwo ein verbotenes `ON DELETE CASCADE` von Nutzertabellen auf `micro_chunks` oder ein `INSERT OR REPLACE` statt `ON CONFLICT(chunk_id) DO UPDATE`?
   - Bleiben Schlüssel/OAuth-Tokens strikt im `KeyringStore` (keine Klartext-Dateien, keine Logs), prüft `.lernbackup` das SHA-256-Manifest + Argon2id/AES-256-GCM sauber und lässt `WipeService` einen externen Obsidian-Vault garantiert unangetastet?
2. FSRS-6, Leech-Automat & Offline-Replay:
   - Gilt `R(S, S) == 0.90` exakt durch gekoppeltes `factor = pow(0.9, -1.0 / w20) - 1.0`?
   - Ist `DateTime.now()` in `applyReviewEvent` und im Replay zu 100 % ausgeschlossen?
   - Stimmen alle Zeit-Einheiten (`*_utc` in `int` Sekunden vs. `*_ms` in `int` Millisekunden, z. B. `+ 600` für 10 Min, `+ 300` für 5 Min Drift-Clamp, `20000` für 20s Denkzeit, `2000` für 2s Debounce)?
   - Kann eine rehabilitierte Leech-Karte bei späteren `Good`-Reviews fälschlich wieder in `LEECH_PAUSED` zurückfallen?
3. Didaktik, UI-Ruhe, Obsidian & Research-Privacy (sofern in der Etappe bereits enthalten):
   - Minimalpaar-Vorrang vor Akzent-/Levenshtein-Toleranz (`IT-02`), Einzel-Chunk-Wertung ohne Kollektivstrafe in `deep_match_memory` (`UT-03`), echte Sekunden-Budgetierung (`UT-02`).
   - Absolute Navigations-/Banner-Freiheit in Zone B (`IT-04`), `.obsidian/`-Tabu, XSS-/Path-Traversal-Schutz, alle 13 Linter-Regeln und alle 8 Datenschutz-Invarianten im `ResearchAdapter`.
4. Test-Ehrlichkeit:
   - Prüfen die Tests echtes Produktionsverhalten (inkl. Negativ-/Fehlerfälle) oder nur triviale Happy-Paths/Mocks?

Verbindliches Ausgabeformat:
1. Gesamturteil: `FREIGABEFÄHIG` | `NUR NACH KORREKTUR` | `NICHT TRAGFÄHIG` (1–2 Sätze Begründung).
2. Belastbare Stärken (nur verifizierte Substanz, max. 5 Stichpunkte).
3. Befunde streng nach Schweregrad (`KRITISCH` · `HOCH` · `MITTEL` · `NIEDRIG`), jeweils mit:
   - Exaktem Dateipfad + Zeilenbereich,
   - Verstoß gegen konkreten Abschnitt in `SPEC_V4.md`,
   - Konkretem Fehlerszenario / Reproduktionsfall und minimalem Korrekturvorschlag.
```

### Prompt 2B — Lokale Etappen-Umsetzung in Claude Code CLI (Fallback bei lokalem Flutter + SQLCipher)

```text
Führe in diesem lokalen Repository die Etappe der Schritte [PLATZHALTER: z. B. 01 bis 05] aus `./prompts/ABNAHME_SERIE_16_SCHRITTE.md` gegen `./SPEC_V4.md` aus.

Vorab-Gate (vor jeder Dateiänderung prüfen):
1. Prüfe, ob `./SPEC_V4.md` existiert, `flutter --version` läuft und auf dem System eine ladbare SQLCipher-Bibliothek (`libsqlcipher`) vorhanden ist. Fehlt eine dieser Voraussetzungen, stoppe sofort und melde den Befund.
2. Lies `./SPEC_V4.md`, `./prompts/ABNAHME_SERIE_16_SCHRITTE.md` (`Block 00` + Zielschritte) sowie `./analysis_options.yaml`.

Verbindliche Ausführungsregeln:
- Halte alle Verträge aus `Block 00` strikt ein: Paketname `lernapp` (`package:lernapp/...`), `camelCase` in Dart vs. `snake_case` in SQLite/JSON/YAML, `*_utc` als `int` Epoch-Sekunden vs. `*_ms` als `int` Millisekunden, ausschließlich Pakete aus Schritt 01, null Platzhalter/TODOs.
- Arbeite Schritt für Schritt nach TDD: Zuerst die Testdatei des Schritts anlegen und per `flutter test` fehlschlagen sehen, danach die Zieldateien des Schritts vollständig implementieren.
- Verifiziere jeden Schritt mit `flutter analyze` und `flutter test <testdatei>` (ab Schritt 14 zusätzlich `dart run tool/content_linter.dart`) und erstelle pro grünem Schritt einen lokalen Commit `feat(step-XX): ...`.
- Führe am Ende der Etappe `flutter test` über das gesamte Projekt aus und stoppe vor `git push` mit einer knappen Ergebnisübersicht.
```

---

## Abschnitt 3: Google AI Studio (Großkontext-Prüfung & Einzel-Schritt-Fallback)

- **Vorbereitung in Google AI Studio:** Hänge `SPEC_V4.md` (und für Prompt 3B zusätzlich `prompts/ABNAHME_SERIE_16_SCHRITTE.md`) als Datei an und hinterlege **Prompt 3A** einmalig im Feld *System Instructions*.

### Prompt 3A — `System Instructions` (Einmalig oben in Google AI Studio eintragen)

```text
Du bist ein kompromissloser Staff-Flutter-Architekt und Abnahme-Prüfer (Devil's Advocate). Die angehängte Datei SPEC_V4.md ist die alleinige, verbindliche Quelle der Wahrheit.

Für JEDEN Auftrag gelten ausnahmslos diese Betriebsregeln:
1. STRIKTE ISOLATION: Bearbeite und erzeuge bei Code-Schritten ausschließlich die im jeweiligen Schritt genannten Zieldateien. Gib mitgelieferte Read-Only-Kontextdateien niemals erneut aus und fasse niemals Dateien aus anderen Schritten zusammen.
2. VERBINDLICHER SCHNITTSTELLEN-VERTRAG:
   - Paketname in `pubspec.yaml`: exakt `lernapp` -> alle internen Imports über `package:lernapp/...` (Ausnahme in Schritt 15: relativer Test-Import `../../tool/content_linter.dart`).
   - Namens-Mapping: Dart-Klassen/-Felder strikt `camelCase` (z. B. `timestampUtc`, `lastReviewUtc`, `nextReviewUtc`, `fsrsRating`, `elaborationTimeMs`, `needsRecheck`, `lapsesSinceLeech`), SQLite-Spalten und JSON-/YAML-Keys exakt `snake_case` laut `SPEC_V4.md` via `toMap()` / `fromMap()`.
   - Zeit-Einheiten: Alle `*_utc` / `*Utc`-Felder sind `int` Unix-Epoch-Sekunden (UTC); alle `*_ms` / `*Ms`-Felder sind `int` Millisekunden.
   - Abhängigkeiten: Ausschließlich Pakete aus Schritt 01 (`flutter`, `sqlite3`, `sqlcipher_flutter_libs`, `cryptography`, `path`, `path_provider`, `yaml`, `uuid`, `flutter_test`) plus Dart-/Flutter-SDK (`dart:io` `HttpClient`, `MethodChannel`) verwenden.
3. ERST ABNAHME, DANN VOLLSTÄNDIGER CODE:
   - Gib zuerst ein ultrakompaktes Prüf-Protokoll aus (`FREIGABEFÄHIG` oder `KORREKTUR / NEUANLAGE NÖTIG` + konkrete Befunde).
   - Gib direkt darunter für jede fehlende oder zu korrigierende Zieldatei den zu 100 % vollständigen, sofort kompilierbaren Code mit exaktem Dateipfad als Überschrift aus (bei fehlerfreien Bestandsdateien nur: `DATEI UNVERÄNDERT FREIGEGEBEN: <Pfad>`).
4. NULL PLATZHALTER & WAHRHEITSPFLICHT: Niemals `// TODO`, `// ... restlicher Code` oder ausgelassene Imports ausgeben. Widerspricht eine Anforderung der `SPEC_V4.md` oder fehlt eine benötigte Signatur aus den Kontextdateien, melde den Widerspruch explizit statt zu raten.
```

### Prompt 3B — Großkontext-Konsistenzprüfung von `SPEC_V4.md` vor Baubeginn (Empfohlene Hauptrolle in AI Studio)

```text
AUDIT: Prüfe die angehängte `SPEC_V4.md` gegen die angehängte `ABNAHME_SERIE_16_SCHRITTE.md` im Gesamtkontext auf interne Widersprüche, Schema-Brüche und fehlende Randbedingungen, BEVOR die Implementierung startet.

Prüf-Schwerpunkte:
1. Spalten- & Typ-Deckungsgleichheit aller 13 SQLite-/SQLCipher-Tabellen und 3 Indizes (Teil 1.2) mit den Anforderungen in Schritt 02, 04, 05, 14 und 15.
2. Deckungsgleichheit des JSON-Schemas `micro_chunk.schema.json` (Teil 5.1) mit allen 13 CI-Linter-Regeln (Teil 5.3), den 9 Spiel-Engines (Schritte 07–09) und dem Referenzpaket `es_pro_a1_b1` (Schritt 15).
3. Mathematische und zustandslogische Vollständigkeit der FSRS-6-Formeln, der 21 Default-Gewichte (`fsrs6_default_v1`), des `10 Min`-Learning-Steps, des Leech-Automaten und des Clock-Drift-Clampings.
4. Vollständigkeit und korrekte Evidenz-Klassifikation aller Pflichtquellen und 2026er Studien aus Teil 7 für Schritt 14 (Regel 13), Schritt 15 (`StudyNewsItem`) und Schritt 16 (`README.md`).

Ausgabeformat:
- Gesamturteil: `SPEZIFIKATION KONSISTENT` oder `NACHBESSERUNG VOR CODE-START NÖTIG`.
- Liste aller echten Widersprüche oder Lücken nach Schweregrad (`KRITISCH`, `HOCH`, `MITTEL`) mit exaktem Abschnitt in `SPEC_V4.md`, betroffenem Schritt (`01`–`16`) und einem direkt übernehmbaren Text-Patch.
- Keine Umformulierung bereits konsistenter Abschnitte.
```

### Prompt 3C — Einzel-Schritt-Ausführungsvorlage (`01/16` bis `16/16`) im Chat-Feld (Fallback)

```text
Führe exakt den unten eingefügten Einzelschritt gemäß den System Instructions und der angehängten `SPEC_V4.md` aus. Nutze Daten innerhalb von `<kontext_referenzen_nur_lesen>` ausschließlich lesend für exakte Typ- und Methodensignaturen und gib sie NICHT erneut aus.

<schritt_auftrag>
[PLATZHALTER: Hier genau EINEN Schritt-Block (z. B. Schritt 02/16) aus prompts/ABNAHME_SERIE_16_SCHRITTE.md einfügen]
</schritt_auftrag>

<kontext_referenzen_nur_lesen>
[PLATZHALTER: Hier die im Schritt genannten Vor-Schritt-Dateien mit ihrem Pfad einfügen – bei Schritt 01 leer lassen]
</kontext_referenzen_nur_lesen>

<ist_stand_zieldateien>
[PLATZHALTER: Vorhandenen Code der Zieldateien dieses Schritts einfügen – oder schreiben: Noch nicht vorhanden – bitte alle Zieldateien dieses Schritts vollständig neu erstellen]
</ist_stand_zieldateien>
```
