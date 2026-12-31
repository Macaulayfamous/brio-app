import 'package:intl/intl.dart';

import '../../../core/localization/app_locale.dart';

/// Money is kept in minor units (centavos / cents), like the server.
String shopMoney(num minor, String currency, {bool showCode = false}) {
  final value = minor / 100;
  final f = NumberFormat.currency(
    locale: 'en_US',
    symbol: currency == 'USD' ? 'US\$' : '\$',
    decimalDigits: value == value.roundToDouble() ? 0 : 2,
  );
  return showCode ? '${f.format(value)} $currency' : f.format(value);
}

String _s(dynamic v) => (v ?? '').toString().trim();
int _i(dynamic v) => v is num ? v.round() : int.tryParse('${v ?? ''}') ?? 0;
int? _iOrNull(dynamic v) => v == null ? null : _i(v);
DateTime? _d(dynamic v) => DateTime.tryParse(_s(v))?.toLocal();
List<String> _strings(dynamic v) => v is List ? v.map(_s).where((e) => e.isNotEmpty).toList() : const [];

class ShopSellerRef {
  const ShopSellerRef({
    required this.userId,
    required this.name,
    required this.pickupLocation,
    required this.pickupInstructions,
  });

  final String userId;
  final String name;
  final String pickupLocation;
  final String pickupInstructions;

  factory ShopSellerRef.fromJson(Map<String, dynamic> j) => ShopSellerRef(
    userId: _s(j['userId']),
    name: _s(j['name']),
    pickupLocation: _s(j['pickupLocation']),
    pickupInstructions: _s(j['pickupInstructions']),
  );
}

/// Seller-only money breakdown for one payment (RF-029).
/// EC-UAT-V1-003: one fee, "BRIMX commission + card fee + VAT" = 10% + MXN $3 per item.
/// Orders made before that keep their old split (commission / processing / VAT).
class ShopBreakdown {
  const ShopBreakdown({
    required this.grossMinor,
    required this.commissionBps,
    required this.commissionMinor,
    required this.processingMinor,
    required this.vatMinor,
    required this.deductionMinor,
    required this.proceedsMinor,
    this.units = 1,
    this.fixedPerUnitMinor = 300,
  });

  final int grossMinor;
  final int commissionBps;
  final int commissionMinor;
  final int processingMinor;
  final int vatMinor;
  final int deductionMinor;
  final int proceedsMinor;
  final int units;
  final int fixedPerUnitMinor;

  /// The combined fee (same as the whole deduction).
  int get feeMinor => deductionMinor;

  /// An order from before the single fee: show its original lines.
  bool get legacySplit => processingMinor > 0 || vatMinor > 0;

  factory ShopBreakdown.fromJson(Map<String, dynamic>? j) {
    final m = j ?? const <String, dynamic>{};
    return ShopBreakdown(
      grossMinor: _i(m['grossMinor']),
      commissionBps: _i(m['commissionBps']),
      commissionMinor: _i(m['commissionMinor']),
      processingMinor: _i(m['processingMinor']),
      vatMinor: _i(m['vatMinor']),
      deductionMinor: _i(m['feeMinor'] ?? m['deductionMinor']),
      proceedsMinor: _i(m['proceedsMinor']),
      units: _i(m['units']) > 0 ? _i(m['units']) : 1,
      fixedPerUnitMinor: m['fixedPerUnitMinor'] == null ? 300 : _i(m['fixedPerUnitMinor']),
    );
  }

  /// Same formula as the server, for the live preview while typing:
  /// 10% of the amount + MXN $3 for each unit (only the 10% for USD).
  factory ShopBreakdown.estimate(int grossMinor, {int units = 1, String currency = 'MXN'}) {
    final qty = units < 1 ? 1 : units;
    final fixedPerUnit = currency == 'MXN' ? 300 : 0;
    final percent = (grossMinor * 1000 / 10000).round();
    final raw = percent + (grossMinor > 0 ? fixedPerUnit * qty : 0);
    final fee = raw > grossMinor ? grossMinor : raw;
    return ShopBreakdown(
      grossMinor: grossMinor,
      commissionBps: 1000,
      commissionMinor: fee,
      processingMinor: 0,
      vatMinor: 0,
      deductionMinor: fee,
      proceedsMinor: grossMinor - fee,
      units: qty,
      fixedPerUnitMinor: fixedPerUnit,
    );
  }
}

