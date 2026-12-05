import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'entitlements.dart';

/// in_app_purchase wrapper. Product ids are supplied by the app
/// (non-consumables only here; consumables handled as tips with no entitlement).
class IapService extends ChangeNotifier {
  IapService(this.entitlements, {required this.productIds, this.consumableIds = const {}});

  final Entitlements entitlements;
  final Set<String> productIds;
  final Set<String> consumableIds;
  Map<String, ProductDetails> products = {};
  bool available = false;

  /// Called after a consumable (tip) purchase completes.
  void Function(String id)? onConsumablePurchased;

  /// Localized store price for [id], or null while products are not loaded.
  String? priceOf(String id) => products[id]?.price;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  Future<void> init() async {
    try {
      final iap = InAppPurchase.instance;
      available = await iap.isAvailable();
      if (!available) return;
      _sub = iap.purchaseStream.listen(_onPurchases, onError: (_) {});
      final r = await iap.queryProductDetails({...productIds, ...consumableIds});
      products = {for (final p in r.productDetails) p.id: p};
      notifyListeners();
    } catch (_) {
      available = false;
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
        if (productIds.contains(p.productID)) await entitlements.grant(p.productID);
        if (p.status == PurchaseStatus.purchased && consumableIds.contains(p.productID)) {
          onConsumablePurchased?.call(p.productID);
        }
      }
      if (p.pendingCompletePurchase) await InAppPurchase.instance.completePurchase(p);
    }
    notifyListeners();
  }

  Future<bool> buy(String id) async {
    final d = products[id];
    if (d == null) return false;
    final param = PurchaseParam(productDetails: d);
    return consumableIds.contains(id)
        ? InAppPurchase.instance.buyConsumable(purchaseParam: param)
        : InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restore() async {
    if (available) await InAppPurchase.instance.restorePurchases();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
