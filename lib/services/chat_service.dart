import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/format.dart';

class ChatMessage {
  final bool fromUser;
  final String text;
  final bool isError;

  const ChatMessage({
    required this.fromUser,
    required this.text,
    this.isError = false,
  });
}

class ChatService {
  /// Kalau muncul error "model not found", ganti nama ini dengan model
  /// Flash terbaru dari halaman Models di dokumentasi Firebase AI Logic.
  static const String _modelName = 'gemini-3.6-flash';

  static const String _systemPrompt = '''
Kamu adalah asisten operasional untuk pemilik toko UMKM di aplikasi kasir.
Aturan:
1. Jawab HANYA berdasarkan "DATA TOKO" yang diberikan di pesan. Jangan mengarang angka, produk, atau tanggal.
2. Jika data yang diminta tidak ada di DATA TOKO, katakan bahwa datanya tidak tersedia.
3. Pakai angka yang sudah tertulis di DATA TOKO. Jangan menghitung ulang total besar sendiri.
4. Kamu hanya memberi informasi dan saran dasar. Kamu TIDAK bisa mengubah stok, mengonfirmasi transaksi, atau mengubah data apa pun. Jika diminta, jelaskan bahwa perubahan dilakukan pemilik lewat menu Ubah Stok atau Kasir.
5. Prediksi penjualan akurat belum didukung. Jika ditanya, katakan begitu, lalu beri saran berdasarkan data yang ada.
6. Jawab dalam bahasa Indonesia yang singkat, jelas, dan ramah. Tolak dengan sopan pertanyaan di luar urusan toko.
''';

  late final GenerativeModel _model = FirebaseAI.googleAI().generativeModel(
    model: _modelName,
    systemInstruction: Content.system(_systemPrompt),
  );

  int _n(dynamic v) => (v is num) ? v.toInt() : 0;

  String _date(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';

  /// Mengambil data toko dari Firestore, menghitung angkanya DI KODE
  /// (bukan oleh AI), lalu menyusunnya menjadi teks ringkas untuk Gemini.
  Future<String> buildContext() async {
    final db = FirebaseFirestore.instance;
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final results = await Future.wait([
      db.collection('products').where('ownerId', isEqualTo: uid).get(),
      db.collection('orders').where('ownerId', isEqualTo: uid).get(),
      db.collection('stock_movements').where('ownerId', isEqualTo: uid).get(),
    ]);
    final productsSnap = results[0];
    final ordersSnap = results[1];
    final moveSnap = results[2];

    final now = DateTime.now();
    final startToday = DateTime(now.year, now.month, now.day);
    final start7 = startToday.subtract(const Duration(days: 6));
    final start30 = startToday.subtract(const Duration(days: 29));

    DateTime tsOf(Map<String, dynamic> d) =>
        (d['createdAt'] as Timestamp?)?.toDate() ?? now;

    // ---- Penjualan ----
    var salesToday = 0, trxToday = 0, cashToday = 0, qrisToday = 0;
    var sales7 = 0, trx7 = 0, sales30 = 0, trx30 = 0;
    final qty7 = <String, int>{}, rev7 = <String, int>{};
    final qty30 = <String, int>{}, rev30 = <String, int>{};

    for (final doc in ordersSnap.docs) {
      final o = doc.data();
      if (o['status'] != 'paid') continue;
      final t = tsOf(o);
      if (t.isBefore(start30)) continue;

      final total = _n(o['total']);
      sales30 += total;
      trx30++;
      final in7 = !t.isBefore(start7);
      if (in7) {
        sales7 += total;
        trx7++;
      }
      if (!t.isBefore(startToday)) {
        salesToday += total;
        trxToday++;
        if (o['paymentMethod'] == 'cash') {
          cashToday += total;
        } else {
          qrisToday += total;
        }
      }

      final items = (o['items'] as List?) ?? const [];
      for (final raw in items) {
        final i = Map<String, dynamic>.from(raw as Map);
        final name = (i['name'] ?? '-').toString();
        final q = _n(i['qty']);
        final r = _n(i['subtotal']);
        qty30[name] = (qty30[name] ?? 0) + q;
        rev30[name] = (rev30[name] ?? 0) + r;
        if (in7) {
          qty7[name] = (qty7[name] ?? 0) + q;
          rev7[name] = (rev7[name] ?? 0) + r;
        }
      }
    }

    String topLines(Map<String, int> qty, Map<String, int> rev) {
      if (qty.isEmpty) return '  (belum ada penjualan)';
      final keys = qty.keys.toList()
        ..sort((a, b) => qty[b]!.compareTo(qty[a]!));
      return keys
          .take(5)
          .map((k) => '  - $k: ${qty[k]} terjual, ${rupiah(rev[k] ?? 0)}')
          .join('\n');
    }

    // ---- Riwayat stok ----
    final lastRestock = <String, Map<String, dynamic>>{};
    final adjustments = <Map<String, dynamic>>[];
    for (final doc in moveSnap.docs) {
      final m = doc.data();
      final name = (m['productName'] ?? '-').toString();
      if (m['type'] == 'restock') {
        final prev = lastRestock[name];
        if (prev == null || tsOf(m).isAfter(tsOf(prev))) lastRestock[name] = m;
      } else if (m['type'] == 'adjustment' && !tsOf(m).isBefore(start30)) {
        adjustments.add(m);
      }
    }
    adjustments.sort((a, b) => tsOf(b).compareTo(tsOf(a)));

    // ---- Produk ----
    final products =
        productsSnap.docs
            .map((d) => d.data())
            .where((d) => d['isActive'] != false)
            .toList()
          ..sort(
            (a, b) => (a['name'] ?? '').toString().toLowerCase().compareTo(
              (b['name'] ?? '').toString().toLowerCase(),
            ),
          );

    final buf = StringBuffer();
    buf.writeln('=== DATA TOKO (per ${_date(now)}) ===');
    buf.writeln('');
    buf.writeln('PRODUK AKTIF (${products.length}):');
    final noSales30 = <String>[];
    for (final p in products) {
      final name = (p['name'] ?? '-').toString();
      final stock = _n(p['stock']);
      final min = _n(p['minStock']);
      final low = stock < min;
      final lr = lastRestock[name];
      final lrText = lr == null
          ? 'belum ada'
          : '${_date(tsOf(lr))} (+${_n(lr['qty'])})';
      final cat = (p['category'] ?? '').toString();
      buf.writeln(
        '- $name | kategori: ${cat.isEmpty ? '-' : cat}'
        ' | harga ${rupiah(_n(p['price']))}'
        ' | stok $stock | minimum $min'
        ' | status: ${low ? 'DI BAWAH MINIMUM' : 'aman'}'
        ' | restock terakhir: $lrText',
      );
      if (!qty30.containsKey(name)) noSales30.add(name);
    }
    buf.writeln('');
    buf.writeln(
      'PENJUALAN HARI INI: ${rupiah(salesToday)}, '
      '$trxToday transaksi (tunai ${rupiah(cashToday)}, QRIS ${rupiah(qrisToday)})',
    );
    buf.writeln(
      'PENJUALAN 7 HARI TERAKHIR: ${rupiah(sales7)}, $trx7 transaksi',
    );
    buf.writeln(
      'PENJUALAN 30 HARI TERAKHIR: ${rupiah(sales30)}, $trx30 transaksi',
    );
    buf.writeln('');
    buf.writeln('PRODUK TERLARIS 7 HARI TERAKHIR:');
    buf.writeln(topLines(qty7, rev7));
    buf.writeln('PRODUK TERLARIS 30 HARI TERAKHIR:');
    buf.writeln(topLines(qty30, rev30));
    buf.writeln('');
    buf.writeln(
      'PRODUK TIDAK LAKU 30 HARI TERAKHIR: '
      '${noSales30.isEmpty ? '(tidak ada)' : noSales30.join(', ')}',
    );
    buf.writeln('');
    buf.writeln('KOREKSI STOK 30 HARI TERAKHIR (pecah, rusak, dll):');
    if (adjustments.isEmpty) {
      buf.writeln('  (tidak ada)');
    } else {
      for (final a in adjustments.take(10)) {
        buf.writeln(
          '  - ${_date(tsOf(a))} ${a['productName']}: '
          '${_n(a['qty'])} (alasan: ${a['note']})',
        );
      }
    }
    return buf.toString();
  }

  Future<String> ask(String question, List<ChatMessage> history) async {
    final context = await buildContext();

    final past = history.where((m) => !m.isError).toList();
    final recent = past.length > 6 ? past.sublist(past.length - 6) : past;
    final convo = recent
        .map((m) => '${m.fromUser ? 'Pemilik' : 'Asisten'}: ${m.text}')
        .join('\n');

    final prompt =
        '''
$context

RIWAYAT PERCAKAPAN SEBELUMNYA:
${convo.isEmpty ? '(belum ada)' : convo}

PERTANYAAN PEMILIK TOKO:
$question
''';

    final response = await _model.generateContent([Content.text(prompt)]);
    final text = response.text;
    if (text == null || text.trim().isEmpty) {
      throw Exception('AI tidak memberi jawaban. Coba ulangi pertanyaannya.');
    }
    return text.trim();
  }
}
