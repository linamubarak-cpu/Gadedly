import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../services/firebase_services.dart';

/// Signed-in user + their Firestore profile, cart and notifications.
class SessionProvider extends ChangeNotifier {
  final AuthService auth;
  final DbService db;
  SessionProvider(this.auth, this.db) {
    _authSub = auth.changes.listen(_onAuth);
  }

  User? user;
  AppUser? profile;
  bool profileLoaded = false;
  List<CartItem> cart = [];
  List<AppNotification> notifications = [];
  bool ready = false;
  String _notifKey = '';
  StreamSubscription? _authSub, _profileSub, _cartSub, _notifSub;

  void _onAuth(User? u) {
    user = u;
    for (final s in [_profileSub, _cartSub, _notifSub]) { s?.cancel(); }
    profile = null;
    profileLoaded = false;
    cart = [];
    notifications = [];
    _notifKey = '';
    if (u != null) {
      _profileSub = db.profile(u.uid).listen((p) {
        profile = p;
        profileLoaded = true;
        _listenNotifications();
        notifyListeners();
      }, onError: (_) { profileLoaded = true; notifyListeners(); });
      _cartSub = db.cart(u.uid).listen((c) { cart = c; notifyListeners(); }, onError: (_) {});
    }
    ready = true;
    notifyListeners();
  }

  /// Customers get user:<uid>; business accounts get the key of the store / craftsman / designer they run.
  String get notifKey => user == null ? '' : role == Roles.customer || linkedId.isEmpty ? 'user:${user!.uid}' : '$role:$linkedId';

  void _listenNotifications() {
    final key = notifKey;
    if (key == _notifKey || key.isEmpty) return;
    _notifKey = key;
    _notifSub?.cancel();
    _notifSub = db.notifications(key).listen((n) { notifications = n; notifyListeners(); }, onError: (_) {});
  }

  String get role => profile?.role ?? Roles.customer;
  String get linkedId => profile?.linkedId ?? '';
  bool get isBusiness => role != Roles.customer && linkedId.isNotEmpty;

  String get uid => user!.uid;
  String get displayName => (profile?.name.isNotEmpty ?? false) ? profile!.name : (user?.displayName ?? 'Guest');
  List<String> get favorites => profile?.favorites ?? const [];
  List<String> get following => profile?.following ?? const [];
  List<String> get addresses => profile?.addresses ?? const [];
  int get unread => notifications.where((n) => !n.read).length;

  bool isFavorite(String id) => favorites.contains(id);
  bool isFollowing(String storeId) => following.contains(storeId);
  Future<void> toggleFavorite(String id) => db.toggleArray(uid, 'favorites', id, !isFavorite(id));
  Future<void> toggleFollow(String storeId) => db.toggleArray(uid, 'following', storeId, !isFollowing(storeId));
  Future<void> addAddress(String a) => db.toggleArray(uid, 'addresses', a.trim(), true);
  Future<void> removeAddress(String a) => db.toggleArray(uid, 'addresses', a, false);

  // ── cart
  int get cartCount => cart.length;
  double get subtotal => cart.fold(0, (s, i) => s + i.total);
  double get delivery => cart.isEmpty ? 0 : (cart.any((i) => !i.isFabric) ? 350 : 50) * cart.map((e) => e.storeId).toSet().length.toDouble();
  double get platformFee => (subtotal * DbService.platformFeeRate).roundToDouble();
  double get total => subtotal + delivery + platformFee;
  CartItem? cartLine(String productId) => cart.where((c) => c.productId == productId).firstOrNull;

  Future<void> addToCart(Product p, double qty) {
    final existing = cartLine(p.id);
    return db.setCartItem(uid, CartItem(productId: p.id, name: p.name, image: p.image, kind: p.kind, storeId: p.storeId, price: p.price, qty: (existing?.qty ?? 0) + qty));
  }

  Future<void> setQty(CartItem item, double qty) => qty <= 0 ? db.removeCartItem(uid, item.productId) : db.setCartItem(uid, item.copyWith(qty: qty));
  Future<void> remove(CartItem item) => db.removeCartItem(uid, item.productId);

  @override
  void dispose() {
    for (final s in [_authSub, _profileSub, _cartSub, _notifSub]) { s?.cancel(); }
    super.dispose();
  }
}

/// Product catalogue, stores, craftsmen and designers — streamed live from Firestore.
class CatalogProvider extends ChangeNotifier {
  final DbService db;
  CatalogProvider(this.db);

  List<Product> products = [];
  List<Shop> stores = [];
  List<Person> people = [];
  List<Designer> designers = [];
  bool loading = true;
  String? error;
  final _subs = <StreamSubscription>[];

  Future<void> start() async {
    for (final s in _subs) { s.cancel(); }
    _subs.clear();
    error = null;
    loading = true;
    notifyListeners();
    try {
      await db.seedIfNeeded();
    } catch (e) {
      error = AuthService.message(e);
    }
    void fail(Object e) { error = AuthService.message(e); loading = false; notifyListeners(); }
    _subs.add(db.products().listen((v) { products = v..sort((a, b) => a.id.compareTo(b.id)); loading = false; notifyListeners(); }, onError: fail));
    _subs.add(db.stores().listen((v) { stores = v..sort((a, b) => b.rating.compareTo(a.rating)); notifyListeners(); }, onError: fail));
    _subs.add(db.people().listen((v) { people = v; notifyListeners(); }, onError: fail));
    _subs.add(db.designers().listen((v) { designers = v..sort((a, b) => b.rating.compareTo(a.rating)); notifyListeners(); }, onError: fail));
  }

  List<Product> get fabrics => products.where((p) => p.isFabric).toList();
  List<Product> get furniture => products.where((p) => !p.isFabric).toList();
  List<String> get categories {
    final c = fabrics.map((p) => p.category).toSet().toList()..sort();
    return [...c, 'Furniture'];
  }

  Product? product(String id) => products.where((p) => p.id == id).firstOrNull;
  Shop? store(String id) => stores.where((s) => s.id == id).firstOrNull;
  Person? personOf(String storeId) => people.where((p) => p.storeId == storeId).firstOrNull;
  Designer? designer(String id) => designers.where((d) => d.id == id).firstOrNull;
  List<Product> byStore(String id) => products.where((p) => p.storeId == id).toList();

  List<Product> search({String query = '', String? category, String? storeId, String? color, double? maxPrice, String sort = 'featured'}) {
    final q = query.trim().toLowerCase();
    final list = products.where((p) {
      if (category != null && p.category != category) return false;
      if (storeId != null && p.storeId != storeId) return false;
      if (color != null && p.color != color) return false;
      if (maxPrice != null && p.price > maxPrice) return false;
      if (q.isEmpty) return true;
      return '${p.name} ${p.type} ${p.palette} ${p.category} ${p.color} ${store(p.storeId)?.name ?? ''}'.toLowerCase().contains(q);
    }).toList();
    switch (sort) {
      case 'price-asc': list.sort((a, b) => a.price.compareTo(b.price));
      case 'price-desc': list.sort((a, b) => b.price.compareTo(a.price));
      case 'rating': list.sort((a, b) => b.rating.compareTo(a.rating));
      case 'name': list.sort((a, b) => a.name.compareTo(b.name));
    }
    return list;
  }

  @override
  void dispose() {
    for (final s in _subs) { s.cancel(); }
    super.dispose();
  }
}
