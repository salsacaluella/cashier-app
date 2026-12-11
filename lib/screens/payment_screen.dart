import 'package:flutter/material.dart';

import '../models/order.dart';
import '../services/order_service.dart';
import '../utils/format.dart';

class PaymentScreen extends StatefulWidget {
  final List<CartItem> items;
  final int total;

  const PaymentScreen({super.key, required this.items, required this.total});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _orderService = OrderService();
  final _cashCtrl = TextEditingController();
  String _method = 'cash'; // 'cash' | 'qris'
  bool _saving = false;

  int get _paid => int.tryParse(_cashCtrl.text.trim()) ?? 0;
  int get _change => _paid - widget.total;
  bool get _canConfirm =>
      !_saving && (_method == 'qris' || _paid >= widget.total);

  @override
  void dispose() {
    _cashCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() => _saving = true);
    try {
      final receipt = await _orderService.confirmOrder(
        items: widget.items,
        paymentMethod: _method,
        amountPaid: _method == 'cash' ? _paid : widget.total,
      );
      if (!mounted) return;
      await _showReceipt(receipt);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Pesanan ditolak'),
            content: Text(e.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showReceipt(OrderReceipt r) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Pembayaran berhasil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final i in r.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('${i.name} ×${i.qty}   ${rupiah(i.subtotal)}'),
                ),
              const Divider(),
              Text(
                'Total: ${rupiah(r.total)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text('Metode: ${r.paymentMethod == 'cash' ? 'Tunai' : 'QRIS'}'),
              if (r.paymentMethod == 'cash') ...[
                Text('Diterima: ${rupiah(r.amountPaid)}'),
                Text('Kembalian: ${rupiah(r.change)}'),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Total bayar', style: Theme.of(context).textTheme.bodyLarge),
          Text(
            rupiah(widget.total),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          for (final i in widget.items)
            Text('${i.name} ×${i.qty}   ${rupiah(i.subtotal)}'),
          const SizedBox(height: 24),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'cash',
                label: Text('Tunai'),
                icon: Icon(Icons.payments),
              ),
              ButtonSegment(
                value: 'qris',
                label: Text('QRIS'),
                icon: Icon(Icons.qr_code),
              ),
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() => _method = s.first),
          ),
          const SizedBox(height: 20),
          if (_method == 'cash') ...[
            TextField(
              controller: _cashCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Uang diterima (Rp)',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('Uang pas'),
                  onPressed: () =>
                      setState(() => _cashCtrl.text = widget.total.toString()),
                ),
                for (final v in [20000, 50000, 100000])
                  ActionChip(
                    label: Text(rupiah(v)),
                    onPressed: () =>
                        setState(() => _cashCtrl.text = v.toString()),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _paid == 0
                  ? ''
                  : _change >= 0
                  ? 'Kembalian: ${rupiah(_change)}'
                  : 'Kurang: ${rupiah(-_change)}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _change < 0 ? Colors.red : null,
              ),
            ),
          ] else ...[
            Center(
              child: Image.asset(
                'assets/images/qris.jpeg',
                height: 280,
                errorBuilder: (_, __, ___) => Container(
                  height: 160,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Taruh gambar QRIS di assets/images/qris.png',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Minta pelanggan scan, lalu tekan tombol di bawah setelah '
              'pembayaran masuk. Aplikasi belum bisa memverifikasi pembayaran.',
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _canConfirm ? _confirm : null,
            child: _saving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _method == 'cash'
                        ? 'Konfirmasi pesanan'
                        : 'Sudah dibayar, konfirmasi',
                  ),
          ),
        ],
      ),
    );
  }
}
