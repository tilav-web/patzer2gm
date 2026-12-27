/// Bitta debyutning bir tildagi matnlari.
class OpeningText {
  const OpeningText({
    required this.name,
    required this.why,
    required this.moves,
    required this.plan,
    required this.careful,
  });

  final String name;

  /// Nega aynan shunday boshlash kerak va kimga mos.
  final String why;

  /// Har yurishning sababi, darsdagi tartibda.
  final List<String> moves;

  /// Darsdan keyin nima qilish kerak.
  final String plan;

  /// Shu debyutda ko'p uchraydigan xato.
  final String careful;
}

/// Bitta asosiy qoida.
typedef RuleText = ({String title, String text});
