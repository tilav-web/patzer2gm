/// Bitta endshpilning bir tildagi matnlari.
class EndgameText {
  const EndgameText({
    required this.name,
    required this.why,
    required this.moves,
    required this.careful,
  });

  final String name;

  /// Asosiy g'oya va u qachon kerak bo'lishi.
  final String why;

  /// Foydalanuvchi tomonining har yurishi sababi, darsdagi tartibda.
  final List<String> moves;

  /// Shu endshpilda ko'p uchraydigan xato.
  final String careful;
}
