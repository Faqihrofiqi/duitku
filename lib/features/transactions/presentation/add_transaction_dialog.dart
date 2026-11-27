import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/wallet_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';

class AddTransactionDialog extends ConsumerStatefulWidget {
  const AddTransactionDialog({super.key});

  @override
  ConsumerState<AddTransactionDialog> createState() => _AddTransactionDialogState();
}

class _AddTransactionDialogState extends ConsumerState<AddTransactionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String _type = 'expense'; // 'income', 'expense', 'transfer'
  int? _selectedWalletId;
  int? _destinationWalletId;
  int? _selectedCategoryId;
  DateTime _selectedDate = DateTime.now();

  List<Wallet> _wallets = [];
  List<Category> _categories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFormData();
  }

  Future<void> _loadFormData() async {
    final db = ref.read(dbHelperProvider);
    final wallets = await db.getWallets();
    final categories = await db.getCategories(type: _type == 'transfer' ? null : _type);

    if (mounted) {
      setState(() {
        _wallets = wallets;
        _categories = categories;
        if (wallets.isNotEmpty) {
          _selectedWalletId = wallets.first.id;
          if (wallets.length > 1) {
            _destinationWalletId = wallets[1].id;
          }
        }
        if (categories.isNotEmpty) {
          _selectedCategoryId = categories.first.id;
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _changeType(String newType) async {
    setState(() {
      _type = newType;
      _isLoading = true;
    });
    final db = ref.read(dbHelperProvider);
    final categories = await db.getCategories(type: _type == 'transfer' ? null : _type);
    if (mounted) {
      setState(() {
        _categories = categories;
        _selectedCategoryId = categories.isNotEmpty ? categories.first.id : null;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWalletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih dompet / rekening terlebih dahulu')),
      );
      return;
    }
    if (_type == 'transfer' && _selectedWalletId == _destinationWalletId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dompet asal dan tujuan tidak boleh sama')),
      );
      return;
    }

    final amount = CurrencyFormatter.parseAmount(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jumlah uang harus lebih dari 0')),
      );
      return;
    }

    final transaction = TransactionRecord(
      walletId: _selectedWalletId!,
      categoryId: _type == 'transfer' ? null : _selectedCategoryId,
      type: _type,
      amount: amount,
      date: _selectedDate,
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      destinationWalletId: _type == 'transfer' ? _destinationWalletId : null,
    );

    await ref.read(dbHelperProvider).insertTransaction(transaction);

    // Refresh Riverpod providers
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(recentTransactionsProvider);
    ref.invalidate(allTransactionsProvider);
    ref.invalidate(expenseCategoryDistributionProvider);
    ref.invalidate(walletsListProvider);

    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 480),
        child: _isLoading
            ? const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()))
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Catat Transaksi',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Segmented Type Selector
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'expense',
                            label: Text('Pengeluaran', style: TextStyle(fontSize: 12)),
                            icon: Icon(Icons.arrow_upward, size: 16),
                          ),
                          ButtonSegment(
                            value: 'income',
                            label: Text('Pemasukan', style: TextStyle(fontSize: 12)),
                            icon: Icon(Icons.arrow_downward, size: 16),
                          ),
                          ButtonSegment(
                            value: 'transfer',
                            label: Text('Pindah Saldo', style: TextStyle(fontSize: 12)),
                            icon: Icon(Icons.swap_horiz, size: 16),
                          ),
                        ],
                        selected: {_type},
                        onSelectionChanged: (Set<String> newSelection) {
                          _changeType(newSelection.first);
                        },
                      ),
                      const SizedBox(height: 16),

                      // Nominal Field
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          CurrencyInputFormatter(),
                        ],
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                        decoration: const InputDecoration(
                          labelText: 'Jumlah Uang',
                          prefixText: 'Rp ',
                          hintText: '0',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Masukkan jumlah uang';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),

                      // Quick preset buttons (+10rb, +20rb, +50rb, +100rb)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [10000, 20000, 50000, 100000, 500000].map((preset) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                label: Text(
                                  '+${preset >= 1000000 ? '${preset ~/ 1000000}jt' : '${preset ~/ 1000}rb'}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                onPressed: () {
                                  final current = CurrencyFormatter.parseAmount(_amountController.text);
                                  final next = current + preset;
                                  _amountController.text = CurrencyFormatter.formatNumber(next);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Wallet Source Dropdown
                      DropdownButtonFormField<int>(
                        value: _selectedWalletId,
                        decoration: InputDecoration(
                          labelText: _type == 'transfer' ? 'Dari Dompet / Rekening Asal' : 'Simpan ke / Ambil Dari Dompet',
                          prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                        ),
                        items: _wallets.map((w) {
                          return DropdownMenuItem<int>(
                            value: w.id,
                            child: Text('${w.name} (Saldo: Rp ${w.currentBalance.toStringAsFixed(0)})'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedWalletId = val),
                      ),
                      const SizedBox(height: 14),

                      // If transfer, show destination wallet
                      if (_type == 'transfer') ...[
                        DropdownButtonFormField<int>(
                          value: _destinationWalletId,
                          decoration: const InputDecoration(
                            labelText: 'Ke Dompet / Rekening Tujuan',
                            prefixIcon: Icon(Icons.input_rounded),
                          ),
                          items: _wallets.map((w) {
                            return DropdownMenuItem<int>(
                              value: w.id,
                              child: Text('${w.name} (Saldo: Rp ${w.currentBalance.toStringAsFixed(0)})'),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _destinationWalletId = val),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // If not transfer, show category dropdown
                      if (_type != 'transfer') ...[
                        DropdownButtonFormField<int>(
                          value: _selectedCategoryId,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Kategori',
                            prefixIcon: Icon(Icons.category_outlined),
                          ),
                          items: _categories.map((c) {
                            return DropdownMenuItem<int>(
                              value: c.id,
                              child: Text(c.name),
                            );
                          }).toList(),
                          onChanged: (val) => setState(() => _selectedCategoryId = val),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Note field
                      TextFormField(
                        controller: _noteController,
                        decoration: const InputDecoration(
                          labelText: 'Catatan Keperluan (Opsional)',
                          hintText: 'Misal: Beli pulsa, makan siang, jajan, dsb.',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Submit Button
                      ElevatedButton(
                        onPressed: _saveTransaction,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _type == 'income'
                              ? AppTheme.incomeGreen
                              : (_type == 'expense' ? AppTheme.expenseRed : AppTheme.accent),
                        ),
                        child: const Text('Simpan Catatan'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
