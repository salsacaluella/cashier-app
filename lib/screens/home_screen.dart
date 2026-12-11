import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'cashier_screen.dart';
import 'chat_screen.dart'; // BARU
import 'product_list_screen.dart';
import 'restock_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> _editProfil(
    BuildContext context,
    String name,
    String storeName,
  ) async {
    final auth = AuthService();
    final nameCtrl = TextEditingController(text: name);
    final storeCtrl = TextEditingController(text: storeName);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama panggilan',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: storeCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama toko',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final n = nameCtrl.text.trim();
              final s = storeCtrl.text.trim();
              if (n.isEmpty || s.isEmpty) return;
              await auth.updateProfile(name: n, storeName: s);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();

    return StreamBuilder<Map<String, dynamic>?>(
      stream: auth.profileStream(),
      builder: (context, snapshot) {
        final data = snapshot.data;
        final name = (data?['name'] ?? '').toString().trim();
        final storeName = (data?['storeName'] ?? '').toString().trim();

        final panggilan = name.isEmpty ? 'Pengguna' : name.split(' ').first;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Beranda'),
            actions: [
              IconButton(
                icon: const Icon(Icons.person),
                onPressed: () => _editProfil(context, name, storeName),
              ),
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: () => auth.logout(),
              ),
            ],
          ),
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Halo, $panggilan'),
                const SizedBox(height: 4),
                Text(storeName.isEmpty ? '(Nama toko belum diisi)' : storeName),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CashierScreen()),
                  ),
                  icon: const Icon(Icons.point_of_sale),
                  label: const Text('Kasir'),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  // BARU
                  onPressed: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const ChatScreen())),
                  icon: const Icon(Icons.smart_toy),
                  label: const Text('Asisten AI'),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ProductListScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.inventory_2),
                  label: const Text('Kelola Produk'),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RestockScreen()),
                  ),
                  icon: const Icon(Icons.swap_vert),
                  label: const Text('Ubah Stok'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
