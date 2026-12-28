import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../remote/remote_config.dart';

import '../app_services.dart';
import '../app_store.dart';
import '../device_status.dart';
import '../formatting.dart';
import '../strong_net.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/strong_net_progress.dart';

/// Ilova egallagan joy va uni bo'shatish.
class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<StorageScreen> createState() => _StorageScreenState();
}

class _StorageScreenState extends State<StorageScreen> {
  DeviceStatus _device = const DeviceStatus();
  List<StoredText>? _analyses;
  List<StoredText> _old = const [];

  AppStore get _store => widget.services.store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final device = await widget.services.readDevice();
    final analyses = await _store.analyses();
    final old = await _store.oldAnalyses();
    if (!mounted) return;
    setState(() {
      _device = device;
      _analyses = analyses;
      _old = old;
    });
  }

  Future<void> _delete(List<StoredText> analyses, String title) async {
    final accepted = await confirm(
      context,
      title: title,
      text: context.strings.cleanText(analyses.length, _size(analyses)),
      action: context.strings.clean,
    );
    if (!accepted) return;
    await _store.deleteAnalyses([for (final a in analyses) a.name]);
    await _load();
  }

  static int _size(List<StoredText> analyses) =>
      analyses.fold(0, (sum, a) => sum + a.bytes);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final strings = context.strings;
    final analyses = _analyses;
    final free = _device.freeBytes;
    final net = widget.services.strongNet;
    Widget section(String title, List<Widget> children) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: text.titleMedium),
            const SizedBox(height: 6),
            ...children,
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(strings.storage)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                section(strings.savedAnalyses(_store.user?.username ?? ''), [
                  Text(
                    analyses == null
                        ? strings.computing
                        : analyses.isEmpty
                        ? strings.noSavedAnalyses
                        : strings.analysesSize(
                            analyses.length,
                            _size(analyses),
                          ),
                  ),
                  if (free != null)
                    Text(
                      strings.freeSpace(free),
                      style: free < lowStorageBytes
                          ? TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            )
                          : null,
                    ),
                  if (_old.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => _delete(_old, strings.cleanOldTitle),
                      child: Text(strings.cleanOld(_old.length)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.recentKept(AppStore.recentCount),
                      style: text.bodySmall,
                    ),
                  ],
                  if (analyses != null && analyses.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => _delete(analyses, strings.cleanAllTitle),
                      child: Text(strings.cleanAll),
                    ),
                  ],
                ]),
                // O'chirib qo'yilgan bo'lsa ham, yuklangani joy egallaydi.
                if (net.isReady ||
                    (net.state != StrongNetState.unsupported &&
                        widget.services.config.isOn(Feature.strongEngine))) ...[
                  const SizedBox(height: 12),
                  section(strings.strongEngine, [
                    Text(strings.strongEngineText(net.size)),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: net,
                      builder: (context, _) => net.isReady
                          ? OutlinedButton(
                              onPressed: () async {
                                await net.delete();
                                await _load();
                              },
                              child: Text(strings.delete),
                            )
                          : StrongNetProgress(
                              net: net,
                              onDownload: () async {
                                await net.download(
                                  freeBytes:
                                      (await widget.services.readDevice())
                                          .freeBytes,
                                );
                                await _load();
                              },
                            ),
                    ),
                  ]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
