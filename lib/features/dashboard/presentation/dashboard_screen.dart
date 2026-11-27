import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../about/presentation/about_dialog.dart';
import '../../backup/presentation/backup_restore_screen.dart';
import '../../debts/presentation/add_debt_dialog.dart';
import '../../debts/presentation/debt_list_screen.dart';
import '../../transactions/presentation/add_transaction_dialog.dart';
import '../../wallets/presentation/wallet_management_screen.dart';
import '../controllers/dashboard_controller.dart';
import 'widgets/cash_flow_chart.dart';
import 'widgets/recent_transactions_list.dart';
import 'widgets/summary_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final recentTxAsync = ref.watch(recentTransactionsProvider);
    final expenseChartAsync = ref.watch(expenseCategoryDistributionProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Duitku',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
            Text(
              'Catatan Keuangan Harian',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tentang Aplikasi',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => AboutDialogWidget.show(context),
          ),
          IconButton(
            tooltip: 'Cadangan & Pulihkan Data',
            icon: const Icon(Icons.cloud_sync_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const BackupRestoreScreen()),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddTransactionDialog(),
          );
        },
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Catat Transaksi'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSummaryProvider);
          ref.invalidate(recentTransactionsProvider);
          ref.invalidate(expenseCategoryDistributionProvider);
          ref.invalidate(walletsListProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Summary Cards
              summaryAsync.when(
                data: (data) => SummaryCard(
                  totalBalance: data['totalBalance'] ?? 0.0,
                  monthIncome: data['monthIncome'] ?? 0.0,
                  monthExpense: data['monthExpense'] ?? 0.0,
                  totalDebt: data['totalDebt'] ?? 0.0,
                  totalReceivable: data['totalReceivable'] ?? 0.0,
                ),
                loading: () => const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => Center(child: Text('Gagal memuat ringkasan: $err')),
              ),

              const SizedBox(height: 16),

              // 2. Quick Action Strip
              _buildQuickActions(context),

              const SizedBox(height: 18),

              // 3. Expense Breakdown Chart
              expenseChartAsync.when(
                data: (chartData) => CashFlowChart(categoryExpenses: chartData),
                loading: () => const SizedBox(height: 100, child: Center(child: CircularProgressIndicator())),
                error: (err, _) => const SizedBox(),
              ),

              const SizedBox(height: 18),

              // 4. Recent Transactions
              recentTxAsync.when(
                data: (txList) => RecentTransactionsList(
                  transactions: txList,
                  onViewAll: () {
                    // Navigate to transaction list or filter
                  },
                ),
                loading: () => const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => Center(child: Text('Gagal memuat transaksi: $err')),
              ),

              const SizedBox(height: 80), // extra padding for FAB
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildActionBtn(
            context,
            title: 'Hutang & Piutang',
            icon: Icons.handshake_outlined,
            color: const Color(0xFF6366F1),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const DebtListScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildActionBtn(
            context,
            title: 'Dompet & Bank',
            icon: Icons.account_balance_wallet_outlined,
            color: const Color(0xFF0EA5E9),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const WalletManagementScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildActionBtn(
            context,
            title: 'Catat Hutang',
            icon: Icons.post_add_rounded,
            color: const Color(0xFFF59E0B),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const AddDebtDialog(),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildActionBtn(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
