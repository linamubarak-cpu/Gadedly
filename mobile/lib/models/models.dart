import 'package:cloud_firestore/cloud_firestore.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
DateTime _t(dynamic v) => v is Timestamp ? v.toDate() : DateTime.now();

/// A product is either a fabric (sold per meter) or a furniture piece (sold per piece).
class Product {
  final String id, kind, name, category, storeId, image, description;
  final double price, rating;
  final int reviews;
  // fabric fields
  final String type, palette, color, composition, use;
  final int width, weight, rubs;
  final double stock;
  // furniture fields
  final String shape, fabricId;
  final double meters, labor;
  final int days;

  const Product({
    required this.id, required this.kind, required this.name, required this.category, required this.storeId, required this.image,
    required this.description, required this.price, this.rating = 4.7, this.reviews = 0, this.type = '', this.palette = '', this.color = '',
    this.composition = '', this.use = '', this.width = 140, this.weight = 0, this.rubs = 0, this.stock = 0, this.shape = '', this.fabricId = '',
    this.meters = 0, this.labor = 0, this.days = 0,
  });

  bool get isFabric => kind == 'fabric';
  String get unit => isFabric ? 'm' : 'piece';
  double get step => isFabric ? 0.5 : 1;
  List<String> get paletteList => palette.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  /// Groups used by the store catalogue chips (All / Upholstery / Curtains / Cushions / Furniture).
  bool inGroup(String group) {
    if (group == 'All') return true;
    if (group == 'Furniture') return !isFabric;
    return isFabric && use.toLowerCase().contains(group.toLowerCase());
  }

  factory Product.fromMap(String id, Map<String, dynamic> m) => Product(
        id: id, kind: m['kind'] ?? 'fabric', name: m['name'] ?? '', category: m['category'] ?? '', storeId: m['storeId'] ?? '',
        image: m['image'] ?? '', description: m['description'] ?? '', price: _d(m['price']), rating: m['rating'] == null ? 4.7 : _d(m['rating']),
        reviews: _i(m['reviews']), type: m['type'] ?? '', palette: m['palette'] ?? '', color: m['color'] ?? '', composition: m['composition'] ?? '',
        use: m['use'] ?? '', width: _i(m['width']), weight: _i(m['weight']), rubs: _i(m['rubs']), stock: _d(m['stock']), shape: m['shape'] ?? '',
        fabricId: m['fabricId'] ?? '', meters: _d(m['meters']), labor: _d(m['labor']), days: _i(m['days']),
      );

  Map<String, dynamic> toMap() => {
        'kind': kind, 'name': name, 'nameLower': name.toLowerCase(), 'category': category, 'storeId': storeId, 'image': image,
        'description': description, 'price': price, 'rating': rating, 'reviews': reviews, 'type': type, 'palette': palette, 'color': color,
        'composition': composition, 'use': use, 'width': width, 'weight': weight, 'rubs': rubs, 'stock': stock, 'shape': shape,
        'fabricId': fabricId, 'meters': meters, 'labor': labor, 'days': days,
      };
}

class Shop {
  final String id, name, tagline, subtitle, area, address, phone, hours, logo, about, offer;
  final int since, reviews;
  final double rating;
  final bool verified, freeDelivery;
  const Shop({required this.id, required this.name, required this.tagline, required this.subtitle, required this.area, required this.address,
      required this.phone, required this.hours, required this.logo, required this.about, required this.offer, required this.since,
      required this.reviews, required this.rating, required this.verified, required this.freeDelivery});
  factory Shop.fromMap(String id, Map<String, dynamic> m) => Shop(
        id: id, name: m['name'] ?? '', tagline: m['tagline'] ?? '', subtitle: m['subtitle'] ?? m['tagline'] ?? '', area: m['area'] ?? '',
        address: m['address'] ?? '', phone: m['phone'] ?? '', hours: m['hours'] ?? '', logo: m['logo'] ?? '', about: m['about'] ?? '',
        offer: m['offer'] ?? '', since: _i(m['since']), reviews: _i(m['reviews']), rating: _d(m['rating']), verified: m['verified'] == true,
        freeDelivery: m['freeDelivery'] == true,
      );
}

