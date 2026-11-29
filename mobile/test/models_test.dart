import 'package:flutter_test/flutter_test.dart';
import 'package:gadedly/models/models.dart';

void main() {
  test('formats Egyptian pounds with thousands separators', () {
    expect(egp(770), 'EGP 770');
    expect(egp(12500), 'EGP 12,500');
    expect(egp(1234.5), 'EGP 1,234.50');
  });

  test('cart line totals use price × quantity (meters for fabric)', () {
    const line = CartItem(productId: 'f01', name: 'Midnight Botanical Jacquard', image: '', kind: 'fabric', storeId: 'shatta', price: 770, qty: 2.5);
    expect(line.total, 1925);
    expect(line.copyWith(qty: 4).total, 3080);
  });

  test('product maps round-trip', () {
    const p = Product(id: 'f01', kind: 'fabric', name: 'Test', category: 'Velvet', storeId: 's', image: 'a.jpg', description: 'd', price: 500, stock: 12);
    final back = Product.fromMap('f01', p.toMap());
    expect(back.price, 500);
    expect(back.isFabric, true);
    expect(back.step, .5);
  });
}
