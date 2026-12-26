import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side, Square;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../formatting.dart';
import '../theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/glyph_badge.dart';
import 'games_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.services, this.adding = false});

  final AppServices services;

  /// Kirgan foydalanuvchi yana bir profil qo'shyapti, orqaga qaytishi mumkin.
  final bool adding;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_loading) return;
    final username = parseUsername(_controller.text);
    if (username == null) {
      setState(() => _error = 'Username yoki profil havolasini kiriting.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await widget.services.client.user(username);
      await widget.services.store.logIn(user);
      if (!mounted) return;
      // Orqaga qaytish yo'q: profildan menyu orqali chiqiladi.
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => GamesScreen(services: widget.services, user: user),
        ),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: buildTheme(Brightness.dark),
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Builder(builder: _buildPage),
    ),
  );

  /// Kirish sahifasi har doim logo ranglarida.
  Widget _buildPage(BuildContext context) {
    return Scaffold(
      backgroundColor: pine,
      appBar: widget.adding
          ? AppBar(title: const Text("Profil qo'shish"))
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= wideBreakpoint;
            final form = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: _buildForm(context),
            );
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: wide
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: form),
                          const SizedBox(width: 64),
                          const _Example(size: 400),
                        ],
                      )
                    : Column(
                        children: [
                          form,
                          const SizedBox(height: 32),
                          _Example(size: (box.maxWidth - 48).clamp(0.0, 340.0)),
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nomi hammaga ham tushunarli emas, shuning uchun shior yonida turadi.
        if (!widget.adding) ...[
          Row(
            children: [
              const BrandMark(size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(
                        const TextSpan(
                          text: 'Patzer',
                          children: [
                            TextSpan(
                              text: '2',
                              style: TextStyle(color: gold),
                            ),
                            TextSpan(text: 'GM'),
                          ],
                        ),
                        style: text.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                        ),
                      ),
                    ),
                    Text(
                      'Havaskordan grossmeystergacha',
                      style: text.bodyMedium?.copyWith(color: creamMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
        ],
        Text(
          "O'yiningizda nima xato ketganini tushuning",
          style: text.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          "Lichess o'yinlaringiz bepul tahlil qilinadi. Har bir xato oddiy "
          "tilda tushuntiriladi va to'g'ri yurish doskada ko'rsatiladi.",
          style: text.bodyLarge,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _controller,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _open(),
          decoration: InputDecoration(
            labelText: 'Lichess username yoki havola',
            prefixIcon: const Icon(Icons.person_outline),
            errorText: _error,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _loading ? null : _open,
          child: Text(_loading ? 'Yuklanmoqda...' : "O'yinlarimni ko'rsat"),
        ),
        const SizedBox(height: 8),
        Text(
          "Parol kerak emas: faqat ommaviy o'yinlar o'qiladi.",
          style: text.bodySmall,
        ),
      ],
    );
  }
}

/// Tahlil qanday ko'rinishining namunasi: "Tezkor mat".
class _Example extends StatelessWidget {
  const _Example({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: StaticChessboard(
              settings: const StaticChessboardSettings(
                colorScheme: boardColors,
              ),
              size: size,
              orientation: Side.white,
              fen: 'rnbqkbnr/pppp1ppp/8/4p3/6P1/5P2/PPPPP2P/RNBQKBNR b KQkq - 0 2',
              shapes: {
                Arrow(
                  color: replyMoveColor.withValues(alpha: 0.8),
                  orig: Square.d8,
                  dest: Square.h4,
                ),
                const CustomShape(
                  orig: Square.g4,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: FractionallySizedBox(
                      widthFactor: 0.5,
                      heightFactor: 0.5,
                      child: FittedBox(child: GlyphBadge(MoveGlyph.blunder)),
                    ),
                  ),
                ),
              },
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              GlyphBadge(MoveGlyph.blunder, size: 28),
              SizedBox(width: 10),
              Expanded(
                child: Text('Namuna: endi raqib 1 yurishda mat qila oladi.'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
