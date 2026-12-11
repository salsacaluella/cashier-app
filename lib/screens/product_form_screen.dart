import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/product_service.dart';

class ProductFormScreen extends StatefulWidget {
  final Product? product; // null = tambah baru

  const ProductFormScreen({super.key, this.product});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = ProductService();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _minStockCtrl;
  bool _saving = false;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _categoryCtrl = TextEditingController(text: p?.category ?? '');
    _priceCtrl = TextEditingController(text: p == null ? '' : '${p.price}');
    _stockCtrl = TextEditingController();
    _minStockCtrl = TextEditingController(text: '${p?.minStock ?? 5}');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    super.dispose();
  }

  String? _requiredInt(String? v, String label, {int min = 0}) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return '$label harus berupa angka';
    if (n < min) return '$label minimal $min';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final name = _nameCtrl.text.trim();
      final category = _categoryCtrl.text.trim();
      final price = int.parse(_priceCtrl.text.trim());
      final minStock = int.parse(_minStockCtrl.text.trim());

      if (_isEdit) {
        await _service.updateProduct(
          widget.product!.id,
          name: name,
          category: category,
          price: price,
          minStock: minStock,
        );
      } else {
        await _service.addProduct(
          name: name,
          category: category,
          price: price,
          stock: int.parse(_stockCtrl.text.trim()),
          minStock: minStock,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleActive() async {
    final p = widget.product!;
    setState(() => _saving = true);
    try {
      await _service.setActive(p.id, !p.isActive);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _input(
    TextEditingController c,
    String label, {
    TextInputType? type,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit produk' : 'Tambah produk')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _input(
                _nameCtrl,
                'Nama produk',
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama produk wajib diisi'
                    : null,
              ),
              _input(_categoryCtrl, 'Kategori (opsional)'),
              _input(
                _priceCtrl,
                'Harga (Rp)',
                type: TextInputType.number,
                validator: (v) => _requiredInt(v, 'Harga', min: 1),
              ),
              if (_isEdit)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Stok saat ini: ${p!.stock} (ubah lewat menu "Ubah Stok")',
                  ),
                )
              else
                _input(
                  _stockCtrl,
                  'Stok awal',
                  type: TextInputType.number,
                  validator: (v) => _requiredInt(v, 'Stok awal'),
                ),
              _input(
                _minStockCtrl,
                'Batas stok minimum',
                type: TextInputType.number,
                validator: (v) => _requiredInt(v, 'Batas minimum'),
              ),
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
              if (_isEdit) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _saving ? null : _toggleActive,
                  child: Text(
                    p!.isActive ? 'Nonaktifkan produk' : 'Aktifkan kembali',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
