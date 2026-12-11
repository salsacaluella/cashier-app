import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/product_service.dart';
import '../services/stock_service.dart';

class RestockScreen extends StatefulWidget {
  const RestockScreen({super.key});

  @override
  State<RestockScreen> createState() => _RestockScreenState();
}

class _RestockScreenState extends State<RestockScreen> {
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _stockService = StockService();
  late final Stream<List<Product>> _stream;

  String? _productId;
  bool _isIn = true; // true = barang masuk, false = koreksi (kurang)
  bool _saving = false;

  static const _reasons = [
    'Pecah',
    'Rusak',
    'Kedaluwarsa',
    'Hilang',
    'Salah hitung',
  ];

  @override
  void initState() {
    super.initState();
    _stream = ProductService().watchProducts();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_productId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pilih produk dulu.')));
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final qty = int.parse(_qtyCtrl.text.trim());
      final note = _noteCtrl.text.trim();
      if (_isIn) {
        await _stockService.restock(
          productId: _productId!,
          qty: qty,
          note: note,
        );
      } else {
        await _stockService.reduce(
          productId: _productId!,
          qty: qty,
          reason: note,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Stok diperbarui.')));
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah Stok')),
      body: StreamBuilder<List<Product>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final products = snapshot.data!.where((p) => p.isActive).toList();
          if (products.isEmpty) {
            return const Center(
              child: Text('Belum ada produk. Tambah produk dulu.'),
            );
          }

          Product? selected;
          for (final p in products) {
            if (p.id == _productId) selected = p;
          }
          final qty = int.tryParse(_qtyCtrl.text.trim());
          int? after;
          if (selected != null && qty != null && qty > 0) {
            after = _isIn ? selected.stock + qty : selected.stock - qty;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Barang masuk'),
                        icon: Icon(Icons.add),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('Koreksi (kurang)'),
                        icon: Icon(Icons.remove),
                      ),
                    ],
                    selected: {_isIn},
                    onSelectionChanged: (s) => setState(() => _isIn = s.first),
                  ),
                  const SizedBox(height: 20),
                  DropdownMenu<String>(
                    label: const Text('Produk'),
                    expandedInsets: EdgeInsets.zero,
                    dropdownMenuEntries: [
                      for (final p in products)
                        DropdownMenuEntry(value: p.id, label: p.name),
                    ],
                    onSelected: (v) => setState(() => _productId = v),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final n = int.tryParse((v ?? '').trim());
                      if (n == null || n <= 0) {
                        return 'Masukkan jumlah lebih dari 0';
                      }
                      return null;
                    },
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      after == null
                          ? 'Stok saat ini: ${selected.stock}'
                          : 'Stok: ${selected.stock} → $after',
                      style: TextStyle(
                        color: (after != null && after < 0) ? Colors.red : null,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      labelText: _isIn
                          ? 'Catatan (opsional)'
                          : 'Alasan koreksi',
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (!_isIn && (v == null || v.trim().isEmpty)) {
                        return 'Alasan koreksi wajib diisi';
                      }
                      return null;
                    },
                  ),
                  if (!_isIn) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final r in _reasons)
                          ActionChip(
                            label: Text(r),
                            onPressed: () => setState(() => _noteCtrl.text = r),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
