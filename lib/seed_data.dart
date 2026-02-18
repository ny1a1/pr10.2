import 'package:sqflite/sqflite.dart';
import 'orders_database.dart';

class SeedData {
  static Future<void> insertProducts() async {
    final db = await OrdersDatabase.instance.database;
    final count = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM products')
    );
    if (count == 0) {
      await db.insert('products', {'name': 'Laptop', 'price': 1200.0, 'stock': 50});
      await db.insert('products', {'name': 'Smartphone', 'price': 800.0, 'stock': 50});
      await db.insert('products', {'name': 'Headphones', 'price': 150.0, 'stock': 50});
    }
  }
}