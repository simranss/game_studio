import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'config.dart';
import 'platform.dart';
import 'progress_repository.dart';

class PremiumService extends ChangeNotifier {
  final GameConfig config;
  final ProgressRepository repo;

  PremiumService(this.config, this.repo);

  bool _isPremium = false;
  bool get isPremium => _isPremium;

  ProductDetails? product;
  String? lastError;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  InAppPurchase get _iap => InAppPurchase.instance;

  Future<void> init() async {
    // 1. Show the cached answer immediately so there is no ad flicker.
    _isPremium = await repo.getValue('premium') == 'true';
    notifyListeners();
    if (!Capabilities.inAppPurchases) return;

    // 2. Listen BEFORE anything else: purchases can arrive at any time,
    //    e.g. a pending purchase that completes days later.
    _sub = _iap.purchaseStream.listen(
      _onPurchases,
      onError: (Object e) {
        lastError = e.toString();
        notifyListeners();
      },
    );

    if (!await _iap.isAvailable()) return;
    final resp = await _iap.queryProductDetails({config.premiumProductId});
    product = resp.productDetails.firstOrNull;
    notifyListeners();

    // 3. Re-check ownership on every launch (handles reinstall, refunds
    //    are handled server-side — see Chapter 10).
    await _iap.restorePurchases();
  }

  Future<void> buy() async {
    final p = product;
    if (p == null) {
      lastError = 'Store not available right now.';
      notifyListeners();
      return;
    }
    await _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: p),
    );
  }

  Future<void> restore() => _iap.restorePurchases();

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.productID != config.premiumProductId) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (await _verify(p)) await _grant();
        case PurchaseStatus.error:
          lastError = p.error?.message;
        case PurchaseStatus.pending:
        case PurchaseStatus.canceled:
          break;
      }
      // Google refunds purchases that are not acknowledged within 3 days.
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
    }
    notifyListeners();
  }

  /// For a hobby app, trusting the store client is acceptable. For real
  /// money, send p.verificationData.serverVerificationData to your backend
  /// and verify with the Google Play Developer API.
  Future<bool> _verify(PurchaseDetails p) async => true;

  Future<void> _grant() async {
    _isPremium = true;
    await repo.setValue('premium', 'true');
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
