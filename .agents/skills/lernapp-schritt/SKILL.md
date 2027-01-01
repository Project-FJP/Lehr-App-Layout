---
name: lernapp-schritt
description: Setzt einen Schritt 06 bis 16 (auch 09b) der LernApp-Serie um oder nimmt ihn ab. Nutzen, wenn eine Schrittnummer genannt wird, zum Beispiel „Schritt 07“ oder „nächster Schritt“.
---

# Ein Schritt der LernApp-Serie

Ein Gespräch bearbeitet genau einen Schritt. So bleibt der Kontext klein.

1. **Stand prüfen.** Lies `docs/agent/STAND.md`. Steht für diesen Schritt eine offene Entscheidung darin, frage Tuan und warte. Fertig, wenn alle Voraussetzungen des Schritts erfüllt sind.
2. **Kontext holen.** Führe `dart tool/kontext.dart <NN>` aus. Die Ausgabe ersetzt das Lesen von `SPEC_V4.md` und der Serie. Wird sie gekürzt, leite sie in eine Datei außerhalb des Repositorys um und lies diese in Teilen.
3. **Ist-Stand abnehmen.** Prüfe vorhandene Zieldateien Punkt für Punkt gegen die Abnahmekriterien. Fertig, wenn jedes Kriterium „erfüllt“ oder „fehlt“ hat.
4. **Test zuerst.** Schreibe für jedes fehlende Kriterium einen Test und sieh ihn rot. Eine fehlende Klasse legst du vorher als Hülle an, damit der Test an der Erwartung scheitert und nicht am Compiler.
5. **Umsetzen.** Ändere nur die Zieldateien des Schritts. Fertig, wenn die Tests des Schritts grün sind.
6. **Abschluss prüfen.** `flutter analyze` ohne Meldung und `flutter test -r failures-only` ganz grün.
7. **Übergeben.** Trage den Schritt in `docs/agent/STAND.md` als fertig ein und committe lokal als `feat(step-NN): ...`. Berichte in höchstens zehn Zeilen: Kriterien, Testzahl, was offen blieb. Kein Push ohne Freigabe.

Widerspricht der Auftrag der Spezifikation, nenne beide Stellen und frage. Findest du eine neue Falle für einen späteren Schritt, ergänze sie in dessen Datei unter `docs/agent/schritte/`.
