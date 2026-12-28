import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/strings.dart';

/// Brauzerda ochadi. Ochilmasa, havolaning o'zi ko'rsatiladi.
Future<void> openLink(BuildContext context, Uri link) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = context.strings.linkNotOpened('$link');
  var opened = false;
  try {
    opened = await launchUrl(link, mode: LaunchMode.externalApplication);
  } on PlatformException {
    // Pastda xabar beriladi.
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(message)));
}
