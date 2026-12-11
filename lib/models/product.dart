import 'package:cloud_firestore/cloud_firestore.dart';

class Product {
  final String id;
  final String ownerId;
  final String name;
  final String category;
  final int price;
  final int stock;
  final int minStock;
  final bool isActive;

  const Product({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.category,
    required this.price,
    required this.stock,
    this.minStock = 5,
    this.isActive = true,
  });

  bool get isLowStock => stock < minStock;

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Product(
      id: doc.id,
      ownerId: (d['ownerId'] ?? '').toString(),
      name: (d['name'] ?? '').toString(),
      category: (d['category'] ?? '').toString(),
      price: ((d['price'] ?? 0) as num).toInt(),
      stock: ((d['stock'] ?? 0) as num).toInt(),
      minStock: ((d['minStock'] ?? 5) as num).toInt(),
      isActive: (d['isActive'] ?? true) as bool,
    );
  }
}
