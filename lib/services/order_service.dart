import 'package:sqflite/sqflite.dart';
import '../database/orders_database.dart';
import '../models/order_item_request.dart';

class OrderService {
  final OrdersDatabase _db = OrdersDatabase.instance;

  Future<void> seedIfEmpty() async {
    final db = await _db.database;
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM products'),
        ) ??
        0;
    if (count == 0) {
      final products = [
        {'name': 'Хліб', 'price': 30.0, 'stock': 50},
        {'name': 'Молоко', 'price': 45.0, 'stock': 30},
        {'name': 'Кава', 'price': 180.0, 'stock': 15},
        {'name': 'Чай', 'price': 90.0, 'stock': 25},
        {'name': 'Шоколад', 'price': 60.0, 'stock': 40},
      ];
      for (final p in products) {
        await db.insert('products', p);
      }
    }
  }

  Future<int> insertProduct(String name, double price, int stock) async {
    final db = await _db.database;
    return await db.insert('products', {
      'name': name,
      'price': price,
      'stock': stock,
    });
  }

  Future<List<Map<String, dynamic>>> getProducts() async {
    final db = await _db.database;
    return await db.query('products', orderBy: 'name');
  }

  Future<int> updateStock(int productId, int newStock) async {
    final db = await _db.database;
    return await db.update(
      'products',
      {'stock': newStock},
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  Future<int> deleteProduct(int id) async {
    final db = await _db.database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> createOrder(int userId, List<OrderItemRequest> items) async {
    final db = await _db.database;
    return await db.transaction((txn) async {
      final Map<int, double> priceByProduct = {};
      for (final item in items) {
        final rows = await txn.query(
          'products',
          columns: ['price', 'stock'],
          where: 'id = ?',
          whereArgs: [item.productId],
        );
        if (rows.isEmpty) {
          throw Exception('Товар ${item.productId} не знайдено');
        }
        final stock = rows.first['stock'] as int;
        if (stock < item.quantity) {
          throw Exception(
              'Недостатньо товару ${item.productId} на складі (є $stock, треба ${item.quantity})');
        }
        priceByProduct[item.productId] =
            (rows.first['price'] as num).toDouble();
      }

      double total = 0;
      for (final item in items) {
        total += priceByProduct[item.productId]! * item.quantity;
      }

      final orderId = await txn.insert('orders', {
        'userId': userId,
        'totalAmount': total,
        'status': 'pending',
        'createdAt': DateTime.now().toIso8601String(),
      });

      for (final item in items) {
        await txn.insert('order_items', {
          'orderId': orderId,
          'productId': item.productId,
          'quantity': item.quantity,
          'price': priceByProduct[item.productId],
        });
        await txn.rawUpdate(
          'UPDATE products SET stock = stock - ? WHERE id = ?',
          [item.quantity, item.productId],
        );
      }

      return orderId;
    });
  }

  Future<bool> cancelOrder(int orderId) async {
    final db = await _db.database;
    try {
      return await db.transaction((txn) async {
        final orderRows = await txn.query(
          'orders',
          where: 'id = ?',
          whereArgs: [orderId],
        );
        if (orderRows.isEmpty) return false;
        if (orderRows.first['status'] == 'cancelled') return false;

        final items = await txn.query(
          'order_items',
          where: 'orderId = ?',
          whereArgs: [orderId],
        );
        for (final item in items) {
          await txn.rawUpdate(
            'UPDATE products SET stock = stock + ? WHERE id = ?',
            [item['quantity'], item['productId']],
          );
        }

        await txn.update(
          'orders',
          {'status': 'cancelled'},
          where: 'id = ?',
          whereArgs: [orderId],
        );
        return true;
      });
    } catch (_) {
      return false;
    }
  }

  Future<bool> completeOrder(int orderId) async {
    final db = await _db.database;
    final rows =
        await db.query('orders', where: 'id = ?', whereArgs: [orderId]);
    if (rows.isEmpty) return false;
    if (rows.first['status'] != 'pending') return false;
    final updated = await db.update(
      'orders',
      {'status': 'completed'},
      where: 'id = ?',
      whereArgs: [orderId],
    );
    return updated > 0;
  }

  Future<void> updateOrdersStatus(List<int> orderIds, String status) async {
    final db = await _db.database;
    final batch = db.batch();
    for (final id in orderIds) {
      batch.update(
        'orders',
        {'status': status},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<int> deleteOldOrders(DateTime before) async {
    final db = await _db.database;
    return await db.delete(
      'orders',
      where: 'createdAt < ? AND status = ?',
      whereArgs: [before.toIso8601String(), 'completed'],
    );
  }

  Future<int> deleteCompletedOrders() async {
    final db = await _db.database;
    return await db.delete('orders', where: 'status = ?', whereArgs: ['completed']);
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    final db = await _db.database;
    return await db.rawQuery('''
      SELECT o.*,
        (SELECT COUNT(*) FROM order_items oi WHERE oi.orderId = o.id) as itemsCount
      FROM orders o
      ORDER BY o.createdAt DESC
    ''');
  }

  Future<Map<String, dynamic>?> getOrderDetails(int orderId) async {
    final db = await _db.database;
    final orderRows = await db.rawQuery('''
      SELECT o.*, COUNT(oi.id) as itemsCount
      FROM orders o
      LEFT JOIN order_items oi ON o.id = oi.orderId
      WHERE o.id = ?
      GROUP BY o.id
    ''', [orderId]);
    if (orderRows.isEmpty) return null;

    final items = await db.rawQuery('''
      SELECT oi.*, p.name as productName
      FROM order_items oi
      INNER JOIN products p ON oi.productId = p.id
      WHERE oi.orderId = ?
    ''', [orderId]);

    return {
      'order': orderRows.first,
      'items': items,
    };
  }

  Future<List<Map<String, dynamic>>> getTopProducts(int limit) async {
    final db = await _db.database;
    return await db.rawQuery('''
      SELECT p.id, p.name,
        SUM(oi.quantity) as totalSold,
        SUM(oi.quantity * oi.price) as revenue
      FROM products p
      INNER JOIN order_items oi ON p.id = oi.productId
      INNER JOIN orders o ON oi.orderId = o.id
      WHERE o.status = 'completed'
      GROUP BY p.id
      ORDER BY totalSold DESC
      LIMIT ?
    ''', [limit]);
  }

  Future<Map<String, dynamic>> getSalesStats() async {
    final db = await _db.database;
    final revenueRows = await db.rawQuery('''
      SELECT COALESCE(SUM(totalAmount), 0) as revenue
      FROM orders
      WHERE status = 'completed'
    ''');
    final countsRows = await db.rawQuery('''
      SELECT
        COUNT(*) as total,
        SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) as pending,
        SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) as completed,
        SUM(CASE WHEN status = 'cancelled' THEN 1 ELSE 0 END) as cancelled
      FROM orders
    ''');
    final revenue = (revenueRows.first['revenue'] as num?)?.toDouble() ?? 0.0;
    final counts = countsRows.first;
    return {
      'revenue': revenue,
      'total': (counts['total'] as num?)?.toInt() ?? 0,
      'pending': (counts['pending'] as num?)?.toInt() ?? 0,
      'completed': (counts['completed'] as num?)?.toInt() ?? 0,
      'cancelled': (counts['cancelled'] as num?)?.toInt() ?? 0,
    };
  }
}