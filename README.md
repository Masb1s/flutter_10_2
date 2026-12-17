# Практична робота 10 (Частина 2): Система замовлень

## Варіант: 1

## Technology: SQLite (Transactions + Batch)

## Database Schema / Models

### Таблиця `products`

| Поле | Тип | Опис |
|------|-----|------|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Ідентифікатор товару |
| name | TEXT NOT NULL | Назва товару |
| price | REAL NOT NULL | Ціна |
| stock | INTEGER NOT NULL | Залишок на складі |

### Таблиця `orders`

| Поле | Тип | Опис |
|------|-----|------|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Ідентифікатор замовлення |
| userId | INTEGER NOT NULL | ID користувача |
| totalAmount | REAL NOT NULL | Загальна сума |
| status | TEXT NOT NULL | pending / completed / cancelled |
| createdAt | TEXT NOT NULL | Дата створення (ISO 8601) |

### Таблиця `order_items`

| Поле | Тип | Опис |
|------|-----|------|
| id | INTEGER PRIMARY KEY AUTOINCREMENT | Ідентифікатор позиції |
| orderId | INTEGER NOT NULL | FK → orders.id (ON DELETE CASCADE) |
| productId | INTEGER NOT NULL | FK → products.id |
| quantity | INTEGER NOT NULL | Кількість |
| price | REAL NOT NULL | Ціна на момент замовлення |

### Індекси

- `idx_order_user` на `orders(userId)`
- `idx_order_status` на `orders(status)`
- `idx_item_order` на `order_items(orderId)`
- `idx_item_product` на `order_items(productId)`

## Реалізовані функції

- [x] DatabaseHelper (Singleton) з трьома таблицями і foreign keys
- [x] PRAGMA foreign_keys = ON (каскадне видалення)
- [x] CRUD для товарів
- [x] Транзакція `createOrder`: перевірка залишку → підрахунок суми → INSERT order → INSERT order_items → UPDATE stock
- [x] Rollback при помилці (недостатньо товару / товар не знайдено)
- [x] Транзакція `cancelOrder`: повернення товарів на склад + зміна статусу
- [x] Batch операції: `updateOrdersStatus` через `db.batch()`, `deleteCompletedOrders`, `deleteOldOrders`
- [x] UI: список товарів, список замовлень, форма створення, деталі замовлення
- [x] Множинний вибір замовлень (long press → batch завершити / скасувати)
- [x] Звіт: деталі замовлення (JOIN order_items + products)
- [x] Звіт: топ-5 продуктів за продажами (INNER JOIN + GROUP BY + ORDER BY)
- [x] Статистика: дохід по завершених, кількість по статусах (CASE WHEN)
- [x] Обробка помилок через try-catch + SnackBar

## Складні запити / Алгоритми

### 1. Транзакція створення замовлення

```dart
Future<int> createOrder(int userId, List<OrderItemRequest> items) async {
  final db = await _db.database;
  return await db.transaction((txn) async {
    for (final item in items) {
      final rows = await txn.query('products',
          columns: ['price', 'stock'], where: 'id = ?', whereArgs: [item.productId]);
      if (rows.isEmpty) throw Exception('Товар ${item.productId} не знайдено');
      final stock = rows.first['stock'] as int;
      if (stock < item.quantity) throw Exception('Недостатньо товару');
      priceByProduct[item.productId] = (rows.first['price'] as num).toDouble();
    }
    return orderId;
  });
}
```

Якщо будь-який крок кидає виняток — db.transaction автоматично відкочує зміни. UI ловить помилку і показує SnackBar з причиною.

## 2. Скасування замовлення (rollback товарів)

```dart
Future<bool> cancelOrder(int orderId) async {
  return await db.transaction((txn) async {
    final items = await txn.query('order_items',
        where: 'orderId = ?', whereArgs: [orderId]);
    for (final item in items) {
      await txn.rawUpdate(
        'UPDATE products SET stock = stock + ? WHERE id = ?',
        [item['quantity'], item['productId']],
      );
    }
    await txn.update('orders', {'status': 'cancelled'},
        where: 'id = ?', whereArgs: [orderId]);
    return true;
  });
}
```

## 3. Batch операції

```dart
Future<void> updateOrdersStatus(List<int> orderIds, String status) async {
  final db = await _db.database;
  final batch = db.batch();
  for (final id in orderIds) {
    batch.update('orders', {'status': status}, where: 'id = ?', whereArgs: [id]);
  }
  await batch.commit(noResult: true);
}
```
Один commit для N оновлень - швидше і атомарніше, ніж N окремих UPDATE.

## 4. Звіти
```dart
SELECT p.id, p.name,
  SUM(oi.quantity) as totalSold,
  SUM(oi.quantity * oi.price) as revenue
FROM products p
INNER JOIN order_items oi ON p.id = oi.productId
INNER JOIN orders o ON oi.orderId = o.id
WHERE o.status = 'completed'
GROUP BY p.id
ORDER BY totalSold DESC
LIMIT 5;

SELECT
  COUNT(*) as total,
  SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) as pending,
  SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) as completed,
  SUM(CASE WHEN status = 'cancelled' THEN 1 ELSE 0 END) as cancelled
FROM orders;
```

## Виклики та рішення

Rollback при недостатньому залишку
Потрібно, щоб замовлення не створювалося частково, якщо хоча б одного товару не вистачає.
Рішення: перевірка залишку - перший крок у транзакції. Якщо не вистачає - throw Exception. sqflite автоматично робить rollback, жодного часткового запису.

Оновлення stock атомарно з замовленням
Якщо оновлювати stock окремим запитом після створення замовлення - можлива неузгодженість при падінні.
Рішення: UPDATE products SET stock = stock - ? виконується в тій самій транзакції, що й INSERT order. Усе або нічого.

Каскадне видалення order_items
При видаленні замовлення треба прибрати його позиції.
Рішення: ON DELETE CASCADE у зовнішньому ключі order_items => orders + PRAGMA foreign_keys = ON в onConfigure.

Batch для множини замовлень
При множинному виборі треба оновити статус N замовлень.
Рішення: db.batch() + batch.commit(noResult: true) — один commit для всіх UPDATE. Швидше за N окремих викликів.

Підрахунок доходу тільки по завершених
Pending і cancelled не мають враховуватися в revenue.
Рішення: WHERE status = 'completed' + COALESCE(SUM(totalAmount), 0) щоб при порожній таблиці повертало 0, а не null.

Підрахунок статистики по статусах одним запитом
Три окремих COUNT — це три звернення до БД.
Рішення: один запит з SUM(CASE WHEN ... THEN 1 ELSE 0 END) — три статуси за раз.

Сумісність числових типів
SQLite повертає REAL як double або num залежно від платформи.
Рішення: усюди кастую (value as num).toDouble() або (value as num?)?.toInt().

## Декларація використання ШІ

Під час виконання роботи використано інструмент Deepseek.
Мета: отримати структуру проєкту, схему БД і шаблони транзакцій та batch операцій.
Промпт: "Створи Flutter-додаток за варіантом 1 практичної роботи 10 (Частина 2): Система замовлень на SQLite". Також потім "Допоможи на основі цього коду сформувати звіт в README.md"
Згенерований код перевірено, запущено локально, виправлено помилки (касти типів SQLite, rollback при помилках транзакції, batch commit, підрахунок статистики), додано транзакції, batch операції, rollback і звіти - доопрацьовано самостійно.