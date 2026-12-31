import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/api_endpoints.dart';
import '../../../core/localization/app_locale.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/session_service.dart';
import '../../../core/services/viewer.dart';
import '../models/shop_models.dart';

/// BRIO Shop API. Keeps the last answer of every list in memory so screens
/// open instantly with what's already known and refresh quietly.
class ShopService {
  ShopService._();
  static final ShopService _instance = ShopService._();
  String _owner = '';

  /// Cached data belongs to one signed-in person; a different account starts empty.
  static ShopService get instance {
    if (_instance._owner != Viewer.userId) {
      _instance.clear();
      _instance._owner = Viewer.userId;
    }
    return _instance;
  }

  final ApiClient _api = ApiClient();
  String get _base => '${ApiEndpoints.baseUrl}/shop';

  // Last known data (null = never loaded in this app session).
  final ValueNotifier<List<ShopProduct>?> feed = ValueNotifier(null);
  final ValueNotifier<List<ShopOrder>?> purchases = ValueNotifier(null);
  final ValueNotifier<MyShop?> myShop = ValueNotifier(null);
  final ValueNotifier<List<ShopProduct>?> myProducts = ValueNotifier(null);
  final ValueNotifier<List<ShopOrder>?> sales = ValueNotifier(null);
  final ValueNotifier<List<SalesTotals>> totals = ValueNotifier(const []);

  Future<String> _token() async {
    final t = await SessionService.getIdToken();
    if (t == null || t.trim().isEmpty) {
      throw ApiException(message: tr('Your session has expired. Please sign in again.', 'Tu sesión expiró. Inicia sesión de nuevo.'), statusCode: 401);
    }
    return t.trim();
  }

  Future<Map<String, dynamic>> _get(String path) async => _api.get('$_base$path', accessToken: await _token());
  Future<Map<String, dynamic>> _post(String path, [Map<String, dynamic>? body]) async =>
      _api.post('$_base$path', accessToken: await _token(), body: body);
  Future<Map<String, dynamic>> _put(String path, Map<String, dynamic> body) async =>
      _api.put('$_base$path', accessToken: await _token(), body: body);

  List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
      [for (final e in (v as List? ?? const [])) if (e is Map) f(Map<String, dynamic>.from(e))];

  // ---------------------------------------------------------------------------
  // Buyer
  // ---------------------------------------------------------------------------

  /// RF-059: [filter] is all | discounts | offers | best. Prices are in minor units.
  Future<List<ShopProduct>> loadFeed({
    String query = '',
    String filter = 'all',
    String category = '',
    int? minPriceMinor,
    int? maxPriceMinor,
  }) async {
    final q = query.trim();
    final params = <String, String>{
      if (q.isNotEmpty) 'q': q,
      if (filter != 'all') 'filter': filter,
      if (category.isNotEmpty) 'category': category,
      if (minPriceMinor != null && minPriceMinor > 0) 'minPrice': '$minPriceMinor',
      if (maxPriceMinor != null && maxPriceMinor > 0) 'maxPrice': '$maxPriceMinor',
    };
    final path = params.isEmpty ? '/feed' : '/feed?${Uri(queryParameters: params).query}';
    final list = _list((await _get(path))['products'], ShopProduct.fromJson);
    if (params.isEmpty) feed.value = list;
    return list;
  }

  Future<ShopProduct> product(String productId) async {
    final r = await _get('/products/$productId');
    return ShopProduct.fromJson(Map<String, dynamic>.from(r['product'] as Map));
  }

  /// [expectedUnitPriceMinor]: the price the buyer saw; the server refuses with
  /// PRICE_CHANGED if a promotion started or ended since (RF-066).
  Future<ShopOrder> checkout({
    required String productId,
    required int quantity,
    required String idempotencyKey,
    int? expectedUnitPriceMinor,
  }) async {
    final r = await _post('/checkout', {
      'productId': productId,
      'quantity': quantity,
      'idempotencyKey': idempotencyKey,
      'expectedUnitPriceMinor': ?expectedUnitPriceMinor,
    });
    return ShopOrder.fromJson(Map<String, dynamic>.from(r['order'] as Map));
  }

  Future<ShopOrder> order(String orderId) async {
    final r = await _get('/orders/$orderId');
    final o = ShopOrder.fromJson(Map<String, dynamic>.from(r['order'] as Map));
    _replace(purchases, o);
    _replace(sales, o);
    return o;
  }

  Future<ShopOrder> cancel(String orderId) async {
    final r = await _post('/orders/$orderId/cancel');
    return ShopOrder.fromJson(Map<String, dynamic>.from(r['order'] as Map));
  }

  Future<List<ShopOrder>> loadPurchases() async {
    final r = await _get('/orders');
    return purchases.value = _list(r['orders'], ShopOrder.fromJson);
  }

  // ---------------------------------------------------------------------------
  // Seller
  // ---------------------------------------------------------------------------

  Future<MyShop> loadMyShop() async => myShop.value = MyShop.fromJson(await _get('/me'));

  Future<MyShop> saveShop(Map<String, dynamic> body) async => myShop.value = MyShop.fromJson(await _put('/me', body));

  Future<String> payoutsLink() async => (await _post('/me/payouts'))['url'].toString();

  Future<List<ShopProduct>> loadMyProducts() async {
    final r = await _get('/me/products');
    return myProducts.value = _list(r['products'], ShopProduct.fromJson);
  }

  Future<ShopProduct> saveProduct({String? productId, required Map<String, dynamic> body}) async {
    final r = productId == null ? await _post('/me/products', body) : await _put('/me/products/$productId', body);
    final p = ShopProduct.fromJson(Map<String, dynamic>.from(r['product'] as Map));
    final list = [...?myProducts.value]..removeWhere((e) => e.productId == p.productId);
    myProducts.value = [p, ...list];
    return p;
  }

  Future<ShopProduct> changeStock(String productId, Map<String, dynamic> body) async {
    final r = await _post('/me/products/$productId/stock', body);
    final p = ShopProduct.fromJson(Map<String, dynamic>.from(r['product'] as Map));
    myProducts.value = [for (final e in myProducts.value ?? const <ShopProduct>[]) e.productId == p.productId ? p : e];
    return p;
  }

  Future<List<StockMove>> stockHistory(String productId) async =>
      _list((await _get('/me/products/$productId/stock'))['moves'], StockMove.fromJson);

  /// Uploads one photo straight to storage; returns its key for the product.
  Future<String> uploadPhoto(Uint8List bytes, String contentType) async {
    final r = await _post('/me/photo-url', {'contentType': contentType});
    final res = await http.put(Uri.parse(r['uploadUrl'].toString()), headers: {'Content-Type': contentType}, body: bytes);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(message: tr('The photo could not be uploaded. Please try again.', 'No se pudo subir la foto. Inténtalo de nuevo.'));
    }
    return r['key'].toString();
  }

  Future<List<ShopOrder>> loadSales() async {
    final r = await _get('/me/sales');
    totals.value = _list(r['totals'], SalesTotals.fromJson);
    return sales.value = _list(r['sales'], ShopOrder.fromJson);
  }

  Future<ShopOrder> refund(String orderId, {required String reason, required bool returned}) async {
    final r = await _post('/me/sales/$orderId/refund', {'reason': reason, 'returned': returned});
    final o = ShopOrder.fromJson(Map<String, dynamic>.from(r['order'] as Map));
    _replace(sales, o);
    return o;
  }

  // RF-060 – RF-062: promotions.
  final ValueNotifier<List<ShopPromotion>?> promotions = ValueNotifier(null);

  Future<List<ShopPromotion>> loadPromotions() async =>
      promotions.value = _list((await _get('/me/promotions'))['promotions'], ShopPromotion.fromJson);

  Future<ShopPromotion> savePromotion({String? promoId, required Map<String, dynamic> body}) async {
    final r = promoId == null ? await _post('/me/promotions', body) : await _put('/me/promotions/$promoId', body);
    final saved = ShopPromotion.fromJson(Map<String, dynamic>.from(r['promotion'] as Map));
    _putPromo(saved);
    return saved;
  }

  Future<ShopPromotion> setPromotionActive(String promoId, bool active) async {
    final r = await _post('/me/promotions/$promoId/active', {'active': active});
    final saved = ShopPromotion.fromJson(Map<String, dynamic>.from(r['promotion'] as Map));
    _putPromo(saved);
    return saved;
  }

  void _putPromo(ShopPromotion p) {
    final list = [...?promotions.value];
    final i = list.indexWhere((x) => x.promoId == p.promoId);
    if (i >= 0) {
      list[i] = p;
    } else {
      list.insert(0, p);
    }
    promotions.value = list;
    feed.value = null; // prices may have changed
  }

  Future<ShopOrder> scan(String code) async {
    final r = await _post('/scan', {'code': code});
    final o = ShopOrder.fromJson(Map<String, dynamic>.from(r['order'] as Map));
    _replace(sales, o);
    return o;
  }

  void _replace(ValueNotifier<List<ShopOrder>?> list, ShopOrder o) {
    final current = list.value;
    if (current == null || !current.any((e) => e.orderId == o.orderId)) return;
    list.value = [for (final e in current) e.orderId == o.orderId ? o : e];
  }

  /// Sign-out: forget everything.
  void clear() {
    feed.value = null;
    purchases.value = null;
    myShop.value = null;
    myProducts.value = null;
    sales.value = null;
    totals.value = const [];
    promotions.value = null;
  }
}

/// Server messages come in English and Spanish; show the one that fits.
String shopErrorText(Object error) {
  if (error is ApiException) {
    final es = error.responseBody?['messageEs'];
    if (AppLocaleController.instance.isSpanish && es is String && es.trim().isNotEmpty) return es;
    return error.message;
  }
  return tr('Something went wrong. Please try again.', 'Algo salió mal. Inténtalo de nuevo.');
}
