import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/product.dart';

class ProductService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Semua produk milik toko ini (aktif dan nonaktif), urut nama.
  /// Diurutkan di sini, bukan di query, supaya tidak butuh composite index.
  Stream<List<Product>> watchProducts() {
    return _db
        .collection('products')
        .where('ownerId', isEqualTo: _uid)
        .snapshots()
        .map((snap) {
          final list = snap.docs.map(Product.fromDoc).toList();
          list.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
          return list;
        });
  }

  /// Tambah produk. Kalau stok awal > 0, riwayat stok dicatat sekaligus
  /// dalam satu batch (berhasil semua atau gagal semua).
  Future<void> addProduct({
    required String name,
    required String category,
    required int price,
    required int stock,
    required int minStock,
  }) async {
    final batch = _db.batch();
    final ref = _db.collection('products').doc();
    batch.set(ref, {
      'ownerId': _uid,
      'name': name,
      'category': category,
      'price': price,
      'stock': stock,
      'minStock': minStock,
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (stock > 0) {
      batch.set(_db.collection('stock_movements').doc(), {
        'ownerId': _uid,
        'productId': ref.id,
        'productName': name,
        'type': 'restock',
        'qty': stock,
        'stockBefore': 0,
        'stockAfter': stock,
        'orderId': null,
        'note': 'Stok awal',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  /// Edit data produk. Stok sengaja TIDAK bisa diubah di sini;
  /// stok hanya berubah lewat Restock dan penjualan.
  Future<void> updateProduct(
    String id, {
    required String name,
    required String category,
    required int price,
    required int minStock,
  }) {
    return _db.collection('products').doc(id).update({
      'name': name,
      'category': category,
      'price': price,
      'minStock': minStock,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setActive(String id, bool isActive) {
    return _db.collection('products').doc(id).update({
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
