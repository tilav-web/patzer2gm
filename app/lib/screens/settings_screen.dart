import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../engine_factory.dart';
import '../game_analysis.dart';
import '../l10n/language.dart';
import '../l10n/strings.dart';
import '../licenses.dart';
import '../theme.dart';
import '../widgets/open_link.dart';
import '../widgets/telemetry_consent.dart';
import 'feedback_screen.dart';
import 'news_screen.dart';
import 'storage_screen.dart';

/// Ilova ko'rinishi va ishlashi bir joyda. O'zgarish darhol kuchga kiradi.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final settings = services.settings, telemetry = services.telemetry;
    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([settings, telemetry, services.news]),
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    _Section(
                      title: strings.languageTitle,
                      child: _Choices(
                        values: AppLanguage.values,
                        selected: settings.language,
                        label: (language) => language.title,
                        onSelected: (value) => settings.language = value,
                      ),
                    ),
                    _Section(
                      title: strings.themeTitle,
                      child: _Choices(
                        values: ThemeMode.values,
                        selected: settings.themeMode,
                        label: strings.themeMode,
                        onSelected: (mode) => settings.themeMode = mode,
                      ),
                    ),
                    _Section(
                      title: strings.boardTitle,
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final board in BoardTheme.values)
                            _BoardSample(
                              board: board,
                              label: strings.boardTheme(board),
                              selected: board == settings.board,
                              onTap: () => settings.board = board,
                            ),
                        ],
                      ),
                    ),
                    _AnalysisSection(services: services),
                    if (services.news.isEnabled)
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: const Icon(Icons.campaign_outlined),
                          title: Text(strings.news),
                          subtitle: Text(strings.newsHint),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 8,
                            children: [
                              if (services.news.unread > 0)
                                Badge.count(count: services.news.unread),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => NewsScreen(news: services.news),
                            ),
                          ),
                        ),
                      ),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const Icon(Icons.storage),
                        title: Text(strings.storage),
                        subtitle: Text(strings.storageHint),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => StorageScreen(services: services),
                          ),
                        ),
                      ),
                    ),
                    if (telemetry.isEnabled) ...[
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: const Icon(Icons.chat_bubble_outline),
                          title: Text(strings.feedback),
                          subtitle: Text(strings.feedbackHint),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  FeedbackScreen(telemetry: telemetry),
                            ),
                          ),
                        ),
                      ),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: SwitchListTile(
                          secondary: const Icon(Icons.insights_outlined),
                          title: Text(strings.statisticsSwitch),
                          subtitle: Text(strings.statisticsSwitchHint),
                          value: telemetry.isAllowed,
                          onChanged: (allowed) =>
                              telemetry.choose(allowed: allowed),
                        ),
                      ),
                    ],
                    // Do'konlar bu havola ilovaning o'zida ham bo'lishini
                    // talab qiladi.
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: Text(strings.privacyPolicy),
                        subtitle: Text(strings.privacyPolicyHint),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () =>
                            openLink(context, privacyPolicy(settings.language)),
                      ),
                    ),
                    // Stockfish va shaxmat paketlari GPL-3.0 da: litsenziya matni
                    // va manba kodi ilovadan ochilishi kerak.
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.code),
                            title: Text(strings.sourceCode),
                            subtitle: Text(strings.sourceCodeHint),
                            trailing: const Icon(Icons.open_in_new),
                            onTap: () => openLink(context, sourceCode),
                          ),
                          ListTile(
                            leading: const Icon(Icons.description_outlined),
                            title: Text(strings.licenses),
                            subtitle: Text(strings.licensesHint),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => showLicensePage(
                              context: context,
                              applicationName: 'Patzer2GM',
                              applicationLegalese: '© 2026 TILAV MCHJ, GPL-3.0',
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Chess.com API shartlari buni ochiq yozishni talab qiladi.
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        strings.independentApp,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnalysisSection extends StatefulWidget {
  const _AnalysisSection({required this.services});

  final AppServices services;

  @override
  State<_AnalysisSection> createState() => _AnalysisSectionState();
}

class _AnalysisSectionState extends State<_AnalysisSection> {
  /// 40 yurish: ikkala tomonniki va boshlang'ich holat.
  static const _samplePositions = 81;

  bool _enoughMemory = false;

  @override
  void initState() {
    super.initState();
    widget.services.readDevice().then((device) {
      if (!mounted) return;
      setState(
        () => _enoughMemory =
            (device.memoryBytes ?? 0) >= EnginePower.strongMemory,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final settings = widget.services.settings;
    final level = settings.analysisLevel, power = settings.enginePower;
    final title = Theme.of(context).textTheme.titleSmall;
    return _Section(
      title: strings.analysisSettings,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Choices(
            values: AnalysisLevel.values,
            selected: level,
            label: strings.analysisLevel,
            onSelected: (value) => settings.analysisLevel = value,
          ),
          const SizedBox(height: 6),
          Text(strings.analysisLevelHint(level.timeOf(_samplePositions))),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.autoAnalyse),
            value: settings.autoAnalyse,
            onChanged: (value) => settings.autoAnalyse = value,
          ),
          if (defaultTargetPlatform == TargetPlatform.windows) ...[
            const SizedBox(height: 6),
            Text(strings.enginePowerTitle, style: title),
            const SizedBox(height: 8),
            _Choices(
              values: [
                for (final value in EnginePower.values)
                  if (value != EnginePower.strong ||
                      _enoughMemory ||
                      power == value)
                    value,
              ],
              selected: power,
              label: strings.enginePower,
              onSelected: (value) => settings.enginePower = value,
            ),
            const SizedBox(height: 6),
            Text(strings.enginePowerHint(power)),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

/// Bittasi tanlanadigan variantlar. Tor ekranda keyingi qatorga o'tadi.
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final value in values)
        ChoiceChip(
          label: Text(label(value)),
          selected: value == selected,
          onSelected: (_) => onSelected(value),
        ),
    ],
  );
}

/// Doska rangining kichik namunasi.
class _BoardSample extends StatelessWidget {
  const _BoardSample({
    required this.board,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  static const _size = 58.0;

  final BoardTheme board;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    width: 3,
                    color: selected ? colors.secondary : Colors.transparent,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: StaticChessboard(
                    size: _size,
                    orientation: Side.white,
                    fen: '8/8/8/8/8/8/PPPPPPPP/RNBQKBNR w - - 0 1',
                    settings: StaticChessboardSettings(
                      colorScheme: board.colors,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
