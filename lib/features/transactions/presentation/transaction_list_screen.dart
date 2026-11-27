import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/transaction_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../backup/presentation/export_report_dialog.dart';
import 'add_transaction_dialog.dart';
import 'edit_transaction_dialog.dart';

// Filter Type (null for all, 'income', 'expense', 'transfer')
class TransactionFilterTypeNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setFilter(String? filter) => state = filter;
}

final transactionFilterTypeProvider =
    NotifierProvider<TransactionFilterTypeNotifier, String?>(TransactionFilterTypeNotifier.new);

// Filter Month (DateTime(year, month) or null for all months)
class TransactionFilterMonthNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void setMonth(DateTime? month) {
    if (month == null) {
      state = null;
    } else {
      state = DateTime(month.year, month.month);
    }
  }

  void previousMonth() {
    final current = state ?? DateTime.now();
    state = DateTime(current.year, current.month - 1);
  }

  void nextMonth() {
    final current = state ?? DateTime.now();
    state = DateTime(current.year, current.month + 1);
  }
}

final transactionFilterMonthProvider =
    NotifierProvider<TransactionFilterMonthNotifier, DateTime?>(TransactionFilterMonthNotifier.new);

class TransactionListScreen extends ConsumerWidget {
  const TransactionListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allTxAsync = ref.watch(allTransactionsProvider);
    final filterType = ref.watch(transactionFilterTypeProvider);
    final selectedMonth = ref.watch(transactionFilterMonthProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daftar Transaksi'),
        actions: [
          IconButton(
            tooltip: 'Download Laporan (Excel/PDF)',
            icon: const Icon(Icons.download_rounded),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => const ExportReportDialog(),
              );
            },
          ),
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
      body: Column(
        children: [
          // 1. Month Bar Filter (Month Switcher)
          _buildMonthSelectorBar(context, ref, selectedMonth),

          // 2. Type Filter Chips (Semua, Pemasukan, Pengeluaran, Transfer)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                _buildFilterChip(context, ref, label: 'Semua Tipe', value: null, isSelected: filterType == null),
                const SizedBox(width: 8),
                _buildFilterChip(context, ref, label: 'Pemasukan', value: 'income', isSelected: filterType == 'income'),
                const SizedBox(width: 8),
                _buildFilterChip(context, ref, label: 'Pengeluaran', value: 'expense', isSelected: filterType == 'expense'),
                const SizedBox(width: 8),
                _buildFilterChip(context, ref, label: 'Pindah Saldo', value: 'transfer', isSelected: filterType == 'transfer'),
              ],
            ),
          ),

          // 3. Transactions List & Monthly Summary
          Expanded(
            child: allTxAsync.when(
              data: (allTransactions) {
                // Filter by month
                final monthFiltered = selectedMonth == null
                    ? allTransactions
                    : allTransactions.where((t) => t.date.year == selectedMonth.year && t.date.month == selectedMonth.month).toList();

                // Filter by type
                final filtered = filterType == null
                    ? monthFiltered
                    : monthFiltered.where((t) => t.type == filterType).toList();

                // Calculate summary for selected month
                double monthIncome = 0;
                double monthExpense = 0;
                for (var tx in monthFiltered) {
                  if (tx.type == 'income') monthIncome += tx.amount;
                  if (tx.type == 'expense') monthExpense += tx.amount;
                }

                return Column(
                  children: [
                    // Monthly Summary Strip
                    _buildMonthlySummaryCard(monthIncome, monthExpense, selectedMonth),

                    const SizedBox(height: 8),

                    // List of Transactions
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.receipt_long_outlined, size: 54, color: Colors.grey.shade400),
                                  const SizedBox(height: 12),
                                  Text(
                                    selectedMonth != null
                                        ? 'Tidak ada transaksi pada bulan ${DateFormat('MMMM yyyy', 'id_ID').format(selectedMonth)}'
                                        : 'Belum ada catatan transaksi',
                                    style: const TextStyle(color: AppTheme.mutedText, fontSize: 13),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              itemCount: filtered.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final tx = filtered[index];
                                return _buildTransactionCard(context, ref, tx);
                              },
                            ),
                    ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Terjadi kesalahan: $err')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthSelectorBar(BuildContext context, WidgetRef ref, DateTime? selectedMonth) {
    final monthText = selectedMonth != null
        ? DateFormat('MMMM yyyy', 'id_ID').format(selectedMonth)
        : 'Semua Bulan';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            tooltip: 'Bulan Sebelumnya',
            onPressed: () {
              ref.read(transactionFilterMonthProvider.notifier).previousMonth();
            },
          ),
          InkWell(
            onTap: () => _showMonthPicker(context, ref, selectedMonth),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month_rounded, size: 18, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    monthText,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E293B)),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, color: AppTheme.mutedText),
                ],
              ),
            ),
          ),
          Row(
            children: [
              if (selectedMonth != null)
                IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.mutedText),
                  tooltip: 'Tampilkan Semua Bulan',
                  onPressed: () {
                    ref.read(transactionFilterMonthProvider.notifier).setMonth(null);
                  },
                ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                tooltip: 'Bulan Berikutnya',
                onPressed: () {
                  ref.read(transactionFilterMonthProvider.notifier).nextMonth();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlySummaryCard(double income, double expense, DateTime? selectedMonth) {
    final net = income - expense;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Masuk', style: TextStyle(fontSize: 11, color: AppTheme.incomeGreen, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                CurrencyFormatter.format(income),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.incomeGreen),
              ),
            ],
          ),
          Container(height: 24, width: 1, color: const Color(0xFFCBD5E1)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Keluar', style: TextStyle(fontSize: 11, color: AppTheme.expenseRed, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                CurrencyFormatter.format(expense),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.expenseRed),
              ),
            ],
          ),
          Container(height: 24, width: 1, color: const Color(0xFFCBD5E1)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sisa (Net)', style: TextStyle(fontSize: 11, color: Color(0xFF475569), fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                CurrencyFormatter.format(net),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: net >= 0 ? AppTheme.incomeGreen : AppTheme.expenseRed,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showMonthPicker(BuildContext context, WidgetRef ref, DateTime? currentMonth) {
    final active = currentMonth ?? DateTime.now();
    int selectedYear = active.year;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final months = [
              'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
              'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
            ];

            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pilih Bulan & Tahun', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: () {
                              setModalState(() => selectedYear--);
                            },
                          ),
                          Text('$selectedYear', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: () {
                              setModalState(() => selectedYear++);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 2.2,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: 12,
                    itemBuilder: (context, index) {
                      final monthNum = index + 1;
                      final isSelected = currentMonth != null &&
                          currentMonth.year == selectedYear &&
                          currentMonth.month == monthNum;

                      return InkWell(
                        onTap: () {
                          ref.read(transactionFilterMonthProvider.notifier).setMonth(DateTime(selectedYear, monthNum));
                          Navigator.pop(context);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected ? AppTheme.primary : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            months[index],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? Colors.white : const Color(0xFF334155),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            ref.read(transactionFilterMonthProvider.notifier).setMonth(null);
                            Navigator.pop(context);
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('Tampilkan Semua Bulan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    WidgetRef ref, {
    required String label,
    required String? value,
    required bool isSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        ref.read(transactionFilterTypeProvider.notifier).setFilter(value);
      },
      selectedColor: AppTheme.primaryLight.withValues(alpha: 0.15),
      checkmarkColor: AppTheme.primary,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? AppTheme.primary : AppTheme.mutedText,
      ),
    );
  }

  Widget _buildTransactionCard(BuildContext context, WidgetRef ref, TransactionRecord tx) {
    final isIncome = tx.type == 'income';
    final isTransfer = tx.type == 'transfer';

    Color badgeColor;
    IconData badgeIcon;
    String prefix;

    if (isIncome) {
      badgeColor = AppTheme.incomeGreen;
      badgeIcon = Icons.arrow_downward_rounded;
      prefix = '+ ';
    } else if (isTransfer) {
      badgeColor = AppTheme.accent;
      badgeIcon = Icons.swap_horiz_rounded;
      prefix = '';
    } else {
      badgeColor = AppTheme.expenseRed;
      badgeIcon = Icons.arrow_upward_rounded;
      prefix = '- ';
    }

    String title = tx.categoryName ?? (isTransfer ? 'Transfer Antar Dompet' : 'Lain-lain');
    String subtitle = tx.note != null && tx.note!.isNotEmpty
        ? tx.note!
        : (isTransfer
            ? '${tx.walletName ?? "Dompet"} ➔ ${tx.destinationWalletName ?? "Tujuan"}'
            : (tx.walletName ?? 'Dompet Utama'));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          radius: 20,
          backgroundColor: badgeColor.withValues(alpha: 0.12),
          child: Icon(badgeIcon, color: badgeColor, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              style: const TextStyle(color: Color(0xFF334155), fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              '${CurrencyFormatter.formatDate(tx.date)} • ${tx.walletName ?? "Kas"}',
              style: const TextStyle(color: AppTheme.mutedText, fontSize: 11),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$prefix${CurrencyFormatter.format(tx.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: isIncome
                    ? AppTheme.incomeGreen
                    : (isTransfer ? AppTheme.primaryLight : AppTheme.expenseRed),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 18, color: AppTheme.mutedText),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => EditTransactionDialog(transaction: tx),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.mutedText),
              onPressed: () => _confirmDeleteTransaction(context, ref, tx),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteTransaction(BuildContext context, WidgetRef ref, TransactionRecord tx) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Hapus Catatan?'),
          content: const Text(
            'Menghapus transaksi ini akan secara otomatis menyesuaikan kembali saldo dompet Anda.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expenseRed),
              onPressed: () async {
                await ref.read(dbHelperProvider).deleteTransaction(tx.id!);
                ref.invalidate(allTransactionsProvider);
                ref.invalidate(recentTransactionsProvider);
                ref.invalidate(dashboardSummaryProvider);
                ref.invalidate(expenseCategoryDistributionProvider);
                ref.invalidate(walletsListProvider);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }
}
