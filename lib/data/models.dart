import 'package:flutter/material.dart';

// ─── Catalog ──────────────────────────────────────────────────────────────

class Category {
  final int id;
  final String name;
  final String slug;
  final IconData icon;
  final Color color;
  final int? parentId;
  String image;
  int productCount;
  final List<Category> children = [];

  Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.icon,
    required this.color,
    this.parentId,
    this.image = '',
    this.productCount = 0,
  });
}

class Brand {
  final int id;
  final String name;
  final Color color;
  int productCount;
  Brand({required this.id, required this.name, required this.color, this.productCount = 0});
  String get initials => name.split(' ').take(2).map((w) => w.isEmpty ? '' : w[0]).join().toUpperCase();
}

class Vendor {
  final int id;
  final String name;
  final String slug;
  final String tagline;
  final String description;
  final Color color;
  final String location;
  final DateTime joined;
  final bool verified;
  final int followers;
  final int responseRate;
  final String shipsIn;
  String banner;
  double rating;
  int reviewCount;
  int productCount;

  Vendor({
    required this.id,
    required this.name,
    required this.slug,
    required this.tagline,
    required this.description,
    required this.color,
    required this.location,
    required this.joined,
    this.verified = true,
    this.followers = 0,
    this.responseRate = 95,
    this.shipsIn = '1-2 days',
    this.banner = '',
    this.rating = 0,
    this.reviewCount = 0,
    this.productCount = 0,
  });

  String get initials => name.split(' ').take(2).map((w) => w[0]).join().toUpperCase();
}

class OptionValue {
  final String label;
  final Color? color;
  final double priceDelta;
  const OptionValue(this.label, {this.color, this.priceDelta = 0});
}

class ProductOption {
  final String name;
  final List<OptionValue> values;
  const ProductOption(this.name, this.values);
}

class WholesaleTier {
  final int minQty;
  final double discountPercent;
  const WholesaleTier(this.minQty, this.discountPercent);
}

class FlashDeal {
  final int flashSaleId;
  final double discountPercent;
  final DateTime endsAt;
  final int totalStock;
  final int sold;
  const FlashDeal({
    required this.flashSaleId,
    required this.discountPercent,
    required this.endsAt,
    required this.totalStock,
    required this.sold,
  });
  bool get active => endsAt.isAfter(DateTime.now());
}

class Product {
  final int id;
  final String name;
  final String description;
  final int categoryId; // top level
  final int subCategoryId;
  final int? brandId;
  final int vendorId;
  final double price;
  final double discountPercent;
  final int stock;
  final List<String> tags;
  final List<String> images;
  final String thumbnail;
  final String sku;
  final Map<String, String> specs;
  final String warranty;
  final String shippingInfo;
  final String returnPolicy;
  final int minOrderQty;
  final List<ProductOption> options;
  final List<WholesaleTier> wholesale;
  final int sold;
  final DateTime createdAt;
  final bool freeShipping;
  final List<Review> reviews;
  FlashDeal? flash;
  double rating;

  Product({
    required this.id,
    required this.name,
    required this.description,
    required this.categoryId,
    required this.subCategoryId,
    required this.brandId,
    required this.vendorId,
    required this.price,
    required this.discountPercent,
    required this.stock,
    required this.tags,
    required this.images,
    required this.thumbnail,
    required this.sku,
    required this.specs,
    required this.warranty,
    required this.shippingInfo,
    required this.returnPolicy,
    required this.minOrderQty,
    required this.options,
    required this.wholesale,
    required this.sold,
    required this.createdAt,
    required this.freeShipping,
    required this.reviews,
    required this.rating,
    this.flash,
  });

  bool get inStock => stock > 0;
  bool get lowStock => stock > 0 && stock <= 10;
  bool get isNew => DateTime.now().difference(createdAt).inDays <= 30;
  bool get onFlashSale => flash != null && flash!.active;

  /// Total discount currently applied (flash sale overrides regular discount).
  double get activeDiscount => onFlashSale ? flash!.discountPercent : discountPercent;
  bool get hasDiscount => activeDiscount > 0;

