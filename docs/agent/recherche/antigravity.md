# Wie Antigravity Kontext lädt

Aus der offiziellen Dokumentation, gelesen am 31.12.2026.

- `AGENTS.md` im Repository-Wurzelordner ist bei jeder Nachricht dabei. Kurz halten: Jede Zeile kostet immer. ([Rules](https://antigravity.google/docs/rules/))
- Regeln werden addiert, nicht ersetzt. `GEMINI.md` und `~/.gemini/` zählen mit. Alle dauerhaften Regeln teilen sich 20.000 Tokens.
- Dateien in `.agents/rules/` brauchen Frontmatter mit `trigger: always_on | model_decision | glob | manual`. Fehlt es, wird die Regel ohne Warnung verworfen.
- Skills liegen in `.agents/skills/<name>/SKILL.md`. Dauerhaft geladen sind nur Name und Beschreibung, der Rest bei Bedarf. Start auch mit `/<name>`. ([Skills](https://antigravity.google/docs/skills/))
- Ein Lesezugriff liefert höchstens 800 Zeilen oder 45 KiB. `SPEC_V4.md` braucht also zwei.
- In `AGENTS.md` bindet `@[Text](pfad)` die ganze Datei dauerhaft ein. Für `SPEC_V4.md` wäre das teuer.
