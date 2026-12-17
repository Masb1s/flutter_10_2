import 'package:flutter/material.dart';
import '../models/order_item_request.dart';
import '../services/order_service.dart';

class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({super.key});

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final OrderService _service = OrderService();
  List<Map<String, dynamic>> _products = [];
  final Map<int, int> _quantities = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final products = await _service.getProducts();
    if (!mounted) return;
    setState(() {
      _products =
          products.where((p) => (p['stock'] as int) > 0).toList();
      _loading = false;
    });
  }

  void _changeQty(int productId, int delta, int stock) {
    setState(() {
      final current = _quantities[productId] ?? 0;
      final next = current + delta;
      if (next <= 0) {
        _quantities.remove(productId);
      } else if (next <= stock) {
        _quantities[productId] = next;
      }
    });
  }

  double get _total {
    double total = 0;
    for (final p in _products) {
      final qty = _quantities[p['id'] as int] ?? 0;
      total += qty * (p['price'] as num).toDouble();
    }
    return total;
  }

  Future<void> _create() async {
    if (_quantities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Виберіть хоча б один товар')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final items = _quantities.entries
          .map((e) => OrderItemRequest(
              productId: e.key, quantity: e.value))
          .toList();
      await _service.createOrder(1, items);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Помилка (rollback): $e'),
            backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Нове замовлення')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: _products.length,
                    itemBuilder: (_, i) {
                      final p = _products[i];
                      final id = p['id'] as int;
                      final stock = p['stock'] as int;
                      final qty = _quantities[id] ?? 0;
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: ListTile(
                          title: Text(p['name'] as String),
                          subtitle: Text(
                            '${(p['price'] as num).toStringAsFixed(2)} ₴ · в наявності $stock',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: qty > 0
                                    ? () => _changeQty(id, -1, stock)
                                    : null,
                              ),
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '$qty',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: qty < stock
                                    ? () => _changeQty(id, 1, stock)
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Сума:', style: TextStyle(fontSize: 16)),
                          Text(
                            '${_total.toStringAsFixed(2)} ₴',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _create,
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : const Icon(Icons.check),
                          label: const Text('Створити замовлення'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}