// Debyut kitobini yasaydi: nazariyadagi har bir pozitsiya bitta qatorda, nomi
// bo'lsa, undan keyin tabulyatsiya bilan.
//
//   dart run tool/build_book.dart <tsv papkasi> ../../app/assets/opening_book.txt
//
// Manba: https://github.com/lichess-org/chess-openings (a.tsv ... e.tsv, CC0).
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' hide File;

void main(List<String> args) {
  final names = <String, String?>{};
  for (final name in ['a', 'b', 'c', 'd', 'e']) {
    for (final line in File('${args[0]}/$name.tsv').readAsLinesSync().skip(1)) {
      final [_, title, pgn] = line.split('\t');
      Position position = Chess.initial;
      for (final token in pgn.split(' ')) {
        if (token.endsWith('.')) continue;
        position = position.playUnchecked(position.parseSan(token)!);
        names.putIfAbsent(bookKey(position), () => null);
      }
      names[bookKey(position)] ??= title;
    }
  }
  final lines = [
    for (final MapEntry(:key, value: name) in names.entries)
      name == null ? key : '$key\t$name',
  ]..sort();
  File(args[1]).writeAsStringSync('${lines.join('\n')}\n');
  stdout.writeln(
    '${names.length} pozitsiya, ${names.values.nonNulls.length} nom',
  );
}
