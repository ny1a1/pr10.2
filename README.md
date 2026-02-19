# Практична робота 10.2: Управління замовленнями та складом
## Варіант: 2
## Technology: SQLite

## Database Schema / Models
### Таблиця `orders`
- `id` INTEGER PRIMARY KEY AUTOINCREMENT
- `userId` INTEGER NOT NULL
- `totalAmount` REAL NOT NULL
- `status` TEXT NOT NULL
- `createdAt` TEXT NOT NULL

### Таблиця `order_items`
- `id` INTEGER PRIMARY KEY AUTOINCREMENT
- `orderId` INTEGER NOT NULL (FOREIGN KEY → orders.id)
- `productId` INTEGER NOT NULL (FOREIGN KEY → products.id)
- `quantity` INTEGER NOT NULL
- `price` REAL NOT NULL

### Таблиця `products`
- `id` INTEGER PRIMARY KEY AUTOINCREMENT
- `name` TEXT NOT NULL
- `price` REAL NOT NULL
- `stock` INTEGER NOT NULL

## Реалізовані функції
- [x] CRUD operations (створення, оновлення, видалення замовлень та товарів)
- [x] Complex queries (отримання замовлень з товарами, перевірка залишків)
- [x] Statistics (топ‑товари, кількість замовлень, залишки на складі)
