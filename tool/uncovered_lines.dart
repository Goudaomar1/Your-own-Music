import 'dart:io';

void main() {
  final file = File('coverage/lcov.info');
  if (!file.existsSync()) {
    stderr.writeln('No coverage/lcov.info');
    exit(2);
  }
  for (final block in file.readAsStringSync().split('end_of_record')) {
    String? source;
    final uncovered = <int>[];
    var found = 0;
    var hit = 0;
    for (final raw in block.split('\n')) {
      final line = raw.trim();
      if (line.startsWith('SF:')) {
        source = line.substring(3).trim().replaceAll('\\', '/');
      } else if (line.startsWith('DA:')) {
        final parts = line.substring(3).split(',');
        found++;
        final n = int.tryParse(parts[0]) ?? 0;
        final v = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
        if (v > 0) {
          hit++;
        } else {
          uncovered.add(n);
        }
      }
    }
    if (source == null || !source.startsWith('lib/')) continue;
    if (found == hit) continue;
    final pct = found == 0 ? 100.0 : hit * 100 / found;
    uncovered.sort();
    stdout.writeln('--- $source ${pct.toStringAsFixed(2)}% ($hit/$found)');
    stdout.writeln(uncovered.join(','));
  }
}
