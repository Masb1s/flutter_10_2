import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/order_service.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final OrderService _service = OrderService();
  List<Map<String, dynamic>> _products = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final products = await _service.getProducts();
    if (!mounted) return;
    setState(() {
      _products = products;
      _loading = false;
    });
  }

  Future<void> _showAddDialog() async {
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Новий товар'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Назва'),
            ),
            TextField(
              controller: priceCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Ціна'),
            ),
            TextField(
              controller: stockCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Кількість'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Скасувати')),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final price =
                  double.tryParse(priceCtrl.text.trim().replaceAll(',', '.'));
              final stock = int.tryParse(stockCtrl.text.trim());
              if (name.isEmpty || price == null || stock == null) return;
              await _service.insertProduct(name, price, stock);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Додати'),
          ),
        ],
      ),
    );
    _load();
  }

  Future<void> _editStock(Map<String, dynamic> product) async {
    final stockCtrl =
        TextEditingController(text: product['stock'].toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Змінити залишок: ${product['name']}'),
        content: TextField(
          controller: stockCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Новий залишок'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Скасувати')),
          FilledButton(
            onPressed: () async {
              final stock = int.tryParse(stockCtrl.text.trim());
              if (stock == null) return;
              await _service.updateStock(product['id'] as int, stock);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Зберегти'),
          ),
        ],
      ),
    );
    _load();
  }

  Future<void> _delete(Map<String, dynamic> product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Видалити товар?'),
        content: Text('"${product['name']}" буде видалено.'),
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
    try {
      await _service.deleteProduct(product['id'] as int);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Не вдалося видалити: $e')));
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Товари'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? const Center(child: Text('Немає товарів'))
              : ListView.builder(
                  itemCount: _products.length,
                  itemBuilder: (_, i) {
                    final p = _products[i];
                    final stock = p['stock'] as int;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: stock > 0
                              ? Colors.green.withOpacity(0.2)
                              : Colors.red.withOpacity(0.2),
                          child: Icon(
                            stock > 0 ? Icons.inventory_2 : Icons.warning_amber,
                            color: stock > 0 ? Colors.green : Colors.red,
                          ),
                        ),
                        title: Text(p['name'] as String),
                        subtitle: Text('Залишок: $stock'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${(p['price'] as num).toStringAsFixed(2)} ₴',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => _editStock(p)),
                            IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(p)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('Товар'),
      ),
    );
  }
}