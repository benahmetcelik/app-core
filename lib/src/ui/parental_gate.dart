import 'dart:math';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../localization.dart';

/// Simple arithmetic gate shown before every external link or store jump.
class ParentalGate {
  static Future<bool> ask(BuildContext context, Localizer l10n, {Random? random}) async {
    final r = random ?? Random();
    final a = 6 + r.nextInt(7), b = 4 + r.nextInt(6);
    final ctrl = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(l10n.t('core.gate_title')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(l10n.t('core.gate_body', {'a': '$a', 'b': '$b'})),
            TextField(
              key: const Key('gate_input'),
              controller: ctrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(errorText: error),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('core.cancel'))),
            TextButton(
              key: const Key('gate_ok'),
              onPressed: () {
                if (int.tryParse(ctrl.text.trim()) == a + b) {
                  Navigator.pop(ctx, true);
                } else {
                  set(() => error = l10n.t('core.gate_wrong'));
                }
              },
              child: Text(l10n.t('core.ok')),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  /// Gate, then open [uri] in the external browser/store.
  static Future<void> openExternal(BuildContext context, Localizer l10n, Uri uri) async {
    if (await ask(context, l10n)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
