import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'order_service.dart';
import 'orders_database.dart';
import 'seed_data.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SeedData.insertProducts();
  runApp(const OrdersApp());
}

class OrdersApp extends StatelessWidget {
  const OrdersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Orders Demo',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const OrdersPage(),
    );
  }
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final OrderService _service = OrderService();
  int? _lastOrderId;
  String _output = "";
  String? _lastOrderStatus;

  Future<void> _cancelOrder() async {
    if (_lastOrderId == null) return;
    final result = await _service.cancelOrder(_lastOrderId!);
    setState(() {
      if (result) {
        _lastOrderStatus = "cancelled";
        _output = "Замовлення $_lastOrderId скасовано";
      } else {
        _output = "Помилка скасування замовлення";
      }
    });
  }

  Future<void> _completeOrder() async {
    if (_lastOrderId == null) return;
    await _service.completeOrder(_lastOrderId!);
    setState(() {
      _lastOrderStatus = "completed";
      _output = "Замовлення $_lastOrderId позначено як виконане";
    });
  }

  Future<void> _showRestockMenu() async {
    final products = await _service.getAllProductStocks();
    int? selectedProductId;
    int quantity = 1;
    String? errorMessage;

    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Поповнення запасів товару'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<int>(
                    hint: const Text('Виберіть товар'),
                    value: selectedProductId,
                    items: products.map((p) {
                      return DropdownMenuItem<int>(
                        value: p['id'] as int,
                        child: Text("${p['name']} (залишок: ${p['stock']})"),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        selectedProductId = value;
                        errorMessage = null;
                      });
                    },
                  ),
                  TextField(
                    decoration: const InputDecoration(labelText: 'Кількість'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (val) {
                      quantity = int.tryParse(val) ?? 1;
                    },
                  ),
                  if (errorMessage != null)
                    Text(errorMessage!, style: const TextStyle(color: Colors.red)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Скасувати'),
                ),
                TextButton(
                  onPressed: () async {
                    if (selectedProductId == null) {
                      setState(() {
                        errorMessage = "Треба спочатку вибрати товар";
                      });
                      return;
                    }
                    await _service.restockProduct(selectedProductId!, quantity);
                    Navigator.pop(context);
                    setState(() {
                      _output =
                      "Товар $selectedProductId поповнено на $quantity одиниць";
                    });
                  },
                  child: const Text('Поповнити'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showSalesStats() async {
    final stats = await _service.getSalesStats();
    final orders = stats['orders'] as Map<String, Object?>;

    setState(() {
      _output = '''
      Дохід: ${stats['revenue']} грн
      Всього замовлень: ${orders['total']}
      Надіслано: ${orders['pending']}
      Виконано: ${orders['completed']}
      Скасовано: ${orders['cancelled']}
      ''';
      });
    }

  Future<void> _showCreateOrderDialog() async {
    final products = await _service.getAllProductStocks();
    int? selectedProductId;
    int quantity = 1;
    String? errorMessage;

    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Створити замовлення'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<int>(
                    hint: const Text('Виберіть товар'),
                    value: selectedProductId,
                    items: products.map((p) {
                      return DropdownMenuItem<int>(
                        value: p['id'] as int,
                        child: Text("${p['name']} (залишок: ${p['stock']})"),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        selectedProductId = value;
                        errorMessage = null;
                      });
                    },
                  ),
                  TextField(
                    decoration: const InputDecoration(labelText: 'Кількість'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (val) {
                      quantity = int.tryParse(val) ?? 1;
                    },
                  ),
                  if (errorMessage != null)
                    Text(errorMessage!, style: const TextStyle(color: Colors.red)),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Скасувати'),
                ),
                TextButton(
                  onPressed: () async {
                    if (selectedProductId == null) {
                      setState(() {
                        errorMessage = "Треба спочатку вибрати товар";
                      });
                      return;
                    }

                    final orderId = await _service.createOrder(
                      1,
                      [OrderItemRequest(productId: selectedProductId!, quantity: quantity)],
                    );

                    this.setState(() {
                      _lastOrderId = orderId;
                      _lastOrderStatus = "pending";
                      _output = orderId != null
                          ? "Створено замовлення: $orderId"
                          : "Помилка створення замовлення";
                    });

                    Navigator.pop(context);
                  },
                  child: const Text('Створити'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showTopProducts() async {
    final products = await _service.getTopProducts(3);

    if (products.isEmpty) {
      setState(() {
        _output = "Ще немає виконаних замовлень";
      });
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln("Лідери продажу:");

    for (var product in products) {
      buffer.writeln(
          "- ${product['name']} (ID: ${product['id']}) — Продано: ${product['totalSold']}");
    }

    setState(() {
      _output = buffer.toString();
    });
  }

  Future<void> _showOrdersDialog() async {
    final orders = await _service.getAllOrders();

    if (orders.isEmpty) {
      setState(() {
        _output = "Поки що немає замовлень";
      });
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Замовлення'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: orders.length,
              itemBuilder: (context, index) {
                final order = orders[index];
                return ListTile(
                  title: Text("Замовлення #${order['id']}"),
                  subtitle: Text("Статус: ${order['status']} | Всього: ${order['totalAmount']}"),
                  onTap: () async {
                    final details =
                    await _service.getOrderDetails(order['id'] as int);
                    if (details != null) {
                      final o = details['order'] as Map<String, Object?>;
                      final items =
                      details['items'] as List<Map<String, Object?>>;
                      final buffer = StringBuffer();
                      buffer.writeln("Замовлення ID: ${o['id']}");
                      buffer.writeln("Клієнт ID: ${o['userId']}");
                      buffer.writeln("Загальна сума: ${o['totalAmount']} грн");
                      buffer.writeln("Статус: ${o['status']}");
                      buffer.writeln("Створено: ${o['createdAt']}");
                      buffer.writeln("Кількість предметів: ${o['itemsCount']}");
                      buffer.writeln("\nПредмети:");
                      for (var item in items) {
                        buffer.writeln(
                            "- ${item['productName']} (x${item['quantity']}) @ ${item['price']} each");
                      }
                      setState(() {
                        _output = buffer.toString();
                      });
                    }
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Закрити'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Orders Demo')),
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(onPressed: _showCreateOrderDialog, child: const Text('Створити замовлення')),
              if (_lastOrderId != null && _lastOrderStatus == "pending")
                ElevatedButton(onPressed: _cancelOrder, child: const Text('Скасувати останнє замовлення')),
              if (_lastOrderId != null && _lastOrderStatus == "pending")
                ElevatedButton(onPressed: _completeOrder, child: const Text('Виконати останнє замовлення')),
              ElevatedButton(onPressed: _showRestockMenu, child: const Text('Поповнити запас продуктів')),
              ElevatedButton(
                onPressed: () async {
                  final stocks = await _service.getAllProductStocks();
                  if (stocks.isEmpty) {
                    setState(() {
                      _output = "На складі немає товарів";
                    });
                    return;
                  }

                  final buffer = StringBuffer("Залишки товарів:\n");
                  for (var product in stocks) {
                    buffer.writeln(
                        "${product['name']} (ID: ${product['id']}): ${product['stock']} одиниць");
                  }
                  setState(() {
                    _output = buffer.toString();
                  });
                },
                child: const Text('Перевірити залишки'),
              ),
              ElevatedButton(onPressed: _showSalesStats, child: const Text('Показати статистику продажів')),
              ElevatedButton(onPressed: _showTopProducts, child: const Text('Показати лідерів продажу')),
              ElevatedButton(onPressed: _showOrdersDialog, child: const Text('Показати всі замовлення')),
              const SizedBox(height: 20),
              Text(_output),
              ElevatedButton(
                onPressed: () async {
                  await OrdersDatabase.instance.resetDatabaseTables();
                  setState(() {
                    _output = "Database reset successfully";
                    _lastOrderId = null;
                    _lastOrderStatus = null;
                  });
                },
                child: const Text('Reset Database (DEV)'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}