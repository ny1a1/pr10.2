import 'orders_database.dart';
import 'package:flutter/foundation.dart';

class OrderItemRequest {
  final int productId;
  final int quantity;
  OrderItemRequest({required this.productId, required this.quantity});
}

class OrderService {
  final OrdersDatabase _db = OrdersDatabase.instance;

  Future<int?> createOrder(int userId, List<OrderItemRequest> items) async {
    final db = await _db.database;
    try {
      return await db.transaction((txn) async {
        for (var item in items) {
          final product = await txn.query('products',
              where: 'id = ?', whereArgs: [item.productId]);
          if (product.isEmpty) throw Exception('Product ${item.productId} not found');
          final stock = product.first['stock'] as int;
          if (stock < item.quantity) throw Exception('Not enough stock for product ${item.productId}');
        }

        double totalAmount = 0;
        for (var item in items) {
          final product = await txn.query('products',
              columns: ['price'], where: 'id = ?', whereArgs: [item.productId]);
          final price = product.first['price'] as double;
          totalAmount += price * item.quantity;
        }

        final orderId = await txn.insert('orders', {
          'userId': userId,
          'totalAmount': totalAmount,
          'status': 'pending',
          'createdAt': DateTime.now().toIso8601String(),
        });

        for (var item in items) {
          final product = await txn.query('products',
              columns: ['price'], where: 'id = ?', whereArgs: [item.productId]);
          final price = product.first['price'] as double;

          await txn.insert('order_items', {
            'orderId': orderId,
            'productId': item.productId,
            'quantity': item.quantity,
            'price': price,
          });

          await txn.rawUpdate(
              'UPDATE products SET stock = stock - ? WHERE id = ?',
              [item.quantity, item.productId]);
        }

        return orderId;
      });
    } catch (e) {
      debugPrint('Error creating order: $e');
      return null;
    }
  }

  Future<bool> cancelOrder(int orderId) async {
    final db = await _db.database;
    try {
      return await db.transaction((txn) async {
        final items = await txn.query('order_items',
            where: 'orderId = ?', whereArgs: [orderId]);

        for (var item in items) {
          await txn.rawUpdate(
              'UPDATE products SET stock = stock + ? WHERE id = ?',
              [item['quantity'], item['productId']]);
        }

        await txn.update('orders', {'status': 'cancelled'},
            where: 'id = ?', whereArgs: [orderId]);
        return true;
      });
    } catch (e) {
      debugPrint('Error cancelling order: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>?> getOrderDetails(int orderId) async {
    final db = await _db.database;
    final orderData = await db.rawQuery('''
      SELECT o.*, COUNT(oi.id) as itemsCount
      FROM orders o
      LEFT JOIN order_items oi ON o.id = oi.orderId
      WHERE o.id = ?
      GROUP BY o.id
    ''', [orderId]);

    if (orderData.isEmpty) return null;

    final items = await db.rawQuery('''
      SELECT oi.*, p.name as productName
      FROM order_items oi
      INNER JOIN products p ON oi.productId = p.id
      WHERE oi.orderId = ?
    ''', [orderId]);

    return {
      'order': orderData.first,
      'items': items,
    };
  }

  Future<Map<String, dynamic>> getSalesStats() async {
    final db = await _db.database;
    final totalRevenue = await db.rawQuery('''
      SELECT SUM(totalAmount) as revenue
      FROM orders
      WHERE status = 'completed'
    ''');

    final ordersCount = await db.rawQuery('''
      SELECT
        COUNT(*) as total,
        SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) as pending,
        SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) as completed,
        SUM(CASE WHEN status = 'cancelled' THEN 1 ELSE 0 END) as cancelled
      FROM orders
    ''');

    return {
      'revenue': totalRevenue.first['revenue'] ?? 0.0,
      'orders': ordersCount.first,
    };
  }

  Future<List<Map<String, dynamic>>> getTopProducts(int limit) async {
    final db = await _db.database;
    return await db.rawQuery('''
      SELECT p.*, SUM(oi.quantity) as totalSold
      FROM products p
      INNER JOIN order_items oi ON p.id = oi.productId
      INNER JOIN orders o ON oi.orderId = o.id
      WHERE o.status = 'completed'
      GROUP BY p.id
      ORDER BY totalSold DESC
      LIMIT ?
    ''', [limit]);
  }

  Future<void> restockProduct(int productId, int quantity) async {
    final db = await OrdersDatabase.instance.database;
    await db.rawUpdate(
      'UPDATE products SET stock = stock + ? WHERE id = ?',
      [quantity, productId],
    );
  }

  Future<void> completeOrder(int orderId) async {
    final db = await _db.database;
    await db.update(
      'orders',
      {'status': 'completed'},
      where: 'id = ?',
      whereArgs: [orderId],
    );
  }

  Future<List<Map<String, dynamic>>> getAllOrders() async {
    final db = await _db.database;
    return await db.query('orders', orderBy: 'createdAt DESC');
  }

  Future<List<Map<String, dynamic>>> getAllProductStocks() async {
    final db = await OrdersDatabase.instance.database;
    return await db.query('products', columns: ['id', 'name', 'stock']);
  }
}