/// A running promotion on a product, worked out by the server (RF-059, 061, 062).
class ShopPromo {
  const ShopPromo({
    required this.promoId,
    required this.type,
    required this.title,
    required this.percent,
    required this.regularPriceMinor,
    required this.finalPriceMinor,
    required this.savingsMinor,
    required this.endsAt,
  });

  final String promoId;
  final String type; // DISCOUNT | SPECIAL_OFFER
  final String title;
  final int percent;
  final int regularPriceMinor;
  final int finalPriceMinor;
  final int savingsMinor;
  final DateTime? endsAt;

  bool get isOffer => type == 'SPECIAL_OFFER';

  /// Short label: the offer title, or "−20%".
  String get label => isOffer && title.isNotEmpty ? title : '−$percent%';

  factory ShopPromo.fromJson(Map<String, dynamic> j) => ShopPromo(
    promoId: _s(j['promoId']),
    type: _s(j['type']),
    title: _s(j['title']),
    percent: _i(j['percent']),
    regularPriceMinor: _i(j['regularPriceMinor']),
    finalPriceMinor: _i(j['finalPriceMinor']),
    savingsMinor: _i(j['savingsMinor']),
    endsAt: DateTime.tryParse(_s(j['endsAt']))?.toLocal(),
  );
}

/// A seller's promotion in Seller Hub > Promotions.
class ShopPromotion {
  const ShopPromotion({
    required this.promoId,
    required this.type,
    required this.title,
    required this.percent,
    required this.todayOnly,
    required this.startsAt,
    required this.endsAt,
    required this.productIds,
    required this.active,
    required this.state,
  });

  final String promoId;
  final String type;
  final String title;
  final int percent;
  final bool todayOnly;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final List<String> productIds;
  final bool active;
  final String state; // RUNNING | SCHEDULED | ENDED | OFF

  bool get isOffer => type == 'SPECIAL_OFFER';

  factory ShopPromotion.fromJson(Map<String, dynamic> j) => ShopPromotion(
    promoId: _s(j['promoId']),
    type: _s(j['type']),
    title: _s(j['title']),
    percent: _i(j['percent']),
    todayOnly: j['todayOnly'] == true,
    startsAt: DateTime.tryParse(_s(j['startsAt']))?.toLocal(),
    endsAt: DateTime.tryParse(_s(j['endsAt']))?.toLocal(),
    productIds: _strings(j['productIds']),
    active: j['active'] == true,
    state: _s(j['state']),
  );
}

class ShopProduct {
  const ShopProduct({
    required this.productId,
    required this.title,
    required this.description,
    required this.category,
    required this.priceMinor,
    required this.currency,
    required this.photos,
    required this.available,
    required this.purchasable,
    required this.seller,
    this.status = 'ACTIVE',
    this.visibility = 'PUBLIC',
    this.listed = false,
    this.stock = 0,
    this.reserved = 0,
    this.soldUnits = 0,
    this.unitCostMinor,
    this.perUnit,
    this.photoKeys = const [],
    int? finalPriceMinor,
    this.promo,
    this.bestSeller = false,
  }) : finalPriceMinor = finalPriceMinor ?? priceMinor;

  final String productId;
  final String title;
  final String description;
  final String category;
  final int priceMinor;
  final String currency;
  final List<String> photos;
  final int available;
  final bool purchasable;
  final ShopSellerRef seller;

  // Owner-only fields (empty for buyers).
  final String status;
  final String visibility;
  final bool listed;
  final int stock;
  final int reserved;
  final int soldUnits;
  final int? unitCostMinor;
  final ShopBreakdown? perUnit;
  final List<String> photoKeys;

  /// Price the buyer pays now (after any running promotion).
  final int finalPriceMinor;
  final ShopPromo? promo;
  final bool bestSeller;

