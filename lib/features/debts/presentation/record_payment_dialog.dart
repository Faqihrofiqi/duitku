import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/debt_model.dart';
import '../../../data/models/debt_payment_model.dart';
import '../../../data/models/wallet_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../controllers/debt_controller.dart';

class RecordPaymentDialog extends ConsumerStatefulWidget {
  final Debt debt;

  const RecordPaymentDialog({super.key, required this.debt});

  @override
  ConsumerState<RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends ConsumerState<RecordPaymentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  int? _selectedWalletId;
  DateTime _paymentDate = DateTime.now();
  List<Wallet> _wallets = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    final db = ref.read(dbHelperProvider);
    final wallets = await db.getWallets();
    if (mounted) {
      setState(() {
        _wallets = wallets;
        if (wallets.isNotEmpty) {
          _selectedWalletId = wallets.first.id;
        }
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

  Future<void> _submitPayment() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWalletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih dompet / rekening terlebih dahulu')),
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

    if (amount > widget.debt.remainingAmount) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nominal melebihi sisa ${CurrencyFormatter.format(widget.debt.remainingAmount)}',
          ),
        ),
      );
      return;
    }

    final payment = DebtPayment(
      debtId: widget.debt.id!,
      walletId: _selectedWalletId!,
      amount: amount,
      paymentDate: _paymentDate,
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
    );

    await ref.read(debtActionProvider.notifier).recordPayment(payment, widget.debt);

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pembayaran cicilan berhasil dicatat & saldo diperbarui!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDebt = widget.debt.type == 'debt';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        padding: const EdgeInsets.all(22),
        constraints: const BoxConstraints(maxWidth: 440),
        child: _isLoading
            ? const SizedBox(height: 180, child: Center(child: CircularProgressIndicator()))
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isDebt ? 'Bayar Hutang' : 'Terima Uang Piutang',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Target Info Card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isDebt ? Icons.outbox : Icons.move_to_inbox,
                              color: isDebt ? AppTheme.debtOrange : AppTheme.receivableBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.debt.personName,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  Text(
                                    'Sisa Belum Lunas: ${CurrencyFormatter.format(widget.debt.remainingAmount)}',
                                    style: const TextStyle(color: AppTheme.mutedText, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Nominal
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          labelText: 'Jumlah Uang Dibayar',
                          prefixText: 'Rp ',
                          helperText: 'Maks: ${CurrencyFormatter.format(widget.debt.remainingAmount)}',
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Masukkan jumlah uang';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),

                      // Wallet Selector
                      DropdownButtonFormField<int>(
                        value: _selectedWalletId,
                        decoration: InputDecoration(
                          labelText: isDebt ? 'Ambil Dari Dompet / Rekening' : 'Masuk ke Dompet / Rekening',
                          prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
                        ),
                        items: _wallets.map((w) {
                          return DropdownMenuItem<int>(
                            value: w.id,
                            child: Text('${w.name} (${CurrencyFormatter.format(w.currentBalance)})'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedWalletId = val),
                      ),
                      const SizedBox(height: 12),

                      // Note
                      TextFormField(
                        controller: _noteController,
                        decoration: const InputDecoration(
                          labelText: 'Catatan (Opsional)',
                          hintText: 'Misal: Cicilan ke-1 / pelunasan',
                          prefixIcon: Icon(Icons.edit_note_rounded),
                        ),
                      ),
                      const SizedBox(height: 20),

                      ElevatedButton(
                        onPressed: _submitPayment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDebt ? AppTheme.debtOrange : AppTheme.receivableBlue,
                        ),
                        child: Text(isDebt ? 'Simpan Pembayaran Hutang' : 'Simpan Penerimaan Piutang'),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}
