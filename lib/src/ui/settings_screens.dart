import 'package:flutter/material.dart';

import '../ads/ad_service.dart';
import '../crosspromo.dart';
import '../iap/iap_service.dart';
import '../localization.dart';
import 'parental_gate.dart';

const privacyPolicyUrl = 'https://benahmetcelik.github.io/webkedi-privacy/';

/// Reusable settings page. Apps pass [extra] for app-specific tiles.
class CoreSettingsScreen extends StatelessWidget {
  const CoreSettingsScreen({
    super.key,
    required this.l10n,
    required this.iap,
    required this.ads,
    required this.crossPromo,
    required this.removeAdsId,
    required this.adsRemoved,
    this.extra = const [],
  });

  final Localizer l10n;
  final IapService iap;
  final AdService ads;
  final CrossPromo crossPromo;
  final String removeAdsId;
  final bool Function() adsRemoved;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([l10n, iap]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.t('core.settings'))),
        body: ListView(children: [
          SettingsHeader(l10n.t('core.section_general')),
          ListTile(
            leading: const Icon(Icons.language_rounded),
            title: Text(l10n.t('core.language')),
            trailing: DropdownButton<String>(
              key: const Key('lang_dropdown'),
              value: l10n.preference,
              onChanged: (v) => v == null ? null : l10n.setPreference(v),
              items: [
                DropdownMenuItem(value: 'system', child: Text(l10n.t('core.language_system'))),
                const DropdownMenuItem(value: 'en', child: Text('English')),
                const DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
              ],
            ),
          ),
          ...extra,
          const Divider(),
          SettingsHeader(l10n.t('core.section_purchases')),
          ListTile(
            leading: const Icon(Icons.block_rounded),
            title: Text(l10n.t('core.remove_ads')),
            subtitle: adsRemoved() ? Text(l10n.t('core.purchased')) : null,
            // No placeholder text while the store price is unknown (store screenshots, offline devices).
            trailing: adsRemoved() || iap.priceOf(removeAdsId) == null
                ? null
                : Text(iap.priceOf(removeAdsId)!, key: const Key('price_remove_ads')),
            enabled: !adsRemoved(),
            onTap: () async {
              if (!iap.available && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.t('core.store_unavailable'))));
                return;
              }
              if (await ParentalGate.ask(context, l10n)) await iap.buy(removeAdsId);
            },
          ),
          ListTile(
            leading: const Icon(Icons.restore_rounded),
            title: Text(l10n.t('core.restore')),
            onTap: () async {
              if (await ParentalGate.ask(context, l10n)) await iap.restore();
            },
          ),
          const Divider(),
          SettingsHeader(l10n.t('core.section_about')),
          if (ads.privacyOptionsRequired)
            ListTile(leading: const Icon(Icons.shield_rounded), title: Text(l10n.t('core.ads_privacy')), onTap: ads.showPrivacyOptions),
          ListTile(
            leading: const Icon(Icons.privacy_tip_rounded),
            title: Text(l10n.t('core.privacy')),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PrivacyScreen(l10n: l10n))),
          ),
          ListTile(
            leading: const Icon(Icons.apps_rounded),
            title: Text(l10n.t('core.more_apps')),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MoreAppsScreen(l10n: l10n, crossPromo: crossPromo))),
          ),
        ]),
      ),
    );
  }
}

/// Small section header in the primary colour (Material 3 settings pattern).
class SettingsHeader extends StatelessWidget {
  const SettingsHeader(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 24, 16, 8),
        child: Text(text,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key, required this.l10n});
  final Localizer l10n;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.t('core.privacy_title'))),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.t('core.privacy_body')),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('privacy_open'),
              onPressed: () => ParentalGate.openExternal(context, l10n, Uri.parse(privacyPolicyUrl)),
              child: Text(l10n.t('core.privacy')),
            ),
          ]),
        ),
      );
}

/// Cross-promo list: informational only, every tap passes the parental gate, no rewards.
class MoreAppsScreen extends StatelessWidget {
  const MoreAppsScreen({super.key, required this.l10n, required this.crossPromo, this.isIos});
  final Localizer l10n;
  final CrossPromo crossPromo;
  final bool? isIos;

  @override
  Widget build(BuildContext context) {
    final ios = isIos ?? Theme.of(context).platform == TargetPlatform.iOS;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('core.more_apps'))),
      body: FutureBuilder<List<PromoGame>>(
        future: crossPromo.load(),
        builder: (context, snap) {
          final games = snap.data ?? const [];
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(children: [
            for (final g in games)
              ListTile(
                leading: Image.network(g.icon, width: 44, height: 44, errorBuilder: (_, _, _) => const Icon(Icons.games_rounded)),
                title: Text(g.titleFor(l10n.code)),
                subtitle: Text(g.taglineFor(l10n.code)),
                onTap: () {
                  final u = g.storeUri(ios: ios);
                  if (u != null) ParentalGate.openExternal(context, l10n, u);
                },
              ),
          ]);
        },
      ),
    );
  }
}