  bool get soldOut => available <= 0;
  bool get onPromo => promo != null && finalPriceMinor < priceMinor;
  String get finalPrice => shopMoney(finalPriceMinor, currency);
  bool get isPublic => visibility == 'PUBLIC';
  bool get isHidden => status == 'HIDDEN';
  String get price => shopMoney(priceMinor, currency);
  String? get cover => photos.isEmpty ? null : photos.first;

  factory ShopProduct.fromJson(Map<String, dynamic> j) => ShopProduct(
    productId: _s(j['productId']),
    title: _s(j['title']),
    description: _s(j['description']),
    category: _s(j['category']),
    priceMinor: _i(j['priceMinor']),
    currency: _s(j['currency']).isEmpty ? 'MXN' : _s(j['currency']),
    photos: _strings(j['photos']),
    available: _i(j['available']),
    purchasable: j['purchasable'] == true,
    seller: ShopSellerRef.fromJson(Map<String, dynamic>.from(j['seller'] as Map? ?? const {})),
    status: _s(j['status']).isEmpty ? 'ACTIVE' : _s(j['status']),
    visibility: _s(j['visibility']).isEmpty ? 'PUBLIC' : _s(j['visibility']),
    listed: j['listed'] == true,
    stock: _i(j['stock']),
    reserved: _i(j['reserved']),
    soldUnits: _i(j['soldUnits']),
    unitCostMinor: _iOrNull(j['unitCostMinor']),
    perUnit: j['perUnit'] is Map ? ShopBreakdown.fromJson(Map<String, dynamic>.from(j['perUnit'] as Map)) : null,
    photoKeys: _strings(j['photoKeys']),
    finalPriceMinor: j['finalPriceMinor'] == null ? null : _i(j['finalPriceMinor']),
    promo: j['promo'] is Map ? ShopPromo.fromJson(Map<String, dynamic>.from(j['promo'] as Map)) : null,
    bestSeller: j['bestSeller'] == true,
  );
}

class ShopOrderItem {
  const ShopOrderItem({required this.title, required this.quantity, required this.unitPriceMinor, required this.photo});

  final String title;
  final int quantity;
  final int unitPriceMinor;
  final String photo;

  factory ShopOrderItem.fromJson(Map<String, dynamic> j) => ShopOrderItem(
    title: _s(j['title']),
    quantity: _i(j['quantity']),
    unitPriceMinor: _i(j['unitPriceMinor']),
    photo: _s(j['photo']),
  );
}

/// An order as the buyer sees it (no fees) or as the seller sees it (with breakdown).
class ShopOrder {
  const ShopOrder({
    required this.orderId,
    required this.code,
    required this.status,
    required this.items,
    required this.quantity,
    required this.currency,
    required this.totalMinor,
    required this.createdAt,
    this.sellerName = '',
    this.buyerName = '',
    this.pickupLocation = '',
    this.pickupInstructions = '',
    this.checkoutUrl,
    this.expiresAt,
    this.pickupQr,
    this.paidAt,
    this.deliveredAt,
    this.deliveredBy,
    this.refundedAt,
    this.refundReason,
    this.refundError,
    this.restocked = false,
    this.breakdown,
    this.processingActualMinor,
    this.providerRef,
  });

  final String orderId;
  final String code;
  final String status;
  final List<ShopOrderItem> items;
  final int quantity;
  final String currency;
  final int totalMinor;
  final DateTime? createdAt;
  final String sellerName;
  final String buyerName;
  final String pickupLocation;
  final String pickupInstructions;
  final String? checkoutUrl;
  final DateTime? expiresAt;
  final String? pickupQr;
  final DateTime? paidAt;
  final DateTime? deliveredAt;
  final String? deliveredBy;
  final DateTime? refundedAt;
  final String? refundReason;
  final String? refundError;
  final bool restocked;
  final ShopBreakdown? breakdown;
  final int? processingActualMinor;
  final String? providerRef;

  bool get pendingPayment => status == 'PENDING_PAYMENT';
  bool get paid => status == 'PAID';
  bool get delivered => status == 'DELIVERED';
  bool get refundPending => status == 'REFUND_PENDING';
  bool get refunded => status == 'REFUNDED';
  bool get closed => const ['EXPIRED', 'CANCELLED', 'FAILED'].contains(status);
  bool get canRefund => paid || delivered;
  String get total => shopMoney(totalMinor, currency);
  ShopOrderItem? get first => items.isEmpty ? null : items.first;

