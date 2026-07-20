import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BillingService {
  static final BillingService _instance = BillingService._internal();
  factory BillingService() => _instance;
  BillingService._internal();

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  // Product IDs - must match Google Play Console
  static const String _premiumProductId = 'rune_premium_daily';
  static const String _premiumWeeklyId = 'rune_premium_weekly';
  static const String _premiumMonthlyId = 'rune_premium_monthly';

  List<ProductDetails> _products = [];
  List<ProductDetails> get products => _products;

  bool _isAvailable = false;
  bool get isAvailable => _isAvailable;

  bool _isPremium = false;
  bool get isPremium => _isPremium;

  final StreamController<bool> _premiumController = StreamController<bool>.broadcast();
  Stream<bool> get premiumStream => _premiumController.stream;

  Future<void> initialize() async {
    _isAvailable = await _iap.isAvailable();
    if (!_isAvailable) {
      debugPrint('IAP not available');
      return;
    }

    // Load saved premium status
    await _loadPremiumStatus();

    // Listen to purchase updates
    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdate,
      onDone: () => _subscription?.cancel(),
      onError: (error) => debugPrint('Purchase stream error: $error'),
    );

    // Query products
    await _queryProducts();
  }

  Future<void> _queryProducts() async {
    const Set<String> ids = {
      _premiumProductId,
      _premiumWeeklyId,
      _premiumMonthlyId,
    };

    final ProductDetailsResponse response = await _iap.queryProductDetails(ids);
    if (response.notFoundIDs.isNotEmpty) {
      debugPrint('Products not found: ${response.notFoundIDs}');
    }
    _products = response.productDetails;
  }

  Future<void> buyPremium(String productId) async {
    if (!_isAvailable) return;

    final ProductDetails? product = _products.firstWhere(
      (p) => p.id == productId,
      orElse: () => null as ProductDetails,
    );
    if (product == null) {
      debugPrint('Product not found: $productId');
      return;
    }

    final PurchaseParam purchaseParam = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  Future<void> restorePurchases() async {
    if (!_isAvailable) return;
    await _iap.restorePurchases();
  }

  void _onPurchaseUpdate(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _verifyAndDeliver(purchase);
          break;
        case PurchaseStatus.error:
          debugPrint('Purchase error: ${purchase.error?.message}');
          break;
        case PurchaseStatus.pending:
          debugPrint('Purchase pending');
          break;
        case PurchaseStatus.canceled:
          debugPrint('Purchase canceled');
          break;
        default:
          break;
      }

      if (purchase.pendingCompletePurchase) {
        _iap.completePurchase(purchase);
      }
    }
  }

  Future<void> _verifyAndDeliver(PurchaseDetails purchase) async {
    // For non-consumables, deliver premium
    if (purchase.productID == _premiumProductId ||
        purchase.productID == _premiumWeeklyId ||
        purchase.productID == _premiumMonthlyId) {
      await _setPremium(true);
    }
  }

  Future<void> _setPremium(bool value) async {
    _isPremium = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_premium', value);
    _premiumController.add(value);
  }

  Future<void> _loadPremiumStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _isPremium = prefs.getBool('is_premium') ?? false;
  }

  void dispose() {
    _subscription?.cancel();
    _premiumController.close();
  }
}
