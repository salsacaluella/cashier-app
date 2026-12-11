import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../services/product_service.dart';
import '../utils/format.dart';
import 'payment_screen.dart';

class CashierScreen extends StatefulWidget {
  const CashierScreen({super.key});

  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  late final Stream<List<Product>> _stream;
  final _searchCtrl = TextEditingController();
  final Map<String, CartItem> _cart = {}; // kunci = productId
  List<Product> _products = [];
  String _query = '';

  int get _total => _cart.values.fold(0, (s, i) => s + i.subtotal);
  int get _itemCount => _cart.values.fold(0, (s, i) => s + i.qty);

  @override
  void initState() {
    super.initState();
    _stream = ProductService().watchProducts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int _stockOf(String id) {
    for (final p in _products) {
      if (p.id == id) return p.stock;
    }
    return 0;
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _add(Product p) {
    final current = _cart[p.id]?.qty ?? 0;
    if (current + 1 > p.stock) {
      _snack('Stok ${p.name} hanya ${p.stock}.');
      return;
    }
    setState(() {
      _cart[p.id] = CartItem(
        productId: p.id,
        name: p.name,
        price: p.price,
        qty: current + 1,
      );
    });
  }

  void _inc(CartItem item) {
    final stock = _stockOf(item.productId);
    if (item.qty + 1 > stock) {
      _snack('Stok ${item.name} hanya $stock.');
      return;
    }
    setState(() => _cart[item.productId] = item.copyWith(qty: item.qty + 1));
  }

  void _dec(CartItem item) {
    setState(() {
      if (item.qty <= 1) {
        _cart.remove(item.productId);
      } else {
        _cart[item.productId] = item.copyWith(qty: item.qty - 1);
      }
    });
  }

  Future<void> _pay() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            PaymentScreen(items: _cart.values.toList(), total: _total),
      ),
    );
    if (ok == true && mounted) setState(_cart.clear);
  }

  Widget _productList() {
    return StreamBuilder<List<Product>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Gagal memuat: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        _products = snapshot.data!.where((p) => p.isActive).toList();
        final shown = _products
            .where((p) => p.name.toLowerCase().contains(_query))
            .toList();
        if (shown.isEmpty) {
          return const Center(child: Text('Produk tidak ditemukan.'));
        }
        return ListView.separated(
          itemCount: shown.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final p = shown[i];
            final out = p.stock <= 0;
            return ListTile(
              enabled: !out,
              title: Text(p.name),
              subtitle: Text('${rupiah(p.price)} • Stok ${p.stock}'),
              trailing: out
                  ? const Text('Habis', style: TextStyle(color: Colors.red))
                  : const Icon(Icons.add_circle_outline),
              onTap: out ? null : () => _add(p),
            );
          },
        );
      },
    );
  }

  Widget _cartList() {
    if (_cart.isEmpty) {
      return const Center(child: Text('Keranjang kosong. Tap produk di atas.'));
    }
    final items = _cart.values.toList();
    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final item = items[i];
        return ListTile(
          title: Text(item.name),
          subtitle: Text(
            '${rupiah(item.price)} × ${item.qty} = ${rupiah(item.subtotal)}',
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => _dec(item),
              ),
              Text(
                '${item.qty}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () => _inc(item),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kasir')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Cari produk',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(flex: 3, child: _productList()),
          const Divider(height: 1, thickness: 2),
          Expanded(flex: 2, child: _cartList()),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$_itemCount item'),
                        Text(
                          rupiah(_total),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: _cart.isEmpty ? null : _pay,
                    child: const Text('Bayar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
