import 'package:material_ui/material_ui.dart';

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
      text:
          "${analyses.length} ta tahlil o'chiriladi, "
          "${_size(analyses)} bo'shaydi. O'yinlaringiz, sevimlilar va "
          'mashqlar qoladi, o\'yinlarni qayta tahlil qilish mumkin.',
      action: 'Tozalash',
    );
    if (!accepted) return;
    await _store.deleteAnalyses([for (final a in analyses) a.name]);
    await _load();
  }

  static String _size(List<StoredText> analyses) =>
      formatBytes(analyses.fold(0, (sum, a) => sum + a.bytes));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
      appBar: AppBar(title: const Text('Xotira')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                section('${_store.user?.username}: saqlangan tahlillar', [
                  Text(
                    analyses == null
                        ? 'Hisoblanmoqda...'
                        : analyses.isEmpty
                        ? "Hali saqlangan tahlil yo'q."
                        : '${analyses.length} ta tahlil, ${_size(analyses)}',
                  ),
                  if (free != null)
                    Text(
                      "Qurilmada ${formatBytes(free)} bo'sh joy bor.",
                      style: free < lowStorageBytes
                          ? TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            )
                          : null,
                    ),
                  if (_old.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () =>
                          _delete(_old, 'Eski tahlillar tozalansinmi?'),
                      child: Text('Eskilarini tozalash (${_old.length} ta)'),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Oxirgi ${AppStore.recentCount} tasi va sevimlilar qoladi.',
                      style: text.bodySmall,
                    ),
                  ],
                  if (analyses != null && analyses.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          _delete(analyses, 'Barcha tahlillar tozalansinmi?'),
                      child: const Text('Hammasini tozalash'),
                    ),
                  ],
                ]),
                if (net.state != StrongNetState.unsupported) ...[
                  const SizedBox(height: 12),
                  section('Kuchli dvijok', [
                    Text(
                      'Chuqur tahlilda nozik xatolarni aniqroq topadi. '
                      '${formatBytes(net.size)} joy egallaydi.',
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: net,
                      builder: (context, _) => net.isReady
                          ? OutlinedButton(
                              onPressed: () async {
                                await net.delete();
                                await _load();
                              },
                              child: const Text("O'chirish"),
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