  /// Unit price after discounts, option surcharges and wholesale tiers.
  double unitPrice({Map<String, String> options = const {}, int qty = 1}) {
    var base = price;
    for (final o in this.options) {
      final sel = options[o.name];
      if (sel == null) continue;
      for (final v in o.values) {
        if (v.label == sel) base += v.priceDelta;
      }
    }
    var p = base * (1 - activeDiscount / 100);
    WholesaleTier? tier;
    for (final t in wholesale) {
      if (qty >= t.minQty) tier = t;
    }
    if (tier != null) p *= 1 - tier.discountPercent / 100;
    return p;
  }

  double get salePrice => unitPrice();

  double originalPrice({Map<String, String> options = const {}}) {
    var base = price;
    for (final o in this.options) {
      final sel = options[o.name];
      for (final v in o.values) {
        if (v.label == sel) base += v.priceDelta;
      }
    }
    return base;
  }

  Map<String, String> get defaultOptions => {for (final o in options) o.name: o.values.first.label};
}

class Review {
  final int id;
  final String userName;
  final double rating;
  final String comment;
  final DateTime date;
  final List<String> images;
  final String? vendorReply;
  final bool verifiedPurchase;
  const Review({
    required this.id,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.date,
    this.images = const [],
    this.vendorReply,
    this.verifiedPurchase = true,
  });
}

class FlashSale {
  final int id;
  final String title;
  final String subtitle;
  final DateTime startsAt;
  final DateTime endsAt;
  final List<int> productIds;
  final Gradient gradient;
  const FlashSale({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.startsAt,
    required this.endsAt,
    required this.productIds,
    required this.gradient,
  });
  bool get active => DateTime.now().isAfter(startsAt) && DateTime.now().isBefore(endsAt);
  bool get upcoming => DateTime.now().isBefore(startsAt);
}

enum BannerAction { category, flashSale, vendor, search, brand }

class PromoBanner {
  final String title;
  final String subtitle;
  final String cta;
  final String image;
  final Gradient gradient;
  final BannerAction action;
  final String value;
  const PromoBanner({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.image,
    required this.gradient,
    required this.action,
    required this.value,
  });
}

class BlogPost {
  final int id;
  final String title;
  final String category;
  final String image;
  final String excerpt;
  final String content;
  final String author;
  final DateTime date;
  final int readMinutes;
  const BlogPost({
    required this.id,
    required this.title,
    required this.category,
    required this.image,
    required this.excerpt,
    required this.content,
    required this.author,
    required this.date,
    required this.readMinutes,
  });
}

// ─── Commerce ─────────────────────────────────────────────────────────────

enum CouponType { percent, fixed, freeShipping }

class Coupon {
  final String code;
  final String title;
  final CouponType type;
  final double value;
  final double minSpend;
  final double? maxDiscount;
  final DateTime expiresAt;
  final int? vendorId;
  const Coupon({
    required this.code,
    required this.title,
    required this.type,
    required this.value,
    required this.minSpend,
    required this.expiresAt,
    this.maxDiscount,
    this.vendorId,
  });
}

class CartItem {
  final Product product;
  int qty;
  final Map<String, String> options;
  bool selected;
  CartItem({required this.product, required this.qty, required this.options, this.selected = true});

  String get key => '${product.id}|${(options.entries.toList()..sort((a, b) => a.key.compareTo(b.key))).map((e) => '${e.key}:${e.value}').join(',')}';
  double get unitPrice => product.unitPrice(options: options, qty: qty);
  double get total => unitPrice * qty;
  String get optionsLabel => options.values.join(' · ');

  Map<String, dynamic> toJson() => {'id': product.id, 'qty': qty, 'options': options, 'selected': selected};
}

class Address {
  final String id;
  final String label;
  final String name;
  final String phone;
  final String line1;
  final String area;
  final String city;
  final String zip;
  final String country;
  final bool isDefault;
  const Address({
    required this.id,
    required this.label,
    required this.name,
    required this.phone,
    required this.line1,
    required this.area,
    required this.city,
    required this.zip,
    required this.country,
    this.isDefault = false,
  });

  String get full => [line1, area, '$city $zip'.trim(), country].where((s) => s.isNotEmpty).join(', ');

  Address copyWith({bool? isDefault}) => Address(
        id: id,
        label: label,
        name: name,
        phone: phone,
        line1: line1,
        area: area,
        city: city,
        zip: zip,
        country: country,
        isDefault: isDefault ?? this.isDefault,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'label': label, 'name': name, 'phone': phone, 'line1': line1,
        'area': area, 'city': city, 'zip': zip, 'country': country, 'isDefault': isDefault,
      };
  factory Address.fromJson(Map<String, dynamic> j) => Address(
        id: j['id'], label: j['label'], name: j['name'], phone: j['phone'], line1: j['line1'],
        area: j['area'], city: j['city'], zip: j['zip'], country: j['country'], isDefault: j['isDefault'] ?? false,
      );
}

class ShippingMethod {
  final String id;
  final String name;
  final String eta;
  final double fee;
  final IconData icon;
  const ShippingMethod(this.id, this.name, this.eta, this.fee, this.icon);

  static const all = [
    ShippingMethod('standard', 'Standard Delivery', '3-5 business days', 4.99, Icons.local_shipping_outlined),
    ShippingMethod('express', 'Express Delivery', '1-2 business days', 12.99, Icons.bolt_outlined),
    ShippingMethod('pickup', 'Store Pickup', 'Ready in 24 hours', 0, Icons.storefront_outlined),
  ];
}

class PaymentMethod {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  const PaymentMethod(this.id, this.name, this.description, this.icon, this.color);

  bool get isCod => id == 'cod';

  static const all = [
    PaymentMethod('cod', 'Cash on Delivery', 'Pay when you receive the order', Icons.payments_outlined, Color(0xFF12B76A)),
    PaymentMethod('card', 'Credit / Debit Card', 'Visa, Mastercard, Amex', Icons.credit_card, Color(0xFF2E90FA)),
    PaymentMethod('bkash', 'bKash', 'Pay with your bKash wallet', Icons.account_balance_wallet_outlined, Color(0xFFE2136E)),
    PaymentMethod('nagad', 'Nagad', 'Pay with your Nagad wallet', Icons.account_balance_wallet_outlined, Color(0xFFF7941D)),
    PaymentMethod('paypal', 'PayPal', 'Fast and secure checkout', Icons.paypal_outlined, Color(0xFF003087)),
    PaymentMethod('stripe', 'Stripe', 'Apple Pay, Google Pay & cards', Icons.wallet_outlined, Color(0xFF635BFF)),
  ];
}

/// Mirrors `Order::ORDER_STATUS_*` constants on the backend.
enum OrderStatus {
  pending('Pending', Icons.schedule, Color(0xFFF79009)),
  confirmed('Confirm', Icons.task_alt, Color(0xFF2E90FA)),
  readyToShip('Ready To Ship', Icons.inventory_2_outlined, Color(0xFF7A5AF8)),
  shipped('Shipped', Icons.local_shipping_outlined, Color(0xFF0BA5EC)),
  delivered('Delivered', Icons.check_circle_outline, Color(0xFF12B76A)),
  cancelled('Cancelled', Icons.cancel_outlined, Color(0xFFF04438)),
  returned('Returned', Icons.assignment_return_outlined, Color(0xFF667085));

  final String label;
  final IconData icon;
  final Color color;
  const OrderStatus(this.label, this.icon, this.color);

  static const flow = [pending, confirmed, readyToShip, shipped, delivered];
  bool get isTerminal => this == cancelled || this == returned;
}

class OrderItem {
  final int productId;
  final String name;
  final String image;
  final double price;
  final int qty;
  final Map<String, String> options;
  final int vendorId;
  bool reviewed;
  bool refundRequested;
  OrderItem({
    required this.productId,
    required this.name,
    required this.image,
    required this.price,
    required this.qty,
    required this.options,
    required this.vendorId,
    this.reviewed = false,
    this.refundRequested = false,
  });
  double get total => price * qty;
}

class OrderHistory {
  final OrderStatus status;
  final DateTime date;
  final String note;
  const OrderHistory(this.status, this.date, this.note);
}

class Order {
  final String code;
  final DateTime date;
  OrderStatus status;
  final List<OrderItem> items;
  final Address address;
  final PaymentMethod payment;
  bool paid;
  final ShippingMethod shippingMethod;
  final double subtotal;
  final double shipping;
  final double discount;
  final double tax;
  final String? couponCode;
  final String note;
  final String? trackingNumber;
  final List<OrderHistory> history;

  Order({
    required this.code,
    required this.date,
    required this.status,
    required this.items,
    required this.address,
    required this.payment,
    required this.paid,
    required this.shippingMethod,
    required this.subtotal,
    required this.shipping,
    required this.discount,
    required this.tax,
    required this.history,
    this.couponCode,
    this.note = '',
    this.trackingNumber,
  });

  double get total => subtotal + shipping + tax - discount;
  int get itemCount => items.fold(0, (s, i) => s + i.qty);
  bool get canCancel => status == OrderStatus.pending || status == OrderStatus.confirmed;
  bool get canRefund => status == OrderStatus.delivered && items.any((i) => !i.refundRequested);
  bool get canReview => status == OrderStatus.delivered && items.any((i) => !i.reviewed);
}

/// Mirrors `Refund::REFUND_STATUS_*`.
enum RefundStatus {
  pending('Pending', Color(0xFFF79009)),
  processing('Processing', Color(0xFF2E90FA)),
  rejected('Rejected', Color(0xFFF04438)),
  complete('Complete', Color(0xFF12B76A));

  final String label;
  final Color color;
  const RefundStatus(this.label, this.color);
}

class RefundRequest {
  final String id;
  final String orderCode;
  final List<OrderItem> items;
  final String reason;
  final String details;
  final double amount;
  final DateTime date;
  final RefundStatus status;
  final int photoCount;
  const RefundRequest({
    required this.id,
    required this.orderCode,
    required this.items,
    required this.reason,
    required this.details,
    required this.amount,
    required this.date,
    required this.status,
    this.photoCount = 0,
  });
}

// ─── Account ──────────────────────────────────────────────────────────────

class User {
  final int id;
  final String name;
  final String email;
  final String phone;
  final String? gender;
  final DateTime? birthday;
  const User({required this.id, required this.name, required this.email, required this.phone, this.gender, this.birthday});

  String get initials => name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0]).join().toUpperCase();
  String get firstName => name.trim().split(' ').first;

  User copyWith({String? name, String? email, String? phone, String? gender, DateTime? birthday}) => User(
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        gender: gender ?? this.gender,
        birthday: birthday ?? this.birthday,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'email': email, 'phone': phone, 'gender': gender,
        'birthday': birthday?.toIso8601String(),
      };
  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'], name: j['name'], email: j['email'], phone: j['phone'] ?? '', gender: j['gender'],
        birthday: j['birthday'] == null ? null : DateTime.tryParse(j['birthday']),
      );
}

enum NotificationType { order, promo, system, message }

class AppNotification {
  final int id;
  final String title;
  final String body;
  final DateTime date;
  final NotificationType type;
  bool read;
  AppNotification({required this.id, required this.title, required this.body, required this.date, required this.type, this.read = false});
}

enum TicketStatus { open, answered, closed }

class TicketMessage {
  final bool fromStaff;
  final String author;
  final String text;
  final DateTime date;
  const TicketMessage({required this.fromStaff, required this.author, required this.text, required this.date});
}

class SupportTicket {
  final String id;
  final String subject;
  final String category;
  final String priority;
  final String? orderCode;
  final DateTime createdAt;
  TicketStatus status;
  final List<TicketMessage> messages;
  SupportTicket({
    required this.id,
    required this.subject,
    required this.category,
    required this.priority,
    required this.createdAt,
    required this.status,
    required this.messages,
    this.orderCode,
  });
}

class ChatMessage {
  final bool fromMe;
  final String text;
  final DateTime date;
  final int? productId;
  const ChatMessage({required this.fromMe, required this.text, required this.date, this.productId});
}

class Conversation {
  final String id;
  final int vendorId;
  final List<ChatMessage> messages;
  int unread;
  Conversation({required this.id, required this.vendorId, required this.messages, this.unread = 0});
  ChatMessage? get last => messages.isEmpty ? null : messages.last;
}
