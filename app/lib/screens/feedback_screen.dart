import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../remote/telemetry.dart';

/// Taklif yoki muammoni ishlab chiquvchiga yozish.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key, required this.telemetry});

  final Telemetry telemetry;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _text = TextEditingController();
  final _contact = TextEditingController();
  var _kind = FeedbackKind.problem;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    setState(() => _sending = true);
    try {
      await widget.telemetry.sendFeedback(
        kind: _kind,
        text: _text.text.trim(),
        contact: _contact.text.trim(),
      );
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(strings.feedbackFailed)));
      if (mounted) setState(() => _sending = false);
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(strings.feedbackSent)));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final telemetry = widget.telemetry;
    return Scaffold(
      appBar: AppBar(title: Text(strings.feedback)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in FeedbackKind.values)
                        ChoiceChip(
                          label: Text(strings.feedbackKind(kind)),
                          selected: kind == _kind,
                          onSelected: (_) => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  TextField(
                    controller: _text,
                    minLines: 5,
                    maxLines: 12,
                    maxLength: 2000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: strings.feedbackText,
                      alignLabelWithHint: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  TextField(
                    controller: _contact,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: strings.feedbackContact,
                      helperText: strings.feedbackContactHint,
                      helperMaxLines: 3,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  Text(
                    strings.feedbackIncludes(telemetry.system, telemetry.build),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  ValueListenableBuilder(
                    valueListenable: _text,
                    builder: (context, value, _) => FilledButton(
                      onPressed: _sending || value.text.trim().isEmpty
                          ? null
                          : _send,
                      child: Text(strings.feedbackSend),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