  String get statusLabel => switch (status) {
    'PENDING_PAYMENT' => tr('Awaiting payment', 'Pago pendiente'),
    'PAID' => tr('Ready for pickup', 'Listo para recoger'),
    'DELIVERED' => tr('Completed', 'Completado'),
    'REFUND_PENDING' => tr('Refund in progress', 'Reembolso en curso'),
    'REFUNDED' => tr('Refunded', 'Reembolsado'),
    'EXPIRED' => tr('Expired', 'Vencido'),
    'CANCELLED' => tr('Cancelled', 'Cancelado'),
    _ => tr('Not completed', 'No completado'),
  };

  factory ShopOrder.fromJson(Map<String, dynamic> j) {
    final gross = _i(j['grossMinor']);
    return ShopOrder(
      orderId: _s(j['orderId']),
      code: _s(j['code']),
      status: _s(j['status']),
      items: [
        for (final i in (j['items'] as List? ?? const []))
          if (i is Map) ShopOrderItem.fromJson(Map<String, dynamic>.from(i)),
      ],
      quantity: _i(j['quantity']),
      currency: _s(j['currency']).isEmpty ? 'MXN' : _s(j['currency']),
      totalMinor: j['totalMinor'] != null ? _i(j['totalMinor']) : gross,
      createdAt: _d(j['createdAt']),
      sellerName: _s(j['sellerName']),
      buyerName: _s(j['buyerName']),
      pickupLocation: _s(j['pickupLocation']),
      pickupInstructions: _s(j['pickupInstructions']),
      checkoutUrl: _s(j['checkoutUrl']).isEmpty ? null : _s(j['checkoutUrl']),
      expiresAt: _d(j['expiresAt']),
      pickupQr: _s(j['pickupQr']).isEmpty ? null : _s(j['pickupQr']),
      paidAt: _d(j['paidAt']),
      deliveredAt: _d(j['deliveredAt']),
      deliveredBy: _s(j['deliveredBy']).isEmpty ? null : _s(j['deliveredBy']),
      refundedAt: _d(j['refundedAt']),
      refundReason: _s(j['refundReason']).isEmpty ? null : _s(j['refundReason']),
      refundError: _s(j['refundError']).isEmpty ? null : _s(j['refundError']),
      restocked: j['restocked'] == true,
      breakdown: j['commissionMinor'] != null ? ShopBreakdown.fromJson(j) : null,
      processingActualMinor: _iOrNull(j['processingActualMinor']),
      providerRef: _s(j['providerRef']).isEmpty ? null : _s(j['providerRef']),
    );
  }
}

class SalesTotals {
  const SalesTotals({
    required this.currency,
    required this.orders,
    required this.units,
    required this.grossMinor,
    required this.commissionMinor,
    required this.processingMinor,
    required this.vatMinor,
    required this.proceedsMinor,
    required this.refundedMinor,
    required this.toDeliver,
  });

  final String currency;
  final int orders;
  final int units;
  final int grossMinor;
  final int commissionMinor;
  final int processingMinor;
  final int vatMinor;
  final int proceedsMinor;
  final int refundedMinor;
  final int toDeliver;

  factory SalesTotals.fromJson(Map<String, dynamic> j) => SalesTotals(
    currency: _s(j['currency']),
    orders: _i(j['orders']),
    units: _i(j['units']),
    grossMinor: _i(j['grossMinor']),
    commissionMinor: _i(j['commissionMinor']),
    processingMinor: _i(j['processingMinor']),
    vatMinor: _i(j['vatMinor']),
    proceedsMinor: _i(j['proceedsMinor']),
    refundedMinor: _i(j['refundedMinor']),
    toDeliver: _i(j['toDeliver']),
  );
}

class StockMove {
  const StockMove({required this.type, required this.quantity, this.unitCostMinor, required this.note, this.stockAfter, this.orderCode, this.at});

  final String type;
  final int quantity;
  final int? unitCostMinor;
  final String note;
  final int? stockAfter;
  final String? orderCode;
  final DateTime? at;

  String get label => switch (type) {
    'OPENING' => tr('Opening stock', 'Inventario inicial'),
    'PURCHASE' => tr('Restock', 'Reabasto'),
    'ADJUSTMENT' => tr('Adjustment', 'Ajuste'),
    'RETURN' => tr('Return', 'Devolución'),
    'SALE' => tr('Sale', 'Venta'),
    'REFUND_RESTOCK' => tr('Refund back to stock', 'Reembolso a inventario'),
    _ => type,
  };

  factory StockMove.fromJson(Map<String, dynamic> j) => StockMove(
    type: _s(j['type']),
    quantity: _i(j['quantity']),
    unitCostMinor: _iOrNull(j['unitCostMinor']),
    note: _s(j['note']),
    stockAfter: _iOrNull(j['stockAfter']),
    orderCode: _s(j['orderCode']).isEmpty ? null : _s(j['orderCode']),
    at: _d(j['at']),
  );
}

/// Seller set-up: what's done and what's left (licence, shop details, payouts).
class MyShop {
  const MyShop({
    required this.role,
    required this.roleAllowed,
    required this.licensed,
    required this.payoutsReady,
    required this.payoutsStarted,
    required this.pickupReady,
    required this.canSell,
    required this.shopName,
    required this.about,
    required this.pickupLocation,
    required this.pickupInstructions,
    required this.currency,
    required this.note,
    required this.hasShop,
  });

  final String role;
  final bool roleAllowed;
  final bool licensed;
  final bool payoutsReady;
  final bool payoutsStarted;
  final bool pickupReady;
  final bool canSell;
  final String shopName;
  final String about;
  final String pickupLocation;
  final String pickupInstructions;
  final String currency;
  final String note;
  final bool hasShop;

  factory MyShop.fromJson(Map<String, dynamic> j) {
    final state = Map<String, dynamic>.from(j['state'] as Map? ?? const {});
    final shop = j['shop'] is Map ? Map<String, dynamic>.from(j['shop'] as Map) : null;
    final note = Map<String, dynamic>.from(j['note'] as Map? ?? const {});
    return MyShop(
      role: _s(j['role']),
      roleAllowed: state['roleAllowed'] == true,
      licensed: state['licensed'] == true,
      payoutsReady: state['payoutsReady'] == true,
      payoutsStarted: shop?['payoutsStarted'] == true,
      pickupReady: state['pickupReady'] == true,
      canSell: state['canSell'] == true,
      shopName: _s(shop?['shopName']),
      about: _s(shop?['about']),
      pickupLocation: _s(shop?['pickupLocation']),
      pickupInstructions: _s(shop?['pickupInstructions']),
      currency: _s(shop?['currency']).isEmpty ? 'MXN' : _s(shop?['currency']),
      note: tr(_s(note['en']), _s(note['es'])),
      hasShop: shop != null && _s(shop['shopName']).isNotEmpty,
    );
  }
}

/// Seller Reports for one period (RF-090 – RF-098). All money in minor units.
class ShopReport {
  const ShopReport(this.j);
  final Map<String, dynamic> j;

  Map<String, dynamic> get _k => Map<String, dynamic>.from((j['kpis'] as Map?) ?? const {});
  String get period => _s(j['period']);
  String get date => _s(j['date']);
  String get currency => _s(j['currency']).isEmpty ? 'MXN' : _s(j['currency']);
  DateTime? get from => DateTime.tryParse(_s(j['from']));
  DateTime? get to => DateTime.tryParse(_s(j['to']));
  int k(String key) => _i(_k[key]);
  int? kOrNull(String key) => _k[key] == null ? null : _i(_k[key]);
  bool flag(String key) => _k[key] == true;

  List<Map<String, dynamic>> _maps(String key) =>
      ((j[key] as List?) ?? const []).whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
  List<Map<String, dynamic>> get chart => _maps('chart');
  List<Map<String, dynamic>> get products => _maps('products');
  List<Map<String, dynamic>> get movements => _maps('movements');
  List<String> get currencies => _strings(j['currencies']);
}