/// A craftsman / staff member working at one of the stores.
class Person {
  final String id, storeId, name, role, photo, quote, duration;
  final int years, jobs, priceFrom, priceTo;
  final double rating;
  final List<String> skills;
  const Person({required this.id, required this.storeId, required this.name, required this.role, required this.photo, required this.quote,
      required this.duration, required this.years, required this.jobs, required this.priceFrom, required this.priceTo, required this.rating, required this.skills});
  factory Person.fromMap(String id, Map<String, dynamic> m) => Person(
        id: id, storeId: m['storeId'] ?? '', name: m['name'] ?? '', role: m['role'] ?? '', photo: m['photo'] ?? '', quote: m['quote'] ?? '',
        duration: m['duration'] ?? '2-4', years: _i(m['years']), jobs: _i(m['jobs']), priceFrom: _i(m['priceFrom']), priceTo: _i(m['priceTo']),
        rating: _d(m['rating']), skills: List<String>.from(m['skills'] ?? const []),
      );
}

class Designer {
  final String id, name, title, bio, color;
  final List<String> styles;
  final double rating;
  final int reviews, price, years;
  const Designer({required this.id, required this.name, required this.title, required this.bio, required this.color, required this.styles,
      required this.rating, required this.reviews, required this.price, required this.years});
  factory Designer.fromMap(String id, Map<String, dynamic> m) => Designer(
        id: id, name: m['name'] ?? '', title: m['title'] ?? '', bio: m['bio'] ?? '', color: m['color'] ?? '#2C6B56',
        styles: List<String>.from(m['styles'] ?? const []), rating: _d(m['rating']), reviews: _i(m['reviews']), price: _i(m['price']), years: _i(m['years']),
      );
}

class CartItem {
  final String productId, name, image, kind, storeId;
  final double price, qty;
  const CartItem({required this.productId, required this.name, required this.image, required this.kind, required this.storeId, required this.price, required this.qty});
  double get total => price * qty;
  bool get isFabric => kind == 'fabric';
  factory CartItem.fromMap(Map<String, dynamic> m) => CartItem(
        productId: m['productId'] ?? '', name: m['name'] ?? '', image: m['image'] ?? '', kind: m['kind'] ?? 'fabric', storeId: m['storeId'] ?? '',
        price: _d(m['price']), qty: _d(m['qty']),
      );
  Map<String, dynamic> toMap() => {'productId': productId, 'name': name, 'image': image, 'kind': kind, 'storeId': storeId, 'price': price, 'qty': qty};
  CartItem copyWith({double? qty}) => CartItem(productId: productId, name: name, image: image, kind: kind, storeId: storeId, price: price, qty: qty ?? this.qty);
}

/// Order lifecycle. Each step says who moves it forward.
class OrderStatus {
  static const steps = ['Order Placed', 'Order Confirmed', 'Fabric Picked Up', 'Craftsman Started Work', 'In Progress', 'Ready for Delivery', 'Delivered'];
  static const last = 6;
  /// Who advances the order FROM this status: 'store' or 'craftsman'.
  static String actorFor(int status) => status <= 1 ? 'store' : 'craftsman';
  static String nextAction(int status) => switch (status) {
        0 => 'Confirm order',
        1 => 'Hand fabric to craftsman',
        2 => 'Start work',
        3 => 'Mark in progress',
        4 => 'Ready for delivery',
        5 => 'Mark delivered',
        _ => '',
      };
}

