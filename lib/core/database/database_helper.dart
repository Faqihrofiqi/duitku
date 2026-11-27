import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../data/models/category_model.dart';
import '../../data/models/debt_model.dart';
import '../../data/models/debt_payment_model.dart';
import '../../data/models/transaction_model.dart';
import '../../data/models/wallet_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('duitku.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      final appDocDir = await getApplicationDocumentsDirectory();
      path = join(appDocDir.path, 'DuitkuApp', filePath);
      final dir = Directory(dirname(path));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, filePath);
    }

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // If no transactions have been created yet, reset initial dummy wallet balances to 0
          final txCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM transactions')) ?? 0;
          if (txCount == 0) {
            await db.rawUpdate('UPDATE wallets SET initial_balance = 0.0, current_balance = 0.0');
          }
        }
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Wallets
    await db.execute('''
      CREATE TABLE wallets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        initial_balance REAL NOT NULL,
        current_balance REAL NOT NULL,
        icon TEXT,
        color INTEGER
      )
    ''');

    // 2. Categories
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon TEXT,
        color INTEGER
      )
    ''');

    // 3. Transactions
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        wallet_id INTEGER NOT NULL,
        category_id INTEGER,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        note TEXT,
        destination_wallet_id INTEGER,
        FOREIGN KEY (wallet_id) REFERENCES wallets (id) ON DELETE CASCADE,
        FOREIGN KEY (destination_wallet_id) REFERENCES wallets (id) ON DELETE SET NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL
      )
    ''');

    // 4. Debts
    await db.execute('''
      CREATE TABLE debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_name TEXT NOT NULL,
        type TEXT NOT NULL,
        total_amount REAL NOT NULL,
        paid_amount REAL NOT NULL DEFAULT 0,
        due_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'unpaid',
        note TEXT
      )
    ''');

    // 5. Debt Payments
    await db.execute('''
      CREATE TABLE debt_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        debt_id INTEGER NOT NULL,
        wallet_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        payment_date TEXT NOT NULL,
        note TEXT,
        FOREIGN KEY (debt_id) REFERENCES debts (id) ON DELETE CASCADE,
        FOREIGN KEY (wallet_id) REFERENCES wallets (id) ON DELETE CASCADE
      )
    ''');

    // Seed Initial Data
    await _seedInitialData(db);
  }

  Future<void> _seedInitialData(Database db) async {
    // Seed Wallets (Clean start with 0 balance)
    await db.insert('wallets', {
      'name': 'Dompet Tunai',
      'type': 'cash',
      'initial_balance': 0.0,
      'current_balance': 0.0,
      'icon': 'payments',
      'color': 0xFF10B981,
    });
    await db.insert('wallets', {
      'name': 'Rekening Bank',
      'type': 'bank',
      'initial_balance': 0.0,
      'current_balance': 0.0,
      'icon': 'account_balance',
      'color': 0xFF3B82F6,
    });

    // Seed Income Categories
    final incomeCats = [
      {'name': 'Gaji / Upah', 'type': 'income', 'icon': 'payments', 'color': 0xFF10B981},
      {'name': 'Usaha / Jualan', 'type': 'income', 'icon': 'store', 'color': 0xFF059669},
      {'name': 'Bonus & Hadiah', 'type': 'income', 'icon': 'redeem', 'color': 0xFF14B8A6},
      {'name': 'Pemasukan Lainnya', 'type': 'income', 'icon': 'trending_up', 'color': 0xFF0EA5E9},
    ];
    for (var cat in incomeCats) {
      await db.insert('categories', cat);
    }

    // Seed Expense Categories
    final expenseCats = [
      {'name': 'Makan & Minum', 'type': 'expense', 'icon': 'restaurant', 'color': 0xFFF97316},
      {'name': 'Belanja Dapur & Rumah', 'type': 'expense', 'icon': 'shopping_bag', 'color': 0xFFEF4444},
      {'name': 'Bensin & Transportasi', 'type': 'expense', 'icon': 'directions_car', 'color': 0xFF3B82F6},
      {'name': 'Tagihan, Listrik & Pulsa', 'type': 'expense', 'icon': 'receipt_long', 'color': 0xFFEAB308},
      {'name': 'Jajan & Hiburan', 'type': 'expense', 'icon': 'sports_esports', 'color': 0xFFEC4899},
      {'name': 'Kesehatan & Obat', 'type': 'expense', 'icon': 'medical_services', 'color': 0xFF06B6D4},
      {'name': 'Pendidikan & Anak', 'type': 'expense', 'icon': 'school', 'color': 0xFF8B5CF6},
      {'name': 'Sedekah & Donasi', 'type': 'expense', 'icon': 'volunteer_activism', 'color': 0xFF10B981},
      {'name': 'Lain-lain', 'type': 'expense', 'icon': 'more_horiz', 'color': 0xFF64748B},
    ];
    for (var cat in expenseCats) {
      await db.insert('categories', cat);
    }
  }

  // ================= WALLET CRUD =================
  Future<List<Wallet>> getWallets() async {
    final db = await instance.database;
    final maps = await db.query('wallets', orderBy: 'id ASC');
    return maps.map((map) => Wallet.fromMap(map)).toList();
  }

  Future<int> insertWallet(Wallet wallet) async {
    final db = await instance.database;
    return await db.insert('wallets', wallet.toMap());
  }

  Future<int> updateWallet(Wallet wallet) async {
    final db = await instance.database;
    return await db.update(
      'wallets',
      wallet.toMap(),
      where: 'id = ?',
      whereArgs: [wallet.id],
    );
  }

  Future<int> deleteWallet(int id) async {
    final db = await instance.database;
    return await db.delete('wallets', where: 'id = ?', whereArgs: [id]);
  }

  // ================= CATEGORY CRUD =================
  Future<List<Category>> getCategories({String? type}) async {
    final db = await instance.database;
    final maps = await db.query(
      'categories',
      where: type != null ? 'type = ?' : null,
      whereArgs: type != null ? [type] : null,
      orderBy: 'name ASC',
    );
    return maps.map((map) => Category.fromMap(map)).toList();
  }

  // Insert Category
  Future<int> insertCategory(Category category) async {
    final db = await instance.database;
    return await db.insert('categories', category.toMap());
  }

  // Update Category
  Future<int> updateCategory(Category category) async {
    final db = await instance.database;
    return await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  // Delete Category
  Future<int> deleteCategory(int id) async {
    final db = await instance.database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // ================= TRANSACTION LOGIC =================
  Future<int> insertTransaction(TransactionRecord transaction) async {
    final db = await instance.database;
    return await db.transaction<int>((txn) async {
      // 1. Insert transaction
      final id = await txn.insert('transactions', transaction.toMap());

      // 2. Adjust wallet balance
      if (transaction.type == 'income') {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [transaction.amount, transaction.walletId],
        );
      } else if (transaction.type == 'expense') {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [transaction.amount, transaction.walletId],
        );
      } else if (transaction.type == 'transfer' && transaction.destinationWalletId != null) {
        // deduct from source wallet
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [transaction.amount, transaction.walletId],
        );
        // add to destination wallet
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [transaction.amount, transaction.destinationWalletId],
        );
      }

      return id;
    });
  }

  Future<List<TransactionRecord>> getTransactions({int? limit}) async {
    final db = await instance.database;
    final query = '''
      SELECT 
        t.*,
        w.name AS wallet_name,
        dw.name AS dest_wallet_name,
        c.name AS category_name,
        c.icon AS category_icon,
        c.color AS category_color
      FROM transactions t
      LEFT JOIN wallets w ON t.wallet_id = w.id
      LEFT JOIN wallets dw ON t.destination_wallet_id = dw.id
      LEFT JOIN categories c ON t.category_id = c.id
      ORDER BY datetime(t.date) DESC
      ${limit != null ? 'LIMIT $limit' : ''}
    ''';

    final result = await db.rawQuery(query);
    return result.map((map) => TransactionRecord.fromMap(map)).toList();
  }

  Future<void> deleteTransaction(int id) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      final res = await txn.query('transactions', where: 'id = ?', whereArgs: [id]);
      if (res.isNotEmpty) {
        final tx = TransactionRecord.fromMap(res.first);
        if (tx.type == 'income') {
          await txn.rawUpdate(
            'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
            [tx.amount, tx.walletId],
          );
        } else if (tx.type == 'expense') {
          await txn.rawUpdate(
            'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
            [tx.amount, tx.walletId],
          );
        } else if (tx.type == 'transfer' && tx.destinationWalletId != null) {
          await txn.rawUpdate(
            'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
            [tx.amount, tx.walletId],
          );
          await txn.rawUpdate(
            'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
            [tx.amount, tx.destinationWalletId],
          );
        }
        await txn.delete('transactions', where: 'id = ?', whereArgs: [id]);
      }
    });
  }

  Future<void> updateTransaction({
    required TransactionRecord oldTx,
    required TransactionRecord newTx,
  }) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      // 1. Revert effect of oldTx on wallets
      if (oldTx.type == 'income') {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [oldTx.amount, oldTx.walletId],
        );
      } else if (oldTx.type == 'expense') {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [oldTx.amount, oldTx.walletId],
        );
      } else if (oldTx.type == 'transfer' && oldTx.destinationWalletId != null) {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [oldTx.amount, oldTx.walletId],
        );
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [oldTx.amount, oldTx.destinationWalletId],
        );
      }

      // 2. Apply effect of newTx on wallets
      if (newTx.type == 'income') {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [newTx.amount, newTx.walletId],
        );
      } else if (newTx.type == 'expense') {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [newTx.amount, newTx.walletId],
        );
      } else if (newTx.type == 'transfer' && newTx.destinationWalletId != null) {
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [newTx.amount, newTx.walletId],
        );
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [newTx.amount, newTx.destinationWalletId],
        );
      }

      // 3. Update transaction record
      await txn.update(
        'transactions',
        newTx.toMap(),
        where: 'id = ?',
        whereArgs: [newTx.id],
      );
    });
  }

  // ================= DEBT & RECEIVABLE LOGIC =================
  Future<List<Debt>> getDebts({String? type}) async {
    final db = await instance.database;
    final maps = await db.query(
      'debts',
      where: type != null ? 'type = ?' : null,
      whereArgs: type != null ? [type] : null,
      orderBy: 'due_date ASC',
    );
    return maps.map((map) => Debt.fromMap(map)).toList();
  }

  Future<int> insertDebt(Debt debt) async {
    final db = await instance.database;
    return await db.insert('debts', debt.toMap());
  }

  Future<int> updateDebt(Debt debt) async {
    final db = await instance.database;
    return await db.update(
      'debts',
      debt.toMap(),
      where: 'id = ?',
      whereArgs: [debt.id],
    );
  }

  Future<int> deleteDebt(int id) async {
    final db = await instance.database;
    return await db.delete('debts', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> recordDebtPayment({
    required DebtPayment payment,
    required Debt debt,
  }) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      // 1. Insert payment record
      await txn.insert('debt_payments', payment.toMap());

      // 2. Update Debt paid_amount and status
      final newPaidAmount = debt.paidAmount + payment.amount;
      final newStatus = newPaidAmount >= debt.totalAmount ? 'paid' : 'partially_paid';

      await txn.update(
        'debts',
        {
          'paid_amount': newPaidAmount,
          'status': newStatus,
        },
        where: 'id = ?',
        whereArgs: [debt.id],
      );

      // 3. Update Wallet Balance & add to transactions
      if (debt.type == 'debt') {
        // We owe money and we are paying it -> Money flows OUT of our wallet (Expense)
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance - ? WHERE id = ?',
          [payment.amount, payment.walletId],
        );
        await txn.insert('transactions', {
          'wallet_id': payment.walletId,
          'category_id': null,
          'type': 'expense',
          'amount': payment.amount,
          'date': payment.paymentDate.toIso8601String(),
          'note': 'Bayar Cicilan Hutang: ${debt.personName}${payment.note != null ? " (${payment.note})" : ""}',
          'destination_wallet_id': null,
        });
      } else {
        // Someone owes us and is paying us back -> Money flows INTO our wallet (Income)
        await txn.rawUpdate(
          'UPDATE wallets SET current_balance = current_balance + ? WHERE id = ?',
          [payment.amount, payment.walletId],
        );
        await txn.insert('transactions', {
          'wallet_id': payment.walletId,
          'category_id': null,
          'type': 'income',
          'amount': payment.amount,
          'date': payment.paymentDate.toIso8601String(),
          'note': 'Terima Bayaran Piutang: ${debt.personName}${payment.note != null ? " (${payment.note})" : ""}',
          'destination_wallet_id': null,
        });
      }
    });
  }

  Future<List<DebtPayment>> getDebtPayments(int debtId) async {
    final db = await instance.database;
    final query = '''
      SELECT dp.*, w.name AS wallet_name
      FROM debt_payments dp
      LEFT JOIN wallets w ON dp.wallet_id = w.id
      WHERE dp.debt_id = ?
      ORDER BY datetime(dp.payment_date) DESC
    ''';
    final result = await db.rawQuery(query, [debtId]);
    return result.map((map) => DebtPayment.fromMap(map)).toList();
  }

  // ================= DASHBOARD SUMMARY =================
  Future<Map<String, double>> getSummaryData() async {
    final db = await instance.database;
    final now = DateTime.now();
    final firstDayOfMonth = DateTime(now.year, now.month, 1).toIso8601String();
    final lastDayOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59).toIso8601String();

    // 1. Total balance in all wallets
    final walletRes = await db.rawQuery('SELECT SUM(current_balance) as total FROM wallets');
    final totalBalance = (walletRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 2. Monthly income
    final incomeRes = await db.rawQuery(
      'SELECT SUM(amount) as total FROM transactions WHERE type = "income" AND date >= ? AND date <= ?',
      [firstDayOfMonth, lastDayOfMonth],
    );
    final monthIncome = (incomeRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 3. Monthly expense
    final expenseRes = await db.rawQuery(
      'SELECT SUM(amount) as total FROM transactions WHERE type = "expense" AND date >= ? AND date <= ?',
      [firstDayOfMonth, lastDayOfMonth],
    );
    final monthExpense = (expenseRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 4. Total Unpaid Debts (Hutang kita)
    final debtRes = await db.rawQuery(
      'SELECT SUM(total_amount - paid_amount) as total FROM debts WHERE type = "debt" AND status != "paid"',
    );
    final totalDebt = (debtRes.first['total'] as num?)?.toDouble() ?? 0.0;

    // 5. Total Unpaid Receivables (Piutang kita)
    final recRes = await db.rawQuery(
      'SELECT SUM(total_amount - paid_amount) as total FROM debts WHERE type = "receivable" AND status != "paid"',
    );
    final totalReceivable = (recRes.first['total'] as num?)?.toDouble() ?? 0.0;

    return {
      'totalBalance': totalBalance,
      'monthIncome': monthIncome,
      'monthExpense': monthExpense,
      'totalDebt': totalDebt,
      'totalReceivable': totalReceivable,
    };
  }

  // ================= EXPENSE BY CATEGORY (FOR PIE CHART) =================
  Future<List<Map<String, dynamic>>> getExpenseByCategory() async {
    final db = await instance.database;
    final now = DateTime.now();
    final firstDayOfMonth = DateTime(now.year, now.month, 1).toIso8601String();
    final lastDayOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59).toIso8601String();

    final query = '''
      SELECT 
        COALESCE(c.name, 'Lain-lain') AS category_name,
        COALESCE(c.color, 4287137931) AS category_color,
        SUM(t.amount) AS total
      FROM transactions t
      LEFT JOIN categories c ON t.category_id = c.id
      WHERE t.type = 'expense' AND t.date >= ? AND t.date <= ?
      GROUP BY category_name
      ORDER BY total DESC
    ''';

    return await db.rawQuery(query, [firstDayOfMonth, lastDayOfMonth]);
  }

  // ================= RESET / CLEAR ALL DATA =================
  Future<void> clearAllData() async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete('debt_payments');
      await txn.delete('debts');
      await txn.delete('transactions');
      await txn.rawUpdate('UPDATE wallets SET initial_balance = 0.0, current_balance = 0.0');
    });
  }
}
