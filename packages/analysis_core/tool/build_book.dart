// Debyut kitobini yasaydi: nazariyadagi har bir pozitsiya bitta qatorda.
//
//   dart run tool/build_book.dart <tsv papkasi> ../../app/assets/opening_book.txt
//
// Manba: https://github.com/lichess-org/chess-openings (a.tsv ... e.tsv, CC0).
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' hide File;

void main(List<String> args) {
  final keys = <String>{};
  for (final name in ['a', 'b', 'c', 'd', 'e']) {
    for (final line in File('${args[0]}/$name.tsv').readAsLinesSync().skip(1)) {
      Position position = Chess.initial;
      for (final token in line.split('\t')[2].split(' ')) {
        if (token.endsWith('.')) continue;
        position = position.playUnchecked(position.parseSan(token)!);
        keys.add(bookKey(position));
      }
    }
  }
  File(args[1]).writeAsStringSync('${(keys.toList()..sort()).join('\n')}\n');
  stdout.writeln('${keys.length} pozitsiya');
}
