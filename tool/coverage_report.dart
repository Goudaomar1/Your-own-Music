import 'dart:io';

/// Prints the line coverage of every file in `lib/` and fails when the total
/// is below the target.
///
/// Usage: dart run tool/coverage_report.dart --min 90
void main(List<String> args) {
  final minIndex = args.indexOf('--min');
  final min = minIndex >= 0 && minIndex + 1 < args.length
      ? int.parse(args[minIndex + 1])
      : 80;

  final file = File('coverage/lcov.info');
  if (!file.existsSync()) {
    stderr.writeln('No coverage/lcov.info. Run: flutter test --coverage');
    exit(2);
  }

  final rows = <String, List<int>>{};
  var totalFound = 0;
  var totalHit = 0;

  for (final block in file.readAsStringSync().split('end_of_record')) {
    String? source;
    var found = 0;
    var hit = 0;
    for (final raw in block.split('\n')) {
      final line = raw.trim();
      if (line.startsWith('SF:')) {
        source = line.substring(3).trim();
      } else if (line.startsWith('DA:')) {
        final parts = line.substring(3).split(',');
        found++;
        if ((int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0) > 0) hit++;
      }
    }
    if (source == null) continue;
    final normalized = source.replaceAll('\\', '/');
    if (!normalized.startsWith('lib/')) continue;
    rows[normalized] = [hit, found];
    totalHit += hit;
    totalFound += found;
  }

  final keys = rows.keys.toList()..sort();
  for (final key in keys) {
    final row = rows[key]!;
    final pct = row[1] == 0 ? 100.0 : row[0] * 100 / row[1];
    stdout.writeln(
        '${pct.toStringAsFixed(1).padLeft(6)}%  ${row[0]}/${row[1]}  $key');
  }

  final total = totalFound == 0 ? 0.0 : totalHit * 100 / totalFound;
  stdout.writeln('-' * 60);
  stdout.writeln(
      'TOTAL: ${total.toStringAsFixed(2)}%  $totalHit/$totalFound lines  (target $min%)');

  if (total < min) {
    stderr.writeln('Coverage is below the $min% floor.');
    exit(1);
  }
}