/// A message on an order or booking thread.
class ChatMessage {
  final String from; // 'customer' or 'provider'
  final String name, text;
  final DateTime at;
  const ChatMessage({required this.from, required this.name, required this.text, required this.at});
  factory ChatMessage.fromMap(Map<String, dynamic> m) => ChatMessage(from: m['from'] ?? 'customer', name: m['name'] ?? '', text: m['text'] ?? '', at: _t(m['at']));
  Map<String, dynamic> toMap() => {'from': from, 'name': name, 'text': text, 'at': Timestamp.fromDate(at)};
}

List<ChatMessage> _msgs(dynamic v) => (v as List? ?? []).map((e) => ChatMessage.fromMap(Map<String, dynamic>.from(e as Map))).toList();

/// Stored in the shared `orders` collection so the customer, store and craftsman can all see it.
class AppOrder {
  final String id, customerId, customerName, address, phone, payment, notes, craftsmanId, craftsmanName;
  final List<CartItem> items;
  final List<String> storeIds;
  final double subtotal, delivery, platformFee, total;
  final int status; // index in OrderStatus.steps, -1 = cancelled
  final List<DateTime> history; // when each step was reached
  final List<ChatMessage> messages;
  final bool reviewed;
  final String cancelledBy;
  final DateTime createdAt;
  const AppOrder({required this.id, required this.customerId, required this.customerName, required this.address, required this.phone, required this.payment,
      required this.notes, required this.craftsmanId, required this.craftsmanName, required this.items, required this.storeIds, required this.subtotal,
      required this.delivery, required this.platformFee, required this.total, required this.status, required this.history, required this.messages,
      required this.reviewed, required this.cancelledBy, required this.createdAt});
  bool get cancelled => status < 0;
  bool get delivered => status >= OrderStatus.last;
  bool get active => !cancelled && !delivered;
  String get shortId => id.substring(0, id.length < 6 ? id.length : 6).toUpperCase();
  String get statusLabel => cancelled ? 'Cancelled' : OrderStatus.steps[status.clamp(0, OrderStatus.last)];
  /// Total for one store's items (used in store dashboards).
  double storeTotal(String storeId) => items.where((i) => i.storeId == storeId).fold(0.0, (s, i) => s + i.total);
  /// Labour value for the craftsman (furniture items) — simple 25% share of furniture lines + 10% of fabric lines.
  double get craftsmanEarning => items.fold(0.0, (s, i) => s + i.total * (i.isFabric ? .10 : .25));

  factory AppOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return AppOrder(
      id: d.id, customerId: m['customerId'] ?? '', customerName: m['customerName'] ?? 'Customer', address: m['address'] ?? '', phone: m['phone'] ?? '',
      payment: m['payment'] ?? 'cod', notes: m['notes'] ?? '', craftsmanId: m['craftsmanId'] ?? '', craftsmanName: m['craftsmanName'] ?? '',
      items: (m['items'] as List? ?? []).map((e) => CartItem.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
      storeIds: List<String>.from(m['storeIds'] ?? const []),
      subtotal: _d(m['subtotal']), delivery: _d(m['delivery']), platformFee: _d(m['platformFee']), total: _d(m['total']),
      status: m['status'] == null ? 0 : _i(m['status']),
      history: (m['history'] as List? ?? []).map(_t).toList(), messages: _msgs(m['messages']),
      reviewed: m['reviewed'] == true, cancelledBy: m['cancelledBy'] ?? '', createdAt: _t(m['createdAt']),
    );
  }
}

