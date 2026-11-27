import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/debt_model.dart';
import '../controllers/debt_controller.dart';
import 'add_debt_dialog.dart';
import 'record_payment_dialog.dart';

class DebtListScreen extends ConsumerWidget {
  const DebtListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debtsAsync = ref.watch(debtsListProvider);
    final filterType = ref.watch(debtFilterTypeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catatan Hutang & Piutang'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showDialog(
            context: context,
            builder: (context) => const AddDebtDialog(),
          );
        },
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Catat Hutang / Piutang'),
      ),
      body: Column(
        children: [
          // Filter Chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Semua',
                  value: null,
                  isSelected: filterType == null,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Hutang (Saya Pinjam)',
                  value: 'debt',
                  isSelected: filterType == 'debt',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Piutang (Orang Pinjam)',
                  value: 'receivable',
                  isSelected: filterType == 'receivable',
                ),
              ],
            ),
          ),

          // Debts List
          Expanded(
            child: debtsAsync.when(
              data: (debts) {
                if (debts.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.assignment_outlined, size: 54, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada catatan hutang/piutang',
                          style: TextStyle(color: AppTheme.mutedText, fontSize: 14),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: debts.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final debt = debts[index];
                    return _buildDebtItemCard(context, ref, debt);
                  },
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
        ref.read(debtFilterTypeProvider.notifier).setFilter(value);
      },
      selectedColor: AppTheme.primaryLight.withOpacity(0.15),
      checkmarkColor: AppTheme.primary,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? AppTheme.primary : AppTheme.mutedText,
      ),
    );
  }

  Widget _buildDebtItemCard(BuildContext context, WidgetRef ref, Debt debt) {
    final isDebt = debt.type == 'debt';
    final progress = debt.totalAmount > 0 ? (debt.paidAmount / debt.totalAmount).clamp(0.0, 1.0) : 0.0;

    Color themeColor = isDebt ? AppTheme.debtOrange : AppTheme.receivableBlue;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: debt.isOverdue ? AppTheme.expenseRed.withOpacity(0.5) : const Color(0xFFE2E8F0),
          width: debt.isOverdue ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: themeColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isDebt ? 'HUTANG (SAYA PINJAM)' : 'PIUTANG (ORANG PINJAM)',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: themeColor,
                  ),
                ),
              ),
              const Spacer(),
              if (debt.isPaid)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.incomeGreen.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 12, color: AppTheme.incomeGreen),
                      SizedBox(width: 4),
                      Text(
                        'Lunas',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.incomeGreen),
                      ),
                    ],
                  ),
                )
              else if (debt.isOverdue)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.expenseRed.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.warning_amber_rounded, size: 12, color: AppTheme.expenseRed),
                      SizedBox(width: 4),
                      Text(
                        'Jatuh Tempo!',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.expenseRed),
                      ),
                    ],
                  ),
                )
              else
                Text(
                  'Tempo: ${CurrencyFormatter.formatDate(debt.dueDate)}',
                  style: const TextStyle(fontSize: 11, color: AppTheme.mutedText),
                ),
              const SizedBox(width: 4),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                iconSize: 20,
                icon: const Icon(Icons.more_vert_rounded, color: AppTheme.mutedText),
                onSelected: (val) {
                  if (val == 'delete') {
                    _confirmDeleteDebt(context, ref, debt);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, size: 18, color: AppTheme.expenseRed),
                        SizedBox(width: 8),
                        Text('Hapus Catatan', style: TextStyle(fontSize: 13, color: AppTheme.expenseRed)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Name and Remaining
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      debt.personName,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    if (debt.note != null && debt.note!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          debt.note!,
                          style: const TextStyle(fontSize: 12, color: AppTheme.mutedText),
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Sisa Belum Lunas', style: TextStyle(fontSize: 11, color: AppTheme.mutedText)),
                  Text(
                    CurrencyFormatter.format(debt.remainingAmount),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: debt.isPaid ? AppTheme.incomeGreen : themeColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(
                debt.isPaid ? AppTheme.incomeGreen : themeColor,
              ),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Terbayar: ${CurrencyFormatter.format(debt.paidAmount)} / ${CurrencyFormatter.format(debt.totalAmount)}',
                style: const TextStyle(fontSize: 11, color: AppTheme.mutedText, fontWeight: FontWeight.w500),
              ),
              if (!debt.isPaid)
                TextButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (context) => RecordPaymentDialog(debt: debt),
                    );
                  },
                  icon: const Icon(Icons.payment_rounded, size: 16),
                  label: Text(isDebt ? 'Catat Bayar' : 'Catat Terima'),
                  style: TextButton.styleFrom(
                    foregroundColor: themeColor,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmDeleteDebt(BuildContext context, WidgetRef ref, Debt debt) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Hapus Catatan Hutang/Piutang?'),
          content: Text(
            'Apakah Anda yakin ingin menghapus catatan untuk "${debt.personName}" beserta seluruh riwayat cicilannya?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expenseRed),
              onPressed: () async {
                await ref.read(debtActionProvider.notifier).deleteDebt(debt.id!);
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
