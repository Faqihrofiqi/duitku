import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/debt_model.dart';
import '../../../data/models/debt_payment_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';

// Filter state notifier: null = all, 'debt' = hutang, 'receivable' = piutang
class DebtFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setFilter(String? filter) => state = filter;
}

final debtFilterTypeProvider = NotifierProvider<DebtFilterNotifier, String?>(DebtFilterNotifier.new);

final debtsListProvider = FutureProvider.autoDispose<List<Debt>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  final filter = ref.watch(debtFilterTypeProvider);
  return await db.getDebts(type: filter);
});

class DebtActionNotifier extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {
    return null;
  }

  Future<void> addDebt(Debt debt) async {
    state = const AsyncValue.loading();
    try {
      final db = ref.read(dbHelperProvider);
      await db.insertDebt(debt);
      ref.invalidate(debtsListProvider);
      ref.invalidate(dashboardSummaryProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> recordPayment(DebtPayment payment, Debt debt) async {
    state = const AsyncValue.loading();
    try {
      final db = ref.read(dbHelperProvider);
      await db.recordDebtPayment(payment: payment, debt: debt);
      ref.invalidate(debtsListProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(recentTransactionsProvider);
      ref.invalidate(walletsListProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deleteDebt(int id) async {
    state = const AsyncValue.loading();
    try {
      final db = ref.read(dbHelperProvider);
      await db.deleteDebt(id);
      ref.invalidate(debtsListProvider);
      ref.invalidate(dashboardSummaryProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateDebt(Debt debt) async {
    state = const AsyncValue.loading();
    try {
      final db = ref.read(dbHelperProvider);
      await db.updateDebt(debt);
      ref.invalidate(debtsListProvider);
      ref.invalidate(dashboardSummaryProvider);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final debtActionProvider = AsyncNotifierProvider<DebtActionNotifier, void>(DebtActionNotifier.new);
