import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';

/// One-tap demo account (created in Firebase Auth automatically on first use).
class DemoAccount {
  final String label, email, password, role, linkedId, name;
  const DemoAccount(this.label, this.email, this.password, this.role, this.linkedId, this.name);
}

/// Firebase Authentication — register, login, logout, password reset, demo accounts.
class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  static const demoAccounts = [
    DemoAccount('Customer', 'customer@gadedly.com', 'demo1234', Roles.customer, '', 'Sarah Ahmed'),
    DemoAccount('Fabric Store · Raytex', 'raytex@gadedly.com', 'store1234', Roles.store, 'raytex', 'Raytex Store'),
    DemoAccount('Craftsman · Karim Adel', 'karim@gadedly.com', 'craft1234', Roles.craftsman, 'p1', 'Karim Adel'),
    DemoAccount('Interior Designer · Nour El Din', 'designer@gadedly.com', 'design1234', Roles.designer, 'd1', 'Nour El Din'),
  ];

  Stream<User?> get changes => _auth.authStateChanges();
  User? get current => _auth.currentUser;

  Future<void> register({required String name, required String email, required String password}) async {
    final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    await cred.user!.updateDisplayName(name.trim());
    await _createProfile(cred.user!.uid, name: name.trim(), email: email.trim().toLowerCase(), role: Roles.customer, linkedId: '');
  }

  Future<void> _createProfile(String uid, {required String name, required String email, required String role, required String linkedId}) async {
    await _db.collection('users').doc(uid).set({
      'name': name, 'email': email, 'phone': '', 'photoUrl': '', 'favorites': <String>[], 'following': <String>[], 'addresses': <String>[],
      'defaultPayment': 'card', 'role': role, 'linkedId': linkedId, 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final key = role == Roles.customer ? 'user:$uid' : '$role:$linkedId';
    await _db.collection('notifications').add({
      'to': key, 'title': 'Welcome to Gadedly',
      'body': role == Roles.customer ? 'Browse our fabric stores and give your furniture a new life.' : 'Your business dashboard is ready. New orders and requests will appear here.',
      'type': 'welcome', 'ref': '', 'read': false, 'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Signs in to a demo account, creating it (and its role profile) the first time.
  Future<void> loginDemo(DemoAccount a) async {
    UserCredential cred;
    try {
      cred = await _auth.signInWithEmailAndPassword(email: a.email, password: a.password);
    } on FirebaseAuthException catch (e) {
      if (!['user-not-found', 'invalid-credential', 'invalid-login-credentials', 'wrong-password'].contains(e.code)) rethrow;
      try {
        cred = await _auth.createUserWithEmailAndPassword(email: a.email, password: a.password);
      } on FirebaseAuthException catch (e2) {
        if (e2.code == 'email-already-in-use') throw Exception('${a.email} already exists with a different password. Delete it in Firebase → Authentication and try again.');
        rethrow;
      }
      await cred.user!.updateDisplayName(a.name);
      await _createProfile(cred.user!.uid, name: a.name, email: a.email, role: a.role, linkedId: a.linkedId);
      return;
    }
    // existing account: make sure the role link is in place
    await _db.collection('users').doc(cred.user!.uid).set({'role': a.role, 'linkedId': a.linkedId, 'email': a.email}, SetOptions(merge: true));
  }

  Future<void> login(String email, String password) => _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  Future<void> resetPassword(String email) => _auth.sendPasswordResetEmail(email: email.trim());
  Future<void> logout() => _auth.signOut();

  /// Human-friendly messages for Firebase error codes.
  static String message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email': return 'That email address looks invalid.';
        case 'user-disabled': return 'This account has been disabled.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-login-credentials':
        case 'invalid-credential': return 'Email or password is incorrect.';
        case 'email-already-in-use': return 'An account with this email already exists. Try logging in.';
        case 'weak-password': return 'Please choose a stronger password (8+ characters).';
        case 'network-request-failed': return 'No internet connection. Check your network and try again.';
        case 'too-many-requests': return 'Too many attempts. Please wait a moment and try again.';
        case 'operation-not-allowed': return 'Email/Password sign-in is not enabled in the Firebase console.';
      }
      return e.message ?? 'Authentication failed.';
    }
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') return 'Permission denied — paste the latest firestore.rules into the Firebase console and publish.';
      if (e.code == 'failed-precondition') return 'Firestore needs an index or setup step: ${e.message}';
      return e.message ?? 'Something went wrong with the database.';
    }
    return e.toString().replaceFirst('Exception: ', '');
  }
}

/// Cloud Firestore data layer.
///
///   products/{id}  stores/{id}  people/{id}  designers/{id}  meta/catalog   shared catalogue
///   orders/{id}         customerId, storeIds[], craftsmanId, status, history[], messages[]
///   bookings/{id}       customerId, providerId, kind (craftsman | designer), status, messages[], recommendations[]
///   notifications/{id}  to = user:<uid> | store:<id> | craftsman:<id> | designer:<id>
///   reviews/{id}        verified store reviews
///   users/{uid}         profile, role, linkedId, favorites[], following[], addresses[]
///   users/{uid}/cart/{productId}
class DbService {
  static const catalogVersion = 2;
  static const platformFeeRate = 0.08;

  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _products => _db.collection('products');
  CollectionReference<Map<String, dynamic>> get _orders => _db.collection('orders');
  CollectionReference<Map<String, dynamic>> get _bookings => _db.collection('bookings');
  CollectionReference<Map<String, dynamic>> get _notes => _db.collection('notifications');
  DocumentReference<Map<String, dynamic>> user(String uid) => _db.collection('users').doc(uid);

  static List<T> _sorted<T>(List<T> list, DateTime Function(T) at) => list..sort((a, b) => at(b).compareTo(at(a)));

  // ── catalogue
  Stream<List<Product>> products() => _products.snapshots().map((s) => s.docs.map((d) => Product.fromMap(d.id, d.data())).toList());
  Stream<List<Shop>> stores() => _db.collection('stores').snapshots().map((s) => s.docs.map((d) => Shop.fromMap(d.id, d.data())).toList());
  Stream<List<Person>> people() => _db.collection('people').snapshots().map((s) => s.docs.map((d) => Person.fromMap(d.id, d.data())).toList());
  Stream<List<Designer>> designers() => _db.collection('designers').snapshots().map((s) => s.docs.map((d) => Designer.fromMap(d.id, d.data())).toList());
  Stream<int> storeViews(String storeId) => _db.collection('stores').doc(storeId).snapshots().map((d) => ((d.data()?['views'] ?? 0) as num).toInt());
  Future<void> addView(String storeId) => _db.collection('stores').doc(storeId).update({'views': FieldValue.increment(1)}).catchError((_) {});

  Future<void> saveProduct(Product p, {bool isNew = false}) => isNew ? _products.add(p.toMap()) : _products.doc(p.id).set(p.toMap(), SetOptions(merge: true));
  Future<void> deleteProduct(String id) => _products.doc(id).delete();
  Future<void> updatePerson(String id, Map<String, dynamic> data) => _db.collection('people').doc(id).set(data, SetOptions(merge: true));
  Future<void> updateDesigner(String id, Map<String, dynamic> data) => _db.collection('designers').doc(id).set(data, SetOptions(merge: true));
  Future<void> updateStore(String id, Map<String, dynamic> data) => _db.collection('stores').doc(id).set(data, SetOptions(merge: true));

  // ── profile, cart
  Stream<AppUser?> profile(String uid) => user(uid).snapshots().map((d) => d.exists ? AppUser.fromMap(uid, d.data()!) : null);
  Future<void> updateProfile(String uid, Map<String, dynamic> data) => user(uid).set(data, SetOptions(merge: true));
  Future<void> toggleArray(String uid, String field, String value, bool add) =>
      user(uid).set({field: add ? FieldValue.arrayUnion([value]) : FieldValue.arrayRemove([value])}, SetOptions(merge: true));
  Stream<List<CartItem>> cart(String uid) => user(uid).collection('cart').snapshots().map((s) => s.docs.map((d) => CartItem.fromMap(d.data())).toList());
  Future<void> setCartItem(String uid, CartItem item) => user(uid).collection('cart').doc(item.productId).set(item.toMap());
  Future<void> removeCartItem(String uid, String productId) => user(uid).collection('cart').doc(productId).delete();

  // ── notifications
  Stream<List<AppNotification>> notifications(String key) =>
      _notes.where('to', isEqualTo: key).snapshots().map((s) => _sorted(s.docs.map(AppNotification.fromDoc).toList(), (n) => n.createdAt).take(80).toList());
  Future<void> notify(String to, String title, String body, {String type = 'info', String ref = ''}) =>
      _notes.add({'to': to, 'title': title, 'body': body, 'type': type, 'ref': ref, 'read': false, 'createdAt': FieldValue.serverTimestamp()});
  Future<void> markAllRead(List<AppNotification> items) async {
    final batch = _db.batch();
    for (final n in items.where((n) => !n.read)) {
      batch.update(_notes.doc(n.id), {'read': true});
    }
    await batch.commit();
  }

  // ── orders
  Stream<List<AppOrder>> ordersForCustomer(String uid) => _orders.where('customerId', isEqualTo: uid).snapshots().map((s) => _sorted(s.docs.map(AppOrder.fromDoc).toList(), (o) => o.createdAt));
  Stream<List<AppOrder>> ordersForStore(String storeId) => _orders.where('storeIds', arrayContains: storeId).snapshots().map((s) => _sorted(s.docs.map(AppOrder.fromDoc).toList(), (o) => o.createdAt));
  Stream<List<AppOrder>> ordersForCraftsman(String personId) => _orders.where('craftsmanId', isEqualTo: personId).snapshots().map((s) => _sorted(s.docs.map(AppOrder.fromDoc).toList(), (o) => o.createdAt));
  Stream<DocumentSnapshot<Map<String, dynamic>>> order(String id) => _orders.doc(id).snapshots();

  /// Places an order atomically: re-reads prices & stock, writes the order, decrements fabric stock and clears the cart.
  Future<String> placeOrder({required String uid, required String customerName, required List<CartItem> items, required String address, required String phone,
      required String payment, required String notes, required double delivery}) async {
    final orderRef = _orders.doc();
    double total = 0;
    await _db.runTransaction((tx) async {
      final snaps = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final it in items) {
        snaps[it.productId] = await tx.get(_products.doc(it.productId));
      }
      double subtotal = 0;
      final lines = <Map<String, dynamic>>[];
      for (final it in items) {
        final snap = snaps[it.productId]!;
        if (!snap.exists) throw Exception('${it.name} is no longer available.');
        final p = Product.fromMap(snap.id, snap.data()!);
        if (p.isFabric && it.qty > p.stock) throw Exception('Only ${p.stock} m of ${p.name} left in stock.');
        subtotal += p.price * it.qty;
        lines.add({...it.toMap(), 'price': p.price});
      }
      final fee = (subtotal * platformFeeRate).roundToDouble();
      total = subtotal + delivery + fee;
      for (final it in items.where((i) => i.isFabric)) {
        tx.update(_products.doc(it.productId), {'stock': FieldValue.increment(-it.qty)});
      }
      tx.set(orderRef, {
        'customerId': uid, 'customerName': customerName, 'items': lines, 'subtotal': subtotal, 'delivery': delivery, 'platformFee': fee, 'total': total,
        'status': 0, 'history': [Timestamp.now()], 'messages': <Map<String, dynamic>>[], 'craftsmanId': '', 'craftsmanName': '',
        'address': address, 'phone': phone, 'payment': payment, 'notes': notes, 'createdAt': FieldValue.serverTimestamp(), 'reviewed': false,
        'storeIds': items.map((e) => e.storeId).toSet().toList(),
      });
      for (final it in items) {
        tx.delete(user(uid).collection('cart').doc(it.productId));
      }
    });
    final short = orderRef.id.substring(0, 6).toUpperCase();
    await notify('user:$uid', 'Order placed', 'Order #$short · ${egp(total)}${payment == 'card' ? ' (simulated card payment)' : ' · cash on delivery'}. Waiting for the store to confirm.', type: 'order', ref: orderRef.id);
    for (final sid in items.map((e) => e.storeId).toSet()) {
      await notify('store:$sid', 'New order #$short', '$customerName ordered ${items.where((i) => i.storeId == sid).length} item(s). Confirm it from your dashboard.', type: 'order', ref: orderRef.id);
    }
    return orderRef.id;
  }

  /// Moves an order one step forward (store: confirm / hand over; craftsman: work → delivered).
  Future<void> advanceOrder(AppOrder o) async {
    if (o.cancelled || o.delivered) return;
    final next = o.status + 1;
    await _orders.doc(o.id).update({'status': next, 'history': FieldValue.arrayUnion([Timestamp.now()])});
    final step = OrderStatus.steps[next];
    await notify('user:${o.customerId}', next == OrderStatus.last ? 'Your order has been delivered' : 'Order update', 'Order #${o.shortId}: $step.${next == OrderStatus.last ? ' Leave a review to help others.' : ''}',
        type: next == OrderStatus.last ? 'delivered' : 'order', ref: o.id);
    if (next == 2 && o.craftsmanId.isNotEmpty) await notify('craftsman:${o.craftsmanId}', 'Fabric ready for pickup', 'Order #${o.shortId} for ${o.customerName} — collect the fabric and start work.', type: 'job', ref: o.id);
    if (next == OrderStatus.last) {
      for (final sid in o.storeIds) { await notify('store:$sid', 'Order delivered', 'Order #${o.shortId} was delivered to ${o.customerName}.', type: 'delivered', ref: o.id); }
    }
  }

  Future<void> assignCraftsman(AppOrder o, Person p) async {
    await _orders.doc(o.id).update({'craftsmanId': p.id, 'craftsmanName': p.name});
    await notify('craftsman:${p.id}', 'New job assigned', 'Order #${o.shortId} · ${o.customerName} · ${o.address}', type: 'job', ref: o.id);
    await notify('user:${o.customerId}', 'Craftsman assigned', '${p.name} will handle order #${o.shortId}.', type: 'order', ref: o.id);
  }

  Future<void> cancelOrder(AppOrder o, {required String by}) async {
    final batch = _db.batch();
    batch.update(_orders.doc(o.id), {'status': -1, 'cancelledBy': by});
    for (final it in o.items.where((i) => i.isFabric)) {
      batch.update(_products.doc(it.productId), {'stock': FieldValue.increment(it.qty)});
    }
    await batch.commit();
    if (by == Roles.customer) {
      for (final sid in o.storeIds) { await notify('store:$sid', 'Order cancelled', '${o.customerName} cancelled order #${o.shortId}.', type: 'cancel', ref: o.id); }
      if (o.craftsmanId.isNotEmpty) await notify('craftsman:${o.craftsmanId}', 'Job cancelled', 'Order #${o.shortId} was cancelled by the customer.', type: 'cancel', ref: o.id);
    } else {
      await notify('user:${o.customerId}', 'Order cancelled by the store', 'Order #${o.shortId} was declined. Any fabric was returned to stock.', type: 'cancel', ref: o.id);
    }
  }

  Future<void> sendOrderMessage(AppOrder o, ChatMessage m) async {
    await _orders.doc(o.id).update({'messages': FieldValue.arrayUnion([m.toMap()])});
    if (m.from == 'customer') {
      final to = o.craftsmanId.isNotEmpty ? 'craftsman:${o.craftsmanId}' : 'store:${o.storeIds.isEmpty ? '' : o.storeIds.first}';
      await notify(to, 'Message from ${m.name}', m.text, type: 'order_message', ref: o.id);
    } else {
      await notify('user:${o.customerId}', 'Message from ${m.name}', m.text, type: 'order_message', ref: o.id);
    }
  }

  // ── bookings
  Stream<List<Booking>> bookingsForCustomer(String uid) => _bookings.where('customerId', isEqualTo: uid).snapshots().map((s) => _sorted(s.docs.map(Booking.fromDoc).toList(), (b) => b.createdAt));
  Stream<List<Booking>> bookingsForProvider(String providerId) => _bookings.where('providerId', isEqualTo: providerId).snapshots().map((s) => _sorted(s.docs.map(Booking.fromDoc).toList(), (b) => b.createdAt));
  Stream<DocumentSnapshot<Map<String, dynamic>>> booking(String id) => _bookings.doc(id).snapshots();

  Future<void> book({required String uid, required String customerName, required String kind, required String providerId, required String providerName,
      required String date, required String slot, required String note, required int price}) async {
    final ref = await _bookings.add({'customerId': uid, 'customerName': customerName, 'kind': kind, 'providerId': providerId, 'providerName': providerName,
      'date': date, 'slot': slot, 'note': note, 'price': price, 'status': 'Requested', 'response': '', 'recommendations': <String>[],
      'messages': <Map<String, dynamic>>[], 'createdAt': FieldValue.serverTimestamp()});
    await notify('user:$uid', kind == 'designer' ? 'Consultation requested' : 'Craftsman booked', '$providerName · $date, $slot. They will confirm shortly.', type: 'booking', ref: ref.id);
    await notify('$kind:$providerId', kind == 'designer' ? 'New consultation request' : 'New visit request', '$customerName · $date, $slot${note.isNotEmpty ? ' — “$note”' : ''}', type: 'booking', ref: ref.id);
  }

  Future<void> setBookingStatus(Booking b, String status, {required String byRole}) async {
    await _bookings.doc(b.id).update({'status': status});
    if (byRole == Roles.customer) {
      await notify('${b.kind}:${b.providerId}', 'Booking $status'.replaceAll('Cancelled', 'cancelled'), '${b.customerName} · ${b.date}, ${b.slot}', type: 'booking', ref: b.id);
    } else {
      await notify('user:${b.customerId}', '${b.providerName} ${status == 'Accepted' ? 'accepted' : status == 'Declined' ? 'declined' : 'completed'} your booking', '${b.date}, ${b.slot}', type: 'booking', ref: b.id);
    }
  }

  Future<void> sendRecommendation(Booking b, String text, List<String> productIds) async {
    await _bookings.doc(b.id).update({'response': text, 'recommendations': productIds});
    await notify('user:${b.customerId}', 'Recommendations from ${b.providerName}', text, type: 'recommendation', ref: b.id);
  }

  Future<void> sendBookingMessage(Booking b, ChatMessage m) async {
    await _bookings.doc(b.id).update({'messages': FieldValue.arrayUnion([m.toMap()])});
    await notify(m.from == 'customer' ? '${b.kind}:${b.providerId}' : 'user:${b.customerId}', 'Message from ${m.name}', m.text, type: 'booking_message', ref: b.id);
  }

  // ── reviews
  Stream<List<Review>> storeReviews(String storeId) => _db.collection('reviews').where('storeId', isEqualTo: storeId).snapshots().map((s) => _sorted(s.docs.map(Review.fromDoc).toList(), (r) => r.createdAt));
  Stream<List<Review>> myReviews(String uid) => _db.collection('reviews').where('userId', isEqualTo: uid).snapshots().map((s) => _sorted(s.docs.map(Review.fromDoc).toList(), (r) => r.createdAt));
  Future<void> addReview({required String uid, required String name, required AppOrder order, required int rating, required String text}) async {
    final batch = _db.batch();
    for (final storeId in order.storeIds) {
      batch.set(_db.collection('reviews').doc(), {'storeId': storeId, 'userId': uid, 'name': name, 'rating': rating, 'text': text, 'orderId': order.id, 'createdAt': FieldValue.serverTimestamp()});
    }
    batch.update(_orders.doc(order.id), {'reviewed': true});
    await batch.commit();
    for (final sid in order.storeIds) { await notify('store:$sid', 'New $rating★ review', '$name: “$text”', type: 'review', ref: order.id); }
  }

  /// Uploads the bundled catalogue to Firestore when it's missing or older than [catalogVersion].
  /// After this, every screen reads live data from Firestore.
  Future<void> seedIfNeeded() async {
    final meta = await _db.collection('meta').doc('catalog').get();
    if (meta.exists && (meta.data()?['version'] ?? 0) >= catalogVersion) return;
    final seed = jsonDecode(await rootBundle.loadString('assets/data/seed.json')) as Map<String, dynamic>;
    final batch = _db.batch();
    final fabrics = <String, Map<String, dynamic>>{};
    for (final s in seed['stores']) {
      final m = Map<String, dynamic>.from(s)..remove('id')..remove('accent');
      batch.set(_db.collection('stores').doc(s['id']), {...m, 'logo': 'assets/images/${s['logo']}'});
    }
    for (final p in seed['people']) {
      final m = Map<String, dynamic>.from(p)..remove('id')..remove('store');
      batch.set(_db.collection('people').doc(p['id']), {...m, 'storeId': p['store'], 'photo': 'assets/images/${p['photo']}'});
    }
    for (final d in seed['designers']) {
      final m = Map<String, dynamic>.from(d)..remove('id');
      batch.set(_db.collection('designers').doc(d['id']), m);
    }
    for (final f in seed['fabrics']) {
      fabrics[f['id']] = Map<String, dynamic>.from(f);
      final prod = Product(
        id: f['id'], kind: 'fabric', name: f['name'], category: f['category'], storeId: f['store'], image: 'assets/images/${f['image']}',
        description: f['description'], price: _num(f['price']), rating: _num(f['rating']), reviews: (f['reviews'] as num).toInt(), type: f['type'],
        palette: f['palette'], color: f['color'], composition: f['composition'] ?? '', use: f['use'] ?? '', width: (f['width'] as num).toInt(),
        weight: (f['weight'] as num).toInt(), rubs: (f['rubs'] as num).toInt(), stock: _num(f['stock']),
      );
      batch.set(_products.doc(prod.id), prod.toMap());
    }
    for (final p in seed['furniture']) {
      final fab = fabrics[p['fabric']]!;
      final price = _num(p['labor']) + _num(fab['price']) * _num(p['meters']);
      final prod = Product(
        id: p['id'], kind: 'furniture', name: p['name'], category: 'Furniture', storeId: p['store'], image: 'assets/images/${fab['image']}',
        description: '${p['description']} Upholstered in ${fab['name']} (${p['meters']} m) — price includes fabric, labour, collection and delivery.',
        price: price, rating: _num(fab['rating']), reviews: ((fab['reviews'] as num) / 3).round(), shape: p['shape'], fabricId: p['fabric'],
        meters: _num(p['meters']), labor: _num(p['labor']), days: (p['days'] as num).toInt(), type: 'Made to order · ${p['days']} days',
        palette: fab['palette'], stock: 99, use: 'Furniture',
      );
      batch.set(_products.doc(prod.id), prod.toMap());
    }
    batch.set(_db.collection('meta').doc('catalog'), {'version': catalogVersion, 'seededAt': FieldValue.serverTimestamp()});
    await batch.commit();
  }

  static double _num(dynamic v) => (v as num).toDouble();
}
