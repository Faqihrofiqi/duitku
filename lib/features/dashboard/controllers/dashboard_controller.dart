import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database_helper.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/wallet_model.dart';

final dbHelperProvider = Provider<DatabaseHelper>((ref) => DatabaseHelper.instance);

// Dashboard Summary Provider
final dashboardSummaryProvider = FutureProvider.autoDispose<Map<String, double>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  return await db.getSummaryData();
});

// Recent Transactions Provider (limited for dashboard)
final recentTransactionsProvider = FutureProvider.autoDispose<List<TransactionRecord>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  return await db.getTransactions(limit: 10);
});

// All Transactions Provider (for transaction list screen)
final allTransactionsProvider = FutureProvider.autoDispose<List<TransactionRecord>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  return await db.getTransactions();
});

// Wallets List Provider
final walletsListProvider = FutureProvider.autoDispose<List<Wallet>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  return await db.getWallets();
});

// Expense Category Distribution Provider
final expenseCategoryDistributionProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  return await db.getExpenseByCategory();
});
