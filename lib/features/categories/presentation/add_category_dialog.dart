import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/category_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../controllers/categories_controller.dart';

/// Dialog to add a new custom category.
class AddCategoryDialog extends ConsumerStatefulWidget {
  const AddCategoryDialog({super.key});

  @override
  ConsumerState<AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends ConsumerState<AddCategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _iconController = TextEditingController();
  final _colorController = TextEditingController();

  String _type = 'expense'; // 'income' or 'expense'
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _iconController.dispose();
    _colorController.dispose();
    super.dispose();
  }

  Future<void> _saveCategory() async {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameController.text.trim();
    final icon = _iconController.text.trim().isEmpty ? 'category' : _iconController.text.trim();
    final color = int.tryParse(_colorController.text.trim()) ?? 0xFF64748B;

    final category = Category(
      name: name,
      type: _type,
      icon: icon,
      color: color,
    );

    setState(() => _isLoading = true);
    await ref.read(dbHelperProvider).insertCategory(category);
    // Refresh category list
    ref.invalidate(categoriesProvider);
    setState(() => _isLoading = false);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 400),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Tambah Kategori', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'income', label: Text('Pemasukan'), icon: Icon(Icons.arrow_downward, size: 16)),
                    ButtonSegment(value: 'expense', label: Text('Pengeluaran'), icon: Icon(Icons.arrow_upward, size: 16)),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nama Kategori'),
                  validator: (v) => v == null || v.trim().isEmpty ? 'Masukkan nama' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _iconController,
                  decoration: const InputDecoration(labelText: 'Icon (nama material icon)', hintText: 'contoh: restaurant'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _colorController,
                  decoration: const InputDecoration(labelText: 'Warna (hex, contoh: 0xFF10B981)', hintText: '0xFF10B981'),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _isLoading ? null : _saveCategory,
                  style: ElevatedButton.styleFrom(backgroundColor: _type == 'income' ? AppTheme.incomeGreen : AppTheme.expenseRed),
                  child: _isLoading ? const CircularProgressIndicator(color: Colors.white) : const Text('Simpan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
