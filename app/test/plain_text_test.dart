import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/plain_text.dart';

void main() {
  test("yurish g'oyasi kimning yurishi ekaniga qarab aytiladi", () {
    final position = Chess.fromSetup(
      Setup.parseFen('r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1'),
    );
    final idea = findIdeas(position, Move.parse('b5c7')!).first;
    expect(idea.kind, IdeaKind.fork);
    expect(
      ideaText(idea, mine: true),
      startsWith('Vilka: birdaniga raqibning shohiga va ruxiga hujum qiladi.'),
    );
    expect(
      ideaText(idea, mine: false),
      startsWith('Vilka: birdaniga shohingizga va ruxingizga hujum qiladi.'),
    );
  });
}
