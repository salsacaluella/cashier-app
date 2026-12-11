import 'package:cloud_firestore/cloud_firestore.dart';

class CartItem {
  final String productId;
  final String name;
  final int price;
  final int qty;

  const CartItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.qty,
  });

  int get subtotal => price * qty;

  CartItem copyWith({int? qty}) => CartItem(
    productId: productId,
    name: name,
    price: price,
    qty: qty ?? this.qty,
  );

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'name': name,
    'price': price,
    'qty': qty,
    'subtotal': subtotal,
  };

  factory CartItem.fromMap(Map<String, dynamic> m) => CartItem(
    productId: (m['productId'] ?? '').toString(),
    name: (m['name'] ?? '').toString(),
    price: ((m['price'] ?? 0) as num).toInt(),
    qty: ((m['qty'] ?? 0) as num).toInt(),
  );
}

class Order {
  final String id;
  final List<CartItem> items;
  final int total;
  final String paymentMethod; // 'cash' | 'qris'
  final int amountPaid;
  final int change;
  final String status;
  final DateTime? createdAt;

  const Order({
    required this.id,
    required this.items,
    required this.total,
    required this.paymentMethod,
    required this.amountPaid,
    required this.change,
    required this.status,
    this.createdAt,
  });

  factory Order.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    final rawItems = (d['items'] as List?) ?? const [];
    return Order(
      id: doc.id,
      items: rawItems
          .map((e) => CartItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      total: ((d['total'] ?? 0) as num).toInt(),
      paymentMethod: (d['paymentMethod'] ?? '').toString(),
      amountPaid: ((d['amountPaid'] ?? 0) as num).toInt(),
      change: ((d['change'] ?? 0) as num).toInt(),
      status: (d['status'] ?? '').toString(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
