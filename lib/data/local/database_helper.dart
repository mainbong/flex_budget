import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../../core/utils/budget_calculator.dart' as model;

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('flex_budget.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async {
    // 1. Income Table (For monthly fixed income)
    await db.execute('''
      CREATE TABLE income (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        payday INTEGER NOT NULL
      )
    ''');

    // 2. Fixed Expenses Table
    await db.execute('''
      CREATE TABLE fixed_expenses (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        amount REAL NOT NULL,
        day_of_month INTEGER NOT NULL
      )
    ''');

    // 3. Transactions Table (For daily variable spending)
    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        category TEXT NOT NULL,
        memo TEXT NOT NULL
      )
    ''');
  }

  // --- INCOME CRUD ---

  Future<int> setIncome(model.FixedExpense income) async {
    final db = await instance.database;
    // We only support one monthly income setting for simplicity,
    // so we clear previous and insert the new one.
    await db.delete('income');
    return await db.insert('income', {
      'id': income.id,
      'amount': income.amount,
      'payday': income.dayOfMonth,
    });
  }

  Future<model.FixedExpense?> getIncome() async {
    final db = await instance.database;
    final maps = await db.query('income');

    if (maps.isEmpty) return null;

    final map = maps.first;
    return model.FixedExpense(
      id: map['id'] as String,
      name: 'Monthly Income',
      amount: map['amount'] as double,
      dayOfMonth: map['payday'] as int,
    );
  }

  // --- FIXED EXPENSES CRUD ---

  Future<int> insertFixedExpense(model.FixedExpense expense) async {
    final db = await instance.database;
    return await db.insert('fixed_expenses', {
      'id': expense.id,
      'name': expense.name,
      'amount': expense.amount,
      'day_of_month': expense.dayOfMonth,
    });
  }

  Future<List<model.FixedExpense>> getFixedExpenses() async {
    final db = await instance.database;
    final maps = await db.query('fixed_expenses', orderBy: 'day_of_month ASC');

    return List.generate(maps.length, (i) {
      return model.FixedExpense(
        id: maps[i]['id'] as String,
        name: maps[i]['name'] as String,
        amount: maps[i]['amount'] as double,
        dayOfMonth: maps[i]['day_of_month'] as int,
      );
    });
  }

  Future<int> updateFixedExpense(model.FixedExpense expense) async {
    final db = await instance.database;
    return await db.update(
      'fixed_expenses',
      {
        'name': expense.name,
        'amount': expense.amount,
        'day_of_month': expense.dayOfMonth,
      },
      where: 'id = ?',
      whereArgs: [expense.id],
    );
  }

  Future<int> deleteFixedExpense(String id) async {
    final db = await instance.database;
    return await db.delete(
      'fixed_expenses',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- TRANSACTIONS CRUD ---

  Future<int> insertTransaction(model.Transaction tx) async {
    final db = await instance.database;
    return await db.insert('transactions', {
      'id': tx.id,
      'amount': tx.amount,
      'date': tx.date.toIso8601String(),
      'category': tx.category,
      'memo': tx.memo,
    });
  }

  Future<List<model.Transaction>> getTransactionsForMonth(int year, int month) async {
    final db = await instance.database;

    // Build date boundaries: e.g. '2026-06-01T00:00:00.000' to '2026-06-30T23:59:59.999'
    final startDate = DateTime(year, month, 1).toIso8601String();
    final endDate = DateTime(year, month + 1, 0, 23, 59, 59, 999).toIso8601String();

    final maps = await db.query(
      'transactions',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date DESC',
    );

    return List.generate(maps.length, (i) {
      return model.Transaction(
        id: maps[i]['id'] as String,
        amount: maps[i]['amount'] as double,
        date: DateTime.parse(maps[i]['date'] as String),
        category: maps[i]['category'] as String,
        memo: maps[i]['memo'] as String,
      );
    });
  }

  Future<int> updateTransaction(model.Transaction tx) async {
    final db = await instance.database;
    return await db.update(
      'transactions',
      {
        'amount': tx.amount,
        'date': tx.date.toIso8601String(),
        'category': tx.category,
        'memo': tx.memo,
      },
      where: 'id = ?',
      whereArgs: [tx.id],
    );
  }

  Future<int> deleteTransaction(String id) async {
    final db = await instance.database;
    return await db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}
