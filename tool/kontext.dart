// Gibt nur den Kontext aus, den ein Schritt der 16er-Serie braucht.
//
//   dart tool/kontext.dart 07               Auftrag, Hinweise, Spec-Teile, Signaturen
//   dart tool/kontext.dart spec 2.5 3.1     einzelne Teile aus SPEC_V4.md
//   dart tool/kontext.dart api lib/core/fsrs öffentliche Signaturen ohne Rümpfe
//
// Alles wird bei jedem Aufruf aus den Quelldateien gelesen. Es gibt keine
// Kopie, die veralten kann. Nur dart:-Bibliotheken, damit kein Build nötig ist.
import 'dart:convert';
import 'dart:io';

const String _specPath = 'SPEC_V4.md';
const String _seriesPath = 'prompts/ABNAHME_SERIE_16_SCHRITTE.md';
const String _notesDir = 'docs/agent/schritte';

void main(List<String> args) {
  // Windows leitet sonst in der System-Codepage um und zerstört Umlaute.
  stdout.encoding = utf8;
  stderr.encoding = utf8;
  try {
    if (args.length == 1 && RegExp(r'^\d{1,2}b?$').hasMatch(args.single)) {
      stdout.write(stepContext(args.single));
    } else if (args.length > 1 && args.first == 'spec') {
      stdout.write(args.skip(1).map(specSection).join('\n'));
    } else if (args.length > 1 && args.first == 'api') {
      stdout.write(args.skip(1).expand(_dartFiles).map(_apiBlock).join('\n'));
    } else {
      throw const FormatException(
        'Aufruf: dart tool/kontext.dart <01-16 oder 09b> | spec <Teil>... | api <Pfad>...',
      );
    }
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 64;
  }
}

String _read(String path) {
  final File file = File(path);
  if (!file.existsSync()) {
    throw FormatException('$path fehlt. Im Repository-Wurzelordner aufrufen.');
  }
  return file.readAsStringSync().replaceAll('\r\n', '\n');
}

/// Auftrag, Hinweise, Spec-Teile und Signaturen für [step].
String stepContext(String step) {
  final String number = step.padLeft(step.endsWith('b') ? 3 : 2, '0');
  final String series = _read(_seriesPath);
  final RegExpMatch? match = RegExp(
    '^## Schritt $number/16 .*?\n```text\n(.*?)\n```',
    multiLine: true,
    dotAll: true,
  ).firstMatch(series);
  if (match == null) {
    throw FormatException('Schritt $number/16 steht nicht in $_seriesPath.');
  }
  final String order = match.group(1)!;

  final File notesFile = File('$_notesDir/$number.md');
  final String notes = notesFile.existsSync() ? _read(notesFile.path) : '';

  final StringBuffer out = StringBuffer()
    ..writeln('# AUFTRAG')
    ..writeln(order)
    ..writeln();
  if (notes.isNotEmpty) {
    out
      ..writeln('# HINWEISE ($_notesDir/$number.md)')
      ..writeln(notes.trim())
      ..writeln();
    for (final String path in _paths(_line(notes, 'Recherche:'))) {
      out
        ..writeln('# RECHERCHE ($path)')
        ..writeln(_read(path).trim())
        ..writeln();
    }
  }

  out.writeln('# SPEZIFIKATION (Auszug aus $_specPath)');
  for (final String part in _specParts(order, notes)) {
    out.writeln(specSection(part));
  }

  final int from = order.indexOf('Kontext-Referenzen');
  final int to = order.indexOf('Prüfe den beigefügten Ist-Stand');
  out.writeln('# SIGNATUREN DER KONTEXT-REFERENZEN');
  final Set<String> references = <String>{
    if (from >= 0 && to > from) ..._paths(order.substring(from, to)),
    ..._paths(_line(notes, 'Zusätzliche Signaturen:')),
  };
  for (final String path in references) {
    if (path.endsWith('.dart') || path.endsWith('*')) {
      for (final String file in _dartFiles(path)) {
        out.writeln(_apiBlock(file));
      }
    }
  }
  return out.toString();
}

String _line(String text, String prefix) => text.split('\n').firstWhere(
      (String l) => l.startsWith(prefix),
      orElse: () => '',
    );

/// Spec-Teile aus der Zeile `Spec-Teile:` der Hinweise, sonst aus dem Auftrag.
List<String> _specParts(String order, String notes) {
  final String? chosen =
      RegExp(r'^Spec-Teile: *(.+)$', multiLine: true).firstMatch(notes)?.group(1);
  if (chosen != null) return chosen.trim().split(RegExp(', *'));

  final String? source =
      RegExp(r'gegen SPEC_V4\.md \((.+?)\) auf').firstMatch(order)?.group(1);
  if (source == null) {
    throw const FormatException('Der Auftrag nennt keine Spec-Teile.');
  }
  final List<String> parts = <String>[];
  for (final RegExpMatch m
      in RegExp(r'(\d)(?:\.(\d))?(?:–\d\.(\d))?').allMatches(source)) {
    final String chapter = m.group(1)!;
    if (m.group(2) == null) {
      parts.add(chapter);
      continue;
    }
    final int first = int.parse(m.group(2)!);
    final int last = int.parse(m.group(3) ?? m.group(2)!);
    for (int i = first; i <= last; i++) {
      parts.add('$chapter.$i');
    }
  }
  return parts;
}

/// Text von `Teil <part>`: `2.7`, das ganze Kapitel `6` oder mit `5.1#Payload`
/// nur der Unterabschnitt, dessen Überschrift das Wort enthält.
String specSection(String selector) {
  final int hash = selector.indexOf('#');
  final String part = hash < 0 ? selector : selector.substring(0, hash);
  final List<String> lines = _read(_specPath).split('\n');
  final String level = part.contains('.') ? '###' : '##';
  int start =
      lines.indexWhere((String l) => l.startsWith('$level Teil $part '));
  if (start < 0) {
    throw FormatException('Teil $part steht nicht in $_specPath.');
  }
  int end = start + 1;
  bool inCode = false;
  while (end < lines.length) {
    if (lines[end].trimLeft().startsWith('```')) inCode = !inCode;
    if (!inCode &&
        (lines[end].startsWith('## ') ||
            (level == '###' && lines[end].startsWith('### ')))) {
      break;
    }
    end++;
  }
  if (hash >= 0) {
    final String word = selector.substring(hash + 1);
    start = lines.indexWhere(
      (String l) => l.startsWith('#### ') && l.contains(word),
      start,
    );
    if (start < 0 || start >= end) {
      throw FormatException('Teil $part hat keinen Abschnitt „$word“.');
    }
    final int next = lines.indexWhere(
      (String l) => l.startsWith('#### '),
      start + 1,
    );
    if (next >= 0 && next < end) end = next;
  }
  final String text = lines.sublist(start, end).join('\n').trimRight();
  return '[Zeile ${start + 1}-$end]\n'
      '${text.replaceFirst(RegExp(r'\n+---$'), '')}\n';
}

/// Dateipfade in Backticks. `a/b.dart` & `c.dart` ergibt auch `a/c.dart`.
Iterable<String> _paths(String text) sync* {
  String directory = '';
  for (final RegExpMatch m in RegExp('`([^`]+)`').allMatches(text)) {
    final String path = m.group(1)!;
    if (path.contains('/')) {
      directory = path.substring(0, path.lastIndexOf('/') + 1);
      yield path.replaceFirst('*.dart', '*');
    } else if (path.endsWith('.dart')) {
      yield '$directory$path';
    }
  }
}

List<String> _dartFiles(String path) {
  final String clean = path.replaceAll(r'\', '/');
  if (clean.endsWith('.dart')) return <String>[clean];
  final bool flat = clean.endsWith('*');
  final Directory directory =
      Directory(flat ? clean.substring(0, clean.length - 1) : clean);
  if (!directory.existsSync()) return <String>[clean];
  return directory
      .listSync(recursive: !flat)
      .whereType<File>()
      .map((File f) => f.path.replaceAll(r'\', '/'))
      .where((String p) => p.endsWith('.dart'))
      .toList()
    ..sort();
}

String _apiBlock(String path) {
  if (!path.endsWith('.dart') || !File(path).existsSync()) {
    return '## $path\nNOCH NICHT VORHANDEN\n';
  }
  return '## $path\n```dart\n${outline(_read(path))}```\n';
}

/// Öffentliche Deklarationen von [source] ohne Rümpfe und Kommentare.
String outline(String source) {
  final String code = _blank(source);
  final StringBuffer out = StringBuffer();
  _outlineBlock(source, code, 0, code.length, '', null, out);
  return out.toString();
}

void _outlineBlock(
  String source,
  String code,
  int start,
  int end,
  String indent,
  String? typeName,
  StringBuffer out,
) {
  final Map<String, List<String>> fields = <String, List<String>>{};
  final StringBuffer rest = StringBuffer();
  int i = start;
  while (i < end) {
    final int headStart = i;
    int depth = 0;
    int bodyStart = -1;
    int assign = -1;
    while (i < end) {
      final String c = code[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (c == '=' && depth == 0 && assign < 0 && !_isOperatorSign(code, i)) {
        assign = i;
      }
      if (c == '{') {
        if (depth == 0 && assign < 0) {
          bodyStart = i;
          break;
        }
        depth++;
      }
      if (c == '}') depth--;
      if (c == ';' && depth == 0) break;
      i++;
    }
    final int headEnd = assign >= 0 ? assign : i;
    int next = i + 1;
    if (bodyStart >= 0) {
      int braces = 1;
      next = bodyStart + 1;
      while (next < end && braces > 0) {
        if (code[next] == '{') braces++;
        if (code[next] == '}') braces--;
        next++;
      }
    }
    // Standardwerte wie 'active' stehen nur im Original, Kommentare nur dort.
    final String head = _clean(source, code, headStart, headEnd);
    final RegExpMatch? type = RegExp(
      r'^(?:(?:abstract|final|sealed|base|interface|mixin) )*(?:class|mixin|enum|extension(?: type)?) (\w+)',
    ).firstMatch(head);
    if (bodyStart >= 0 && type != null) {
      final String name = type.group(1)!;
      if (!name.startsWith('_')) {
        rest.writeln('$indent$head {');
        if (head.startsWith('enum ')) {
          final String values = code.substring(bodyStart + 1, next - 1);
          rest.writeln(
            '$indent  ${_squash(values.split(';').first).replaceFirst(RegExp(r',$'), '')}',
          );
        } else {
          _outlineBlock(
            source, code, bodyStart + 1, next - 1, '$indent  ', name, rest);
        }
        rest.writeln('$indent}');
      }
    } else if (_isPublic(head, typeName)) {
      final RegExpMatch? field = RegExp(
        r'^((?:static )?(?:late )?(?:final|const) .+?) (\w+)$',
      ).firstMatch(head);
      if (field == null) {
        rest.writeln('$indent$head;');
      } else if (!field.group(2)!.startsWith('_')) {
        final String literal = assign < 0
            ? ''
            : _squash(source.substring(assign + 1, i)).trim();
        final bool short = head.contains('const ') &&
            literal.length <= 40 &&
            literal.isNotEmpty;
        fields
            .putIfAbsent(field.group(1)!, () => <String>[])
            .add(short ? '${field.group(2)} = $literal' : field.group(2)!);
      }
    }
    i = next;
  }
  fields.forEach((String type, List<String> names) {
    out.writeln('$indent$type ${names.join(', ')};');
  });
  out.write(rest);
}

bool _isOperatorSign(String code, int i) {
  final String next = i + 1 < code.length ? code[i + 1] : '';
  final String previous = i > 0 ? code[i - 1] : '';
  return next == '=' || previous == '=' || '!<>'.contains(previous);
}

bool _isPublic(String head, String? typeName) {
  if (head.isEmpty || RegExp(r'^(import|export|library|part) ').hasMatch(head)) {
    return false;
  }
  // Standard-Mitglieder kosten nur Platz: ==, hashCode, toString.
  if (RegExp(r'operator ==|get hashCode|String toString\(').hasMatch(head)) {
    return false;
  }
  if (RegExp(r'(^|[ .])_\w+(<[^(]*>)?\(').hasMatch(head)) return false;
  final String name = head.split('(').first.trim().split(' ').last;
  if (name.startsWith('_')) return false;
  // copyWith wiederholt nur die Felder.
  return !(typeName != null && name == 'copyWith');
}

String _clean(String source, String code, int start, int end) {
  // Kommentare sind in [code] Leerzeichen, Texte sind dort \x01.
  final StringBuffer kept = StringBuffer();
  for (int i = start; i < end; i++) {
    kept.write(code[i] == '\x01' ? source[i] : code[i]);
  }
  String head = _squash(kept.toString());
  head = head.replaceAll(RegExp(r'@\w+(\([^)]*\))? '), '');
  // Initialisierungsliste eines Konstruktors abschneiden.
  int depth = 0;
  for (int i = 0; i < head.length; i++) {
    if ('([{'.contains(head[i])) depth++;
    if (')]}'.contains(head[i])) depth--;
    if (head[i] == ':' && depth == 0 && i > 0 && head[i - 1] == ' ') {
      return head.substring(0, i).trim();
    }
  }
  return head.replaceFirst(RegExp(r' (async\*?|sync\*)$'), '').trim();
}

String _squash(String text) => text
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAllMapped(RegExp(r', ?([)}\]])'), (Match m) => m.group(1)!)
    .replaceAll(RegExp(r'(?<=[(\[{]) '), '')
    .trim();

/// Ersetzt Kommentare durch Leerzeichen und Texte durch `\x01`, damit Klammern
/// darin nicht zählen. Die Länge bleibt gleich.
String _blank(String source) {
  final List<String> out = source.split('');
  int i = 0;

  void fill(int from, int to, String mark) {
    for (int k = from; k < to && k < out.length; k++) {
      if (out[k] != '\n') out[k] = mark;
    }
  }

  while (i < source.length) {
    final int start = i;
    if (source.startsWith('//', i)) {
      final int end = source.indexOf('\n', i);
      i = end < 0 ? source.length : end;
      fill(start, i, ' ');
    } else if (source.startsWith('/*', i)) {
      final int end = source.indexOf('*/', i + 2);
      i = end < 0 ? source.length : end + 2;
      fill(start, i, ' ');
    } else if (source[i] == "'" || source[i] == '"') {
      final bool raw = i > 0 &&
          source[i - 1] == 'r' &&
          (i < 2 || !RegExp(r'\w').hasMatch(source[i - 2]));
      i = _stringEnd(source, i, raw: raw);
      fill(start, i, '\x01');
    } else {
      i++;
    }
  }
  return out.join();
}

int _stringEnd(String source, int start, {required bool raw}) {
  final String quote = source[start];
  final String mark =
      source.startsWith(quote * 3, start) ? quote * 3 : quote;
  int i = start + mark.length;
  while (i < source.length && !source.startsWith(mark, i)) {
    if (!raw && source[i] == r'\') {
      i += 2;
    } else if (!raw && source.startsWith(r'${', i)) {
      int depth = 1;
      i += 2;
      while (i < source.length && depth > 0) {
        if (source[i] == "'" || source[i] == '"') {
          i = _stringEnd(source, i, raw: false);
          continue;
        }
        if (source[i] == '{') depth++;
        if (source[i] == '}') depth--;
        i++;
      }
    } else {
      i++;
    }
  }
  return i + mark.length;
}
