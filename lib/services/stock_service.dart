import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class StockException implements Exception {
  final String message;
  StockException(this.message);

  @override
  String toString() => message;
}

class StockService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Barang masuk: stok bertambah, tercatat sebagai 'restock'.
  Future<void> restock({
    required String productId,
    required int qty,
    String note = '',
  }) async {
    if (qty <= 0) throw StockException('Jumlah harus lebih dari 0.');
    await _change(
      productId: productId,
      delta: qty,
      type: 'restock',
      note: note.trim().isEmpty ? 'Barang masuk' : note.trim(),
    );
  }

  /// Koreksi (pecah, rusak, hilang, dll): stok berkurang,
  /// tercatat sebagai 'adjustment'. Alasan wajib diisi.
  Future<void> reduce({
    required String productId,
    required int qty,
    required String reason,
  }) async {
    if (qty <= 0) throw StockException('Jumlah harus lebih dari 0.');
    if (reason.trim().isEmpty) {
      throw StockException('Alasan koreksi wajib diisi.');
    }
    await _change(
      productId: productId,
      delta: -qty,
      type: 'adjustment',
      note: reason.trim(),
    );
  }

  /// Satu transaction: baca stok, cek, ubah stok, catat riwayat.
  /// Berhasil semua atau gagal semua.
  Future<void> _change({
    required String productId,
    required int delta,
    required String type,
    required String note,
  }) async {
    final productRef = _db.collection('products').doc(productId);
    final moveRef = _db.collection('stock_movements').doc();

    await _db.runTransaction((tx) async {
      final snap = await tx.get(productRef);
      final data = snap.data();
      if (!snap.exists || data == null) {
        throw StockException('Produk tidak ditemukan.');
      }
      if (data['ownerId'] != _uid) {
        throw StockException('Produk ini bukan milik toko Anda.');
      }

      final name = (data['name'] ?? '').toString();
      final before = ((data['stock'] ?? 0) as num).toInt();
      final after = before + delta;

      if (after < 0) {
        throw StockException(
          'Stok $name hanya $before, tidak bisa dikurangi ${delta.abs()}.',
        );
      }

      tx.update(productRef, {
        'stock': after,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(moveRef, {
        'ownerId': _uid,
        'productId': productId,
        'productName': name,
        'type': type,
        'qty': delta, // positif = masuk, negatif = keluar
        'stockBefore': before,
        'stockAfter': after,
        'orderId': null,
        'note': note,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