/// Craftsman visit or designer consultation — shared `bookings` collection.
class Booking {
  final String id, kind, customerId, customerName, providerId, providerName, date, slot, note, status, response;
  final List<String> recommendations; // product ids suggested by a designer
  final List<ChatMessage> messages;
  final int price;
  final DateTime createdAt;
  const Booking({required this.id, required this.kind, required this.customerId, required this.customerName, required this.providerId, required this.providerName,
      required this.date, required this.slot, required this.note, required this.status, required this.response, required this.recommendations,
      required this.messages, required this.price, required this.createdAt});
  bool get open => status == 'Requested' || status == 'Accepted';
  factory Booking.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Booking(id: d.id, kind: m['kind'] ?? '', customerId: m['customerId'] ?? '', customerName: m['customerName'] ?? 'Customer', providerId: m['providerId'] ?? '',
        providerName: m['providerName'] ?? '', date: m['date'] ?? '', slot: m['slot'] ?? '', note: m['note'] ?? '', status: m['status'] ?? 'Requested',
        response: m['response'] ?? '', recommendations: List<String>.from(m['recommendations'] ?? const []), messages: _msgs(m['messages']),
        price: _i(m['price']), createdAt: _t(m['createdAt']));
  }
}

/// Notifications live in one collection, addressed with a `to` key:
/// user:<uid> · store:<storeId> · craftsman:<personId> · designer:<designerId>
class AppNotification {
  final String id, to, title, body, type, ref;
  final bool read;
  final DateTime createdAt;
  const AppNotification({required this.id, required this.to, required this.title, required this.body, required this.type, required this.ref, required this.read, required this.createdAt});
  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return AppNotification(id: d.id, to: m['to'] ?? '', title: m['title'] ?? '', body: m['body'] ?? '', type: m['type'] ?? 'info', ref: m['ref'] ?? '',
        read: m['read'] == true, createdAt: _t(m['createdAt']));
  }
}

class Review {
  final String id, storeId, userId, name, text;
  final int rating;
  final DateTime createdAt;
  const Review({required this.id, required this.storeId, required this.userId, required this.name, required this.text, required this.rating, required this.createdAt});
  factory Review.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Review(id: d.id, storeId: m['storeId'] ?? '', userId: m['userId'] ?? '', name: m['name'] ?? '', text: m['text'] ?? '', rating: _i(m['rating']), createdAt: _t(m['createdAt']));
  }
}

/// Account roles. Business accounts are linked to a store, craftsman or designer record.
class Roles {
  static const customer = 'customer', store = 'store', craftsman = 'craftsman', designer = 'designer';
}

class AppUser {
  final String uid, name, email, phone, photoUrl, defaultPayment, role, linkedId;
  final List<String> favorites, following, addresses;
  const AppUser({required this.uid, required this.name, required this.email, this.phone = '', this.photoUrl = '', this.defaultPayment = 'card',
      this.role = Roles.customer, this.linkedId = '', this.favorites = const [], this.following = const [], this.addresses = const []});
  factory AppUser.fromMap(String uid, Map<String, dynamic> m) => AppUser(
        uid: uid, name: m['name'] ?? '', email: m['email'] ?? '', phone: m['phone'] ?? '', photoUrl: m['photoUrl'] ?? '',
        defaultPayment: m['defaultPayment'] ?? 'card', role: m['role'] ?? Roles.customer, linkedId: m['linkedId'] ?? '',
        favorites: List<String>.from(m['favorites'] ?? const []), following: List<String>.from(m['following'] ?? const []), addresses: List<String>.from(m['addresses'] ?? const []),
      );
}

String egp(num v) {
  final s = v.toStringAsFixed(v % 1 == 0 ? 0 : 2);
  final parts = s.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return 'EGP $whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String qtyLabel(double q, bool fabric) => fabric ? '${q % 1 == 0 ? q.toInt() : q} m' : '× ${q.toInt()}';

String shortDate(DateTime d, {bool time = true}) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final t = '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  return '${m[d.month - 1]} ${d.day}${time ? ', $t' : ''}';
}

String timeAgo(DateTime d) {
  final s = DateTime.now().difference(d);
  if (s.inMinutes < 1) return 'Just now';
  if (s.inHours < 1) return '${s.inMinutes}m ago';
  if (s.inDays < 1) return '${s.inHours}h ago';
  return '${s.inDays}d ago';
}
