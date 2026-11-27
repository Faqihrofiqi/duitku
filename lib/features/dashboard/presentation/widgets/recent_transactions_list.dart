import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../data/models/transaction_model.dart';

class RecentTransactionsList extends StatelessWidget {
  final List<TransactionRecord> transactions;
  final VoidCallback? onViewAll;

  const RecentTransactionsList({
    super.key,
    required this.transactions,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Transaksi Terakhir',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            if (transactions.isNotEmpty && onViewAll != null)
              TextButton(
                onPressed: onViewAll,
                child: const Text('Lihat Semua', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (transactions.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'Belum ada catatan transaksi',
                style: TextStyle(color: AppTheme.mutedText, fontSize: 13),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: transactions.length,
              separatorBuilder: (context, index) => const Divider(
                height: 1,
                color: Color(0xFFF1F5F9),
                indent: 64,
                endIndent: 16,
              ),
              itemBuilder: (context, index) {
                final tx = transactions[index];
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

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  leading: CircleAvatar(
                    radius: 20,
                    backgroundColor: badgeColor.withOpacity(0.12),
                    child: Icon(badgeIcon, color: badgeColor, size: 20),
                  ),
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    '$subtitle • ${CurrencyFormatter.formatDate(tx.date)}',
                    style: const TextStyle(color: AppTheme.mutedText, fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    '$prefix${CurrencyFormatter.format(tx.amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: isIncome
                          ? AppTheme.incomeGreen
                          : (isTransfer ? AppTheme.primaryLight : AppTheme.expenseRed),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
