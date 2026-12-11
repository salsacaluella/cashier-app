import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/order.dart';
import '../utils/format.dart';

class OrderException implements Exception {
  final String message;
  OrderException(this.message);

  @override
  String toString() => message;
}

class OrderReceipt {
  final String orderId;
  final List<CartItem> items;
  final int total;
  final String paymentMethod;
  final int amountPaid;
  final int change;

  const OrderReceipt({
    required this.orderId,
    required this.items,
    required this.total,
    required this.paymentMethod,
    required this.amountPaid,
    required this.change,
  });
}

class OrderService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Konfirmasi pesanan dalam SATU transaction:
  /// 1) baca stok terbaru semua produk, 2) tolak jika ada yang kurang,
  /// 3) kurangi stok + catat riwayat + simpan order.
  /// Berhasil semua atau gagal semua.
  Future<OrderReceipt> confirmOrder({
    required List<CartItem> items,
    required String paymentMethod,
    required int amountPaid,
  }) async {
    if (items.isEmpty) throw OrderException('Keranjang kosong.');
    if (paymentMethod != 'cash' && paymentMethod != 'qris') {
      throw OrderException('Metode pembayaran tidak valid.');
    }

    final orderRef = _db.collection('orders').doc();

    return _db.runTransaction<OrderReceipt>((tx) async {
      final productRefs = [
        for (final i in items) _db.collection('products').doc(i.productId),
      ];

      // 1. BACA semua produk (semua pembacaan harus sebelum penulisan)
      final snaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in productRefs) {
        snaps.add(await tx.get(ref));
      }

      // 2. VALIDASI, memakai nama dan harga TERBARU dari database
      final problems = <String>[];
      final finalItems = <CartItem>[];
      final stockBefore = <int>[];
      var total = 0;

      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        final snap = snaps[i];
        final data = snap.data();

        if (!snap.exists || data == null || data['ownerId'] != _uid) {
          problems.add('${item.name}: produk tidak ditemukan.');
          continue;
        }
        final name = (data['name'] ?? '').toString();
        final price = ((data['price'] ?? 0) as num).toInt();
        final stock = ((data['stock'] ?? 0) as num).toInt();

        if (data['isActive'] == false) {
          problems.add('$name: produk sudah dinonaktifkan.');
          continue;
        }
        if (item.qty <= 0) {
          problems.add('$name: jumlah harus lebih dari 0.');
          continue;
        }
        if (stock < item.qty) {
          problems.add('Stok $name hanya $stock, diminta ${item.qty}.');
          continue;
        }

        finalItems.add(
          CartItem(
            productId: item.productId,
            name: name,
            price: price,
            qty: item.qty,
          ),
        );
        stockBefore.add(stock);
        total += price * item.qty;
      }

      if (problems.isNotEmpty) throw OrderException(problems.join('\n'));

      final paid = paymentMethod == 'cash' ? amountPaid : total;
      if (paid < total) {
        throw OrderException(
          'Uang diterima kurang dari total (${rupiah(total)}).',
        );
      }
      final change = paid - total;

      // 3. TULIS
      for (var i = 0; i < finalItems.length; i++) {
        final item = finalItems[i];
        final before = stockBefore[i];
        final after = before - item.qty;

        tx.update(productRefs[i], {
          'stock': after,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.set(_db.collection('stock_movements').doc(), {
          'ownerId': _uid,
          'productId': item.productId,
          'productName': item.name,
          'type': 'sale',
          'qty': -item.qty,
          'stockBefore': before,
          'stockAfter': after,
          'orderId': orderRef.id,
          'note': 'Penjualan',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      tx.set(orderRef, {
        'ownerId': _uid,
        'items': finalItems.map((e) => e.toMap()).toList(),
        'total': total,
        'paymentMethod': paymentMethod,
        'amountPaid': paid,
        'change': change,
        'status': 'paid',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return OrderReceipt(
        orderId: orderRef.id,
        items: finalItems,
        total: total,
        paymentMethod: paymentMethod,
        amountPaid: paid,
        change: change,
      );
    });
  }
}
