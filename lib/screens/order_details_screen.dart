import 'package:flutter/material.dart';
import '../services/order_service.dart';

class OrderDetailsScreen extends StatefulWidget {
  final int orderId;
  const OrderDetailsScreen({super.key, required this.orderId});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  final OrderService _service = OrderService();
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final data = await _service.getOrderDetails(widget.orderId);
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _complete() async {
    await _service.completeOrder(widget.orderId);
    _load();
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Скасувати замовлення?'),
        content:
            const Text('Товари буде повернуто на склад (rollback транзакції).'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ні')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Так')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.cancelOrder(widget.orderId);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_data == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Замовлення')),
        body: const Center(child: Text('Замовлення не знайдено')),
      );
    }

    final order = _data!['order'] as Map<String, dynamic>;
    final items = (_data!['items'] as List).cast<Map<String, dynamic>>();
    final status = order['status'] as String;
    final total = (order['totalAmount'] as num).toDouble();

    return Scaffold(
      appBar: AppBar(title: Text('Замовлення #${widget.orderId}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Статус: $status',
                      style: const TextStyle(fontSize: 16)),
                  const SizedBox(height: 8),
                  Text(
                    'Дата: ${DateTime.parse(order['createdAt'] as String).toString().substring(0, 16)}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Сума: ${total.toStringAsFixed(2)} ₴',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Товари',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...items.map((it) {
            final qty = it['quantity'] as int;
            final price = (it['price'] as num).toDouble();
            return Card(
              child: ListTile(
                title: Text(it['productName'] as String),
                subtitle: Text('$qty × ${price.toStringAsFixed(2)} ₴'),
                trailing: Text(
                  '${(qty * price).toStringAsFixed(2)} ₴',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            );
          }),
          const SizedBox(height: 24),
          if (status == 'pending') ...[
            FilledButton.icon(
              onPressed: _complete,
              icon: const Icon(Icons.check_circle),
              label: const Text('Завершити'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _cancel,
              icon: const Icon(Icons.cancel),
              label: const Text('Скасувати (rollback)'),
            ),
          ],
        ],
      ),
    );
  }
}