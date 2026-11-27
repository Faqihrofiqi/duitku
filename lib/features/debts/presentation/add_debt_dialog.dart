import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/debt_model.dart';
import '../controllers/debt_controller.dart';

class AddDebtDialog extends ConsumerStatefulWidget {
  const AddDebtDialog({super.key});

  @override
  ConsumerState<AddDebtDialog> createState() => _AddDebtDialogState();
}

class _AddDebtDialogState extends ConsumerState<AddDebtDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String _type = 'debt'; // 'debt' (Hutang Saya) vs 'receivable' (Piutang Saya)
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _selectDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked != null) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _saveDebt() async {
    if (!_formKey.currentState!.validate()) return;

    final amount = CurrencyFormatter.parseAmount(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jumlah uang harus lebih dari 0')),
      );
      return;
    }

    final debt = Debt(
      personName: _nameController.text.trim(),
      type: _type,
      totalAmount: amount,
      paidAmount: 0.0,
      dueDate: _dueDate,
      status: 'unpaid',
      note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
    );

    await ref.read(debtActionProvider.notifier).addDebt(debt);

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_type == 'debt' ? 'Hutang' : 'Piutang'} berhasil dicatat!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        padding: const EdgeInsets.all(22),
        constraints: const BoxConstraints(maxWidth: 460),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Catat Hutang / Piutang',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'debt',
                      label: Text('Saya Berhutang', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.outbox, size: 16),
                    ),
                    ButtonSegment(
                      value: 'receivable',
                      label: Text('Orang Pinjam ke Saya', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.move_to_inbox, size: 16),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (Set<String> newSelection) {
                    setState(() => _type = newSelection.first);
                  },
                ),
                const SizedBox(height: 16),

                // Person Name
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: _type == 'debt' ? 'Nama Orang / Pemberi Pinjaman' : 'Nama Orang yang Pinjam Uang',
                    hintText: 'Contoh: Budi, Teman Kantor, Toko Bangunan, dsb.',
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Masukkan nama orang / pihak';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                // Amount
                TextFormField(
                  controller: _amountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    labelText: 'Jumlah Uang Pinjaman',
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
                const SizedBox(height: 12),

                // Due Date Picker
                InkWell(
                  onTap: _selectDueDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Batas Waktu Pembayaran (Jatuh Tempo)',
                      prefixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                    child: Text(
                      CurrencyFormatter.formatDate(_dueDate),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Note
                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan Keperluan (Opsional)',
                    hintText: 'Misal: Untuk modal belanja, beli bahan, dll.',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 20),

                ElevatedButton(
                  onPressed: _saveDebt,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _type == 'debt' ? AppTheme.debtOrange : AppTheme.receivableBlue,
                  ),
                  child: Text(_type == 'debt' ? 'Simpan Catatan Hutang' : 'Simpan Catatan Piutang'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
