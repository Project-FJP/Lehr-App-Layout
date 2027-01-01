# Flutter 3.50 und Material

Geprüft am 31.12.2026 mit Flutter 3.50.4 und Dart 3.14.4 unter Linux.

- `package:flutter/material.dart` ist seit 3.50 veraltet. `flutter analyze` meldet dafür `deprecated_member_use` und gilt damit als fehlgeschlagen. Selbst nachgestellt. ([Ankündigung](https://flutter.dev/blog/whats-new-in-flutter-3-50), [Migration](https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui))
- Ersatz seit dem 31.12.2026 im Projekt: `material_ui`, Import `package:material_ui/material_ui.dart`. Version 1.14.0 passt zu den vorhandenen Paketen und zieht nur `flutter_localizations` und `intl` nach.
- Einen Termin für die Entfernung nennen die Seiten nicht.
- Nicht zusammen mit `flutter/material.dart` importieren. Theme und Lokalisierung sind getrennte Klassen.

Mit `material_ui` 1.14.0 in einem Widget-Test gelaufen, ohne Meldung im Analyzer:

```dart
await tester.binding.setSurfaceSize(const Size(700, 900));   // Breakpoint wählen
addTearDown(() => tester.binding.setSurfaceSize(null));

ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: seed),
  materialTapTargetSize: MaterialTapTargetSize.padded,
);
Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)), child: child);
SegmentedButton<int>(
  segments: const <ButtonSegment<int>>[ButtonSegment<int>(value: 5, label: Text('5'))],
  selected: <int>{budget},
  onSelectionChanged: (Set<int> s) => onBudget(s.first),
);
Slider(value: 0.9, min: 0.8, max: 0.95, divisions: 15, onChanged: onRetention);

final SemanticsHandle handle = tester.ensureSemantics();
await expectLater(tester, meetsGuideline(androidTapTargetGuideline)); // 48x48 dp
await expectLater(tester, meetsGuideline(textContrastGuideline));     // WCAG AA
handle.dispose();
```
