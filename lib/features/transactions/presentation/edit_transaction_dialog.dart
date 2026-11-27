import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/category_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/wallet_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';

/// Dialog for editing an existing transaction.
///
/// Works similarly to [AddTransactionDialog] but pre‑populates the fields
/// with the values of the provided [transaction] and, on save, updates the
/// transaction via [DatabaseHelper.updateTransaction].
class EditTransactionDialog extends ConsumerStatefulWidget {
  final TransactionRecord transaction;

  const EditTransactionDialog({
    required this.transaction,
    super.key,
  });

  @override
  ConsumerState<EditTransactionDialog> createState() => _EditTransactionDialogState();
}

class _EditTransactionDialogState extends ConsumerState<EditTransactionDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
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
    // Initialise controllers with existing transaction data.
    _type = widget.transaction.type;
    _selectedWalletId = widget.transaction.walletId;
    _destinationWalletId = widget.transaction.destinationWalletId;
    _selectedCategoryId = widget.transaction.categoryId;
    _selectedDate = widget.transaction.date;
    _amountController = TextEditingController(text: CurrencyFormatter.formatNumber(widget.transaction.amount));
    _noteController.text = widget.transaction.note ?? '';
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
        // Ensure defaults are set if original IDs are no longer present.
        if (_selectedWalletId == null && wallets.isNotEmpty) {
          _selectedWalletId = wallets.first.id;
        }
        if (_type == 'transfer' && _destinationWalletId == null && wallets.length > 1) {
          _destinationWalletId = wallets[1].id;
        }
        if (_selectedCategoryId == null && categories.isNotEmpty) {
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

    final editedTx = TransactionRecord(
      id: widget.transaction.id,
      walletId: _selectedWalletId!,
      categoryId: _type == 'transfer' ? null : _selectedCategoryId,
      type: _type,
      amount: amount,
      date: _selectedDate,
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
      destinationWalletId: _type == 'transfer' ? _destinationWalletId : null,
    );

    await ref.read(dbHelperProvider).updateTransaction(oldTx: widget.transaction, newTx: editedTx);

    // Refresh providers just like after insert.
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(recentTransactionsProvider);
    ref.invalidate(allTransactionsProvider);
    ref.invalidate(expenseCategoryDistributionProvider);
    ref.invalidate(walletsListProvider);

    if (mounted) Navigator.pop(context);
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
                            'Ubah Catatan Transaksi',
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
                          ButtonSegment(value: 'expense', label: Text('Pengeluaran', style: TextStyle(fontSize: 12)), icon: Icon(Icons.arrow_upward, size: 16)),
                          ButtonSegment(value: 'income', label: Text('Pemasukan', style: TextStyle(fontSize: 12)), icon: Icon(Icons.arrow_downward, size: 16)),
                          ButtonSegment(value: 'transfer', label: Text('Pindah Saldo', style: TextStyle(fontSize: 12)), icon: Icon(Icons.swap_horiz, size: 16)),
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
                        validator: (value) => (value == null || value.trim().isEmpty) ? 'Masukkan jumlah uang' : null,
                      ),
                      const SizedBox(height: 14),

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
                        child: const Text('Simpan Perubahan'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
