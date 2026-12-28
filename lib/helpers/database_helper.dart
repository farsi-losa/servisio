import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/maintenance_models.dart';
import 'date_helper.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('home_care_maintenance.db');
    return _database!;
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _addColumnIfMissing(db, 'items', 'brand', 'TEXT');
      await _addColumnIfMissing(db, 'items', 'other', 'TEXT');
    }
  }

  /// Menambahkan kolom hanya jika belum ada, agar migrasi aman dijalankan
  /// pada database yang tabel items-nya sudah memiliki kolom tersebut.
  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((col) => col['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type;');
    }
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        // Mengaktifkan fitur Foreign Key Cascade di SQLite
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  // Hapus Barang berdasarkan ID (Otomatis menghapus tasks terkait karena ON DELETE CASCADE)
  Future<int> deleteItem(int id) async {
    final db = await instance.database;
    return await db.delete('items', where: 'id = ?', whereArgs: [id]);
  }

  // MEMBUAT TABEL-TABEL
  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        brand TEXT,
        location TEXT,
        photo_path TEXT,
        other TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE maintenance_tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL,
        task_name TEXT NOT NULL,
        interval_months INTEGER NOT NULL,
        next_due_date TEXT NOT NULL,
        FOREIGN KEY (item_id) REFERENCES items (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE service_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        task_id INTEGER NOT NULL,
        service_date TEXT NOT NULL,
        cost REAL DEFAULT 0,
        notes TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (task_id) REFERENCES maintenance_tasks (id) ON DELETE CASCADE
      )
    ''');

    // Insert Default Categories
    await db.rawInsert(
      "INSERT INTO categories (name) VALUES ('Elektronik'), ('Kendaraan'), ('Dapur'), ('Plumbing')",
    );
  }

  // ==========================================
  // OPERASI CRUD: CATEGORIES
  // ==========================================
  Future<int> insertCategory(Category category) async {
    final db = await instance.database;
    return await db.insert('categories', category.toMap());
  }

  /// Cek apakah nama kategori sudah dipakai (opsional: abaikan [excludeId]
  /// untuk keperluan edit).
  Future<bool> isCategoryNameTaken(String name, {int? excludeId}) async {
    final db = await instance.database;
    final result = await db.query(
      'categories',
      columns: ['id'],
      where: excludeId == null ? 'name = ?' : 'name = ? AND id != ?',
      whereArgs: excludeId == null ? [name] : [name, excludeId],
    );
    return result.isNotEmpty;
  }

  Future<List<Category>> getCategories() async {
    final db = await instance.database;
    final result = await db.query('categories', orderBy: 'name ASC');
    return result.map((map) => Category.fromMap(map)).toList();
  }

  Future<int> updateCategory(Category category) async {
    final db = await instance.database;
    return await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  // Cek apakah ada barang yang menggunakan categoryId ini
  Future<int> getItemCountByCategory(int categoryId) async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM items WHERE category_id = ?',
      [categoryId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Mengambil jumlah barang per kategori dalam satu query (GROUP BY).
  /// Mengembalikan map `categoryId -> jumlah item`.
  Future<Map<int, int>> getCategoryItemCounts() async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT category_id, COUNT(*) AS total FROM items GROUP BY category_id',
    );
    return {
      for (final row in result)
        row['category_id'] as int: row['total'] as int,
    };
  }

  Future<int> deleteCategory(int id) async {
    final db = await instance.database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // OPERASI CRUD: ITEMS
  // ==========================================
  Future<int> insertItem(Item item) async {
    final db = await instance.database;
    return await db.insert('items', item.toMap());
  }

  /// BARU: Menambah 1 Item beserta BANYAK Task sekaligus secara aman (Transaction)
  Future<int> insertItemWithTasks(
    Item item,
    List<MaintenanceTask> tasks,
  ) async {
    final db = await instance.database;
    return await db.transaction((txn) async {
      // 1. Insert Item
      final itemId = await txn.insert('items', item.toMap());

      // 2. Insert semua task dengan itemId yang baru didapat
      for (var task in tasks) {
        final taskMap = task.toMap();
        taskMap['item_id'] = itemId;
        await txn.insert('maintenance_tasks', taskMap);
      }

      return itemId;
    });
  }

  Future<List<Item>> getItemsByCategory(int categoryId) async {
    final db = await instance.database;
    final result = await db.query(
      'items',
      where: 'category_id = ?',
      whereArgs: [categoryId],
      orderBy: 'id DESC',
    );
    return result.map((map) => Item.fromMap(map)).toList();
  }

  Future<List<Item>> getAllItems() async {
    final db = await instance.database;
    final result = await db.query('items', orderBy: 'id DESC');
    return result.map((map) => Item.fromMap(map)).toList();
  }

  /// BARU: Ambil 1 Item lengkap beserta seluruh daftar MaintenanceTask miliknya
  Future<Item?> getItemWithTasks(int itemId) async {
    final db = await instance.database;

    final itemMaps = await db.query(
      'items',
      where: 'id = ?',
      whereArgs: [itemId],
    );

    if (itemMaps.isEmpty) return null;

    final taskMaps = await db.query(
      'maintenance_tasks',
      where: 'item_id = ?',
      whereArgs: [itemId],
      orderBy: 'next_due_date ASC', // Diurutkan dari jadwal terdekat
    );

    final tasks = taskMaps.map((map) => MaintenanceTask.fromMap(map)).toList();

    return Item.fromMap(itemMaps.first, tasks: tasks);
  }

  /// BARU: Ambil SELURUH Item beserta daftar MaintenanceTask masing-masing
  Future<List<Item>> getAllItemsWithTasks() async {
    final db = await instance.database;

    final itemMaps = await db.query('items', orderBy: 'id DESC');
    List<Item> itemsWithTasks = [];

    for (var map in itemMaps) {
      final itemId = map['id'] as int;
      final taskMaps = await db.query(
        'maintenance_tasks',
        where: 'item_id = ?',
        whereArgs: [itemId],
        orderBy: 'next_due_date ASC',
      );

      final tasks =
          taskMaps.map((taskMap) => MaintenanceTask.fromMap(taskMap)).toList();
      itemsWithTasks.add(Item.fromMap(map, tasks: tasks));
    }

    return itemsWithTasks;
  }

  Future<int> updateItem(Item item) async {
    final db = await instance.database;
    return await db.update(
      'items',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  // ==========================================
  // OPERASI CRUD: MAINTENANCE TASKS
  // ==========================================
  Future<int> insertTask(MaintenanceTask task) async {
    final db = await instance.database;
    print('Inserting task: ${task.toMap()}'); // Debugging line
    return await db.insert('maintenance_tasks', task.toMap());
  }

  Future<List<MaintenanceTask>> getTasksByItem(int itemId) async {
    final db = await instance.database;
    final result = await db.query(
      'maintenance_tasks',
      where: 'item_id = ?',
      whereArgs: [itemId],
      orderBy: 'next_due_date ASC',
    );
    return result.map((map) => MaintenanceTask.fromMap(map)).toList();
  }

  Future<int> updateTask(MaintenanceTask task) async {
    final db = await instance.database;
    return await db.update(
      'maintenance_tasks',
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<int> deleteTask(int taskId) async {
    final db = await instance.database;
    return await db.delete(
      'maintenance_tasks',
      where: 'id = ?',
      whereArgs: [taskId],
    );
  }

  // ==========================================
  // OPERASI EXECUTE MAINTENANCE & LOG HISTORI
  // ==========================================
  // Fungsi ini dipanggil saat user menekan "Tandai Selesai Servis"
  Future<void> completeTaskAndLog({
    required MaintenanceTask task,
    required String serviceDate,
    required double cost,
    String? notes,
  }) async {
    final db = await instance.database;

    // 1. Simpan ke Riwayat (service_logs)
    final log = ServiceLog(
      taskId: task.id!,
      serviceDate: serviceDate,
      cost: cost,
      notes: notes,
    );
    await db.insert('service_logs', log.toMap());

    // 2. Hitung tanggal next_due_date berikutnya berdasarkan interval bulan
    DateTime currentDueDate = DateTime.parse(serviceDate);
    DateTime newDueDate = addMonthsClamped(
      currentDueDate,
      task.intervalMonths,
    );
    String formattedNextDueDate = newDueDate.toIso8601String().split('T')[0];

    // 3. Update tanggal servis berikutnya pada tabel maintenance_tasks
    await db.update(
      'maintenance_tasks',
      {'next_due_date': formattedNextDueDate},
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  // Ambil semua histori servis berdasarkan Task ID
  Future<List<ServiceLog>> getServiceLogsByTask(int taskId) async {
    final db = await instance.database;
    final result = await db.query(
      'service_logs',
      where: 'task_id = ?',
      whereArgs: [taskId],
      orderBy: 'service_date DESC',
    );
    return result.map((map) => ServiceLog.fromMap(map)).toList();
  }

  /// Memperbarui satu baris histori servis (tanggal, biaya, catatan).
  Future<int> updateServiceLog(ServiceLog log) async {
    final db = await instance.database;
    return await db.update(
      'service_logs',
      {
        'service_date': log.serviceDate,
        'cost': log.cost,
        'notes': log.notes,
      },
      where: 'id = ?',
      whereArgs: [log.id],
    );
  }

  /// Menghapus satu baris histori servis.
  Future<int> deleteServiceLog(int logId) async {
    final db = await instance.database;
    return await db.delete(
      'service_logs',
      where: 'id = ?',
      whereArgs: [logId],
    );
  }
}
