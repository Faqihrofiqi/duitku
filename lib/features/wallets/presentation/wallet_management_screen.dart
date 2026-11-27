import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/wallet_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../transactions/presentation/add_transaction_dialog.dart';

class WalletManagementScreen extends ConsumerWidget {
  const WalletManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletsAsync = ref.watch(walletsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dompet & Rekening'),
        actions: [
          IconButton(
            tooltip: 'Pindah Saldo',
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => const AddTransactionDialog(),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showWalletDialog(context, ref),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Dompet'),
      ),
      body: walletsAsync.when(
        data: (wallets) {
          if (wallets.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  const Text('Belum ada dompet tercatat', style: TextStyle(color: AppTheme.mutedText)),
                ],
              ),
            );
          }

          final total = wallets.fold<double>(0.0, (sum, w) => sum + w.currentBalance);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Total Saldo Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TOTAL SEMUA SALDO',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      CurrencyFormatter.format(total),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Daftar Dompet & Rekening',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${wallets.length} Tempat Simpan',
                    style: const TextStyle(color: AppTheme.mutedText, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              ...wallets.map((wallet) {
                final walletColor = Color(wallet.color);
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      radius: 22,
                      backgroundColor: walletColor.withValues(alpha: 0.15),
                      child: Icon(_getWalletIcon(wallet.type), color: walletColor, size: 22),
                    ),
                    title: Text(
                      wallet.name,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tipe: ${_getWalletTypeLabel(wallet.type)}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.mutedText),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyFormatter.format(wallet.currentBalance),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: wallet.currentBalance >= 0 ? const Color(0xFF0F172A) : AppTheme.expenseRed,
                          ),
                        ),
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, color: AppTheme.mutedText),
                      onSelected: (val) {
                        if (val == 'edit') {
                          _showWalletDialog(context, ref, walletToEdit: wallet);
                        } else if (val == 'delete') {
                          _confirmDeleteWallet(context, ref, wallet);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18, color: Color(0xFF334155)),
                              SizedBox(width: 8),
                              Text('Edit Dompet', style: TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 18, color: AppTheme.expenseRed),
                              SizedBox(width: 8),
                              Text('Hapus Dompet', style: TextStyle(fontSize: 13, color: AppTheme.expenseRed)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  static String _getWalletTypeLabel(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return 'Rekening Bank';
      case 'ewallet':
        return 'E-Wallet';
      case 'cash':
        return 'Kas Tunai';
      default:
        return 'Lainnya';
    }
  }

  IconData _getWalletIcon(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return Icons.account_balance;
      case 'ewallet':
        return Icons.phone_android;
      case 'cash':
        return Icons.payments;
      default:
        return Icons.account_balance_wallet;
    }
  }

  void _showWalletDialog(BuildContext context, WidgetRef ref, {Wallet? walletToEdit}) {
    final isEditing = walletToEdit != null;
    final nameController = TextEditingController(text: walletToEdit?.name ?? '');
    final balanceController = TextEditingController(
      text: walletToEdit != null ? walletToEdit.currentBalance.toStringAsFixed(0) : '',
    );
    String type = walletToEdit?.type ?? 'bank';
    int color = walletToEdit?.color ?? 0xFF3B82F6;

    final colorOptions = [
      0xFF3B82F6, // Blue
      0xFF10B981, // Emerald
      0xFF8B5CF6, // Purple
      0xFFF97316, // Orange
      0xFFEC4899, // Pink
      0xFF0EA5E9, // Sky Blue
    ];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: Text(isEditing ? 'Ubah Dompet / Rekening' : 'Tambah Dompet / Rekening'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nama Dompet / Rekening',
                        hintText: 'Misal: Dompet Saku, BCA, GoPay, Tabungan',
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: type,
                      decoration: const InputDecoration(labelText: 'Jenis Penyimpanan'),
                      items: const [
                        DropdownMenuItem(value: 'cash', child: Text('Uang Tunai (Cash / Dompet)')),
                        DropdownMenuItem(value: 'bank', child: Text('Rekening Bank (BCA, BRI, Mandiri, dll)')),
                        DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet (GoPay, OVO, DANA, dll)')),
                        DropdownMenuItem(value: 'other', child: Text('Lainnya')),
                      ],
                      onChanged: (val) => setState(() => type = val ?? 'cash'),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: balanceController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: isEditing ? 'Koreksi Saldo Saat Ini' : 'Saldo Awal (Saat Ini)',
                        prefixText: 'Rp ',
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Pilih Warna Aksen:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: colorOptions.map((c) {
                        final isSelected = color == c;
                        return InkWell(
                          onTap: () => setState(() => color = c),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: Color(c),
                            child: isSelected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    final balance = double.tryParse(balanceController.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
                    if (name.isEmpty) return;

                    final db = ref.read(dbHelperProvider);

                    if (isEditing) {
                      final updated = walletToEdit.copyWith(
                        name: name,
                        type: type,
                        currentBalance: balance,
                        color: color,
                      );
                      await db.updateWallet(updated);
                    } else {
                      final newWallet = Wallet(
                        name: name,
                        type: type,
                        initialBalance: balance,
                        currentBalance: balance,
                        color: color,
                      );
                      await db.insertWallet(newWallet);
                    }

                    ref.invalidate(walletsListProvider);
                    ref.invalidate(dashboardSummaryProvider);
                    ref.invalidate(recentTransactionsProvider);
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: Text(isEditing ? 'Simpan Perubahan' : 'Tambah Dompet'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDeleteWallet(BuildContext context, WidgetRef ref, Wallet wallet) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Hapus Dompet?'),
          content: Text(
            'Apakah Anda yakin ingin menghapus "${wallet.name}"? Semua transaksi dan riwayat yang terkait dengan rekening ini dapat terpengaruh.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expenseRed),
              onPressed: () async {
                await ref.read(dbHelperProvider).deleteWallet(wallet.id!);
                ref.invalidate(walletsListProvider);
                ref.invalidate(dashboardSummaryProvider);
                ref.invalidate(recentTransactionsProvider);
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
