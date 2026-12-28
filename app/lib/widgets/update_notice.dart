import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import 'empty_page.dart';
import 'open_link.dart';

/// "Yangi versiya bor" tasmasi. Yopilsa, keyingi versiyagacha chiqmaydi.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([services.config, services.settings]),
    builder: (context, _) {
      final settings = services.settings;
      final update = services.config.update;
      if (update == null || settings.updateDismissed == update.build) {
        return const SizedBox.shrink();
      }
      final strings = context.strings;
      return Material(
        color: pine,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.updateTitle,
                        style: const TextStyle(
                          color: gold,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (update.messages[settings.language] case final text?)
                        Text(
                          text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: cream),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: gold),
                  onPressed: () => openLink(context, update.url),
                  child: Text(strings.updateAction),
                ),
                IconButton(
                  color: creamMuted,
                  tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                  onPressed: () => settings.updateDismissed = update.build,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Versiya juda eski bo'lsa, ilova o'rnida faqat yangilash sahifasi turadi.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.services, required this.child});

  final AppServices services;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: services.config,
    builder: (context, _) {
      final update = services.config.update;
      final required = update != null && update.isRequired;
      return Stack(
        fit: StackFit.expand,
        children: [
          // Joyida qoladi: ochiq o'yin yoki tahlil yo'qolmasin.
          Offstage(
            offstage: required,
            child: ExcludeFocus(excluding: required, child: child),
          ),
          if (required)
            Scaffold(
              body: SafeArea(
                child: Builder(
                  builder: (context) => EmptyPage(
                    icon: Icons.system_update_rounded,
                    title: context.strings.updateRequiredTitle,
                    text:
                        update.messages[services.settings.language] ??
                        context.strings.updateRequiredText,
                    action: context.strings.updateAction,
                    onAction: () => openLink(context, update.url),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
