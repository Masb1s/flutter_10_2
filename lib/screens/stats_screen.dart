import 'package:flutter/material.dart';
import '../services/order_service.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final OrderService _service = OrderService();
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _topProducts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final stats = await _service.getSalesStats();
    final top = await _service.getTopProducts(5);
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _topProducts = top;
      _loading = false;
    });
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(value,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final revenue = (_stats['revenue'] as num?)?.toDouble() ?? 0.0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Text('Загальний дохід',
                      style: TextStyle(fontSize: 14)),
                  const SizedBox(height: 8),
                  Text(
                    '${revenue.toStringAsFixed(2)} ₴',
                    style: const TextStyle(
                        fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                  const Text('(тільки завершені замовлення)',
                      style: TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _statCard('Всього', '${_stats['total']}',
                    Icons.receipt_long, Colors.blue),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statCard('В очікуванні', '${_stats['pending']}',
                    Icons.hourglass_empty, Colors.orange),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _statCard('Завершено', '${_stats['completed']}',
                    Icons.check_circle, Colors.green),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _statCard('Скасовано', '${_stats['cancelled']}',
                    Icons.cancel, Colors.red),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Топ-5 продуктів',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_topProducts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Ще немає завершених замовлень'),
            )
          else
            ..._topProducts.asMap().entries.map((e) {
              final i = e.key + 1;
              final p = e.value;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text('$i')),
                  title: Text(p['name'] as String),
                  subtitle: Text('Продано: ${p['totalSold']} шт.'),
                  trailing: Text(
                    '${(p['revenue'] as num).toStringAsFixed(2)} ₴',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}