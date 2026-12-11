import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/product_service.dart';
import '../utils/format.dart';
import 'product_form_screen.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final _service = ProductService();
  late final Stream<List<Product>> _stream;
  bool _showInactive = false;

  @override
  void initState() {
    super.initState();
    _stream = _service.watchProducts();
  }

  void _open([Product? product]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductFormScreen(product: product)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          IconButton(
            tooltip: 'Tampilkan produk nonaktif',
            icon: Icon(_showInactive ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _showInactive = !_showInactive),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: StreamBuilder<List<Product>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final products = snapshot.data!
              .where((p) => _showInactive || p.isActive)
              .toList();
          if (products.isEmpty) {
            return const Center(child: Text('Belum ada produk. Tekan Tambah.'));
          }
          return ListView.separated(
            itemCount: products.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final p = products[i];
              return ListTile(
                title: Text(
                  p.name,
                  style: TextStyle(color: p.isActive ? null : Colors.grey),
                ),
                subtitle: Text(
                  '${p.category.isEmpty ? '-' : p.category} • ${rupiah(p.price)}'
                  '${p.isActive ? '' : ' • Nonaktif'}',
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Stok ${p.stock}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: p.isLowStock ? Colors.red : null,
                      ),
                    ),
                    if (p.isLowStock)
                      const Text(
                        'Stok rendah',
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      ),
                  ],
                ),
                onTap: () => _open(p),
              );
            },
          );
        },
      ),
    );
  }
}
