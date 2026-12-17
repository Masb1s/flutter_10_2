import 'package:flutter/material.dart';
import '../services/order_service.dart';
import 'create_order_screen.dart';
import 'order_details_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final OrderService _service = OrderService();
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  final Set<int> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final orders = await _service.getOrders();
    if (!mounted) return;
    setState(() {
      _orders = orders;
      _loading = false;
      _selectedIds.clear();
    });
  }

  Future<void> _createOrder() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreateOrderScreen()),
    );
    _load();
  }

  Future<void> _batchMark(List<int> ids, String status) async {
    if (ids.isEmpty) return;
    await _service.updateOrdersStatus(ids, status);
    _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Оновлено ${ids.length} замовлень (${status})')),
    );
  }

  Future<void> _deleteCompleted() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Видалити завершені?'),
        content: const Text('Усі замовлення зі статусом completed буде видалено.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Скасувати')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Видалити')),
        ],
      ),
    );
    if (confirmed != true) return;
    final count = await _service.deleteCompletedOrders();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Видалено $count')));
    _load();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'completed':
        return 'Завершено';
      case 'cancelled':
        return 'Скасовано';
      default:
        return 'В очікуванні';
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSelection = _selectedIds.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          hasSelection ? 'Вибрано: ${_selectedIds.length}' : 'Замовлення',
        ),
        actions: [
          if (hasSelection) ...[
            IconButton(
              icon: const Icon(Icons.check_circle),
              tooltip: 'Завершити вибрані',
              onPressed: () => _batchMark(_selectedIds.toList(), 'completed'),
            ),
            IconButton(
              icon: const Icon(Icons.cancel),
              tooltip: 'Скасувати вибрані',
              onPressed: () => _batchMark(_selectedIds.toList(), 'cancelled'),
            ),
          ] else
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'delete_completed') _deleteCompleted();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                    value: 'delete_completed',
                    child: Text('Видалити всі завершені')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? const Center(child: Text('Немає замовлень'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: _orders.length,
                  itemBuilder: (_, i) {
                    final o = _orders[i];
                    final id = o['id'] as int;
                    final status = o['status'] as String;
                    final selected = _selectedIds.contains(id);
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      color: selected
                          ? Theme.of(context).colorScheme.primaryContainer
                          : null,
                      child: ListTile(
                        onLongPress: () {
                          setState(() {
                            if (selected) {
                              _selectedIds.remove(id);
                            } else {
                              _selectedIds.add(id);
                            }
                          });
                        },
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => OrderDetailsScreen(orderId: id),
                            ),
                          );
                          _load();
                        },
                        leading: Icon(Icons.receipt_long,
                            color: _statusColor(status)),
                        title: Text('Замовлення #$id'),
                        subtitle: Text(
                          'Товарів: ${o['itemsCount']} · '
                          '${DateTime.parse(o['createdAt'] as String).toString().substring(0, 16)}',
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${(o['totalAmount'] as num).toStringAsFixed(2)} ₴',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Chip(
                              label: Text(
                                _statusLabel(status),
                                style: const TextStyle(fontSize: 11),
                              ),
                              backgroundColor:
                                  _statusColor(status).withOpacity(0.2),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createOrder,
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Створити'),
      ),
    );
  }
}