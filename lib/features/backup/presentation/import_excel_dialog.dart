import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/services/excel_import_service.dart';
import '../../../core/services/excel_parser_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/wallet_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../debts/controllers/debt_controller.dart';
import '../../transactions/presentation/transaction_list_screen.dart';

class ImportExcelDialog extends ConsumerStatefulWidget {
  const ImportExcelDialog({super.key});

  @override
  ConsumerState<ImportExcelDialog> createState() => _ImportExcelDialogState();
}

class _ImportExcelDialogState extends ConsumerState<ImportExcelDialog> {
  final _parserService = ExcelParserService.instance;
  final _importService = ExcelImportService.instance;

  bool _isLoading = false;
  ExcelParseSummary? _summary;
  List<Wallet> _wallets = [];
  int? _selectedWalletId;
  bool _overwriteExisting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadWallets();
    _checkDefaultFile();
  }

  Future<void> _loadWallets() async {
    final list = await DatabaseHelper.instance.getWallets();
    if (mounted) {
      setState(() {
        _wallets = list;
        if (list.isNotEmpty) {
          _selectedWalletId = list.first.id;
        }
      });
    }
  }

  Future<void> _checkDefaultFile() async {
    // Check if Buku Kas 02-Okt-2026.xls exists in root folder or current directory
    final rootFile = File('Buku Kas 02-Okt-2026.xls');
    if (await rootFile.exists()) {
      _parseFile(rootFile);
    }
  }

  Future<void> _pickExcelFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xls', 'xlsx'],
      );

      if (result == null || result.files.single.path == null) {
        return;
      }

      final file = File(result.files.single.path!);
      await _parseFile(file);
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal membuka file Excel: $e';
      });
    }
  }

  Future<void> _parseFile(File file) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final bytes = await file.readAsBytes();
      final summary = _parserService.parseBytes(bytes, file.path.split(Platform.pathSeparator).last);

      setState(() {
        _summary = summary;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal membaca format Excel: $e';
        _isLoading = false;
      });
    }
  }

  void _refreshProviders() {
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(recentTransactionsProvider);
    ref.invalidate(allTransactionsProvider);
    ref.invalidate(expenseCategoryDistributionProvider);
    ref.invalidate(walletsListProvider);
    ref.invalidate(debtsListProvider);
    ref.read(transactionFilterMonthProvider.notifier).setMonth(null);
  }

  Future<void> _executeImport() async {
    if (_summary == null || _selectedWalletId == null) return;

    setState(() => _isLoading = true);

    final result = await _importService.importSummary(
      summary: _summary!,
      walletId: _selectedWalletId!,
      overwriteExisting: _overwriteExisting,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result.success) {
      _refreshProviders();
      Navigator.pop(context, true);

      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: AppTheme.incomeGreen, size: 28),
                SizedBox(width: 8),
                Text('Impor Berhasil!'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.message, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Pemasukan:', style: TextStyle(fontSize: 12)),
                          Text(CurrencyFormatter.format(result.totalIncome),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.incomeGreen, fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Pengeluaran:', style: TextStyle(fontSize: 12)),
                          Text(CurrencyFormatter.format(result.totalExpense),
                              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.expenseRed, fontSize: 13)),
                        ],
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Arus Kas Bersih:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          Text(
                            CurrencyFormatter.format(result.totalIncome - result.totalExpense),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: (result.totalIncome - result.totalExpense) >= 0 ? AppTheme.incomeGreen : AppTheme.expenseRed,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
                child: const Text('OK, Lihat Dashboard'),
              ),
            ],
          );
        },
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppTheme.expenseRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.table_chart_rounded, color: AppTheme.incomeGreen, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Impor Data Excel', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('Format .xls (Buku Kas) / .xlsx', style: TextStyle(fontSize: 12, color: AppTheme.mutedText)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_errorMessage!, style: const TextStyle(color: AppTheme.expenseRed, fontSize: 13)),
                ),
                const SizedBox(height: 12),
              ],

              // Button to Pick Excel File
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isLoading ? null : _pickExcelFile,
                  icon: const Icon(Icons.file_upload_outlined),
                  label: Text(_summary == null ? 'Pilih File Excel (.xls / .xlsx)' : 'Ganti File Excel'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: AppTheme.primaryLight),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),

              if (_isLoading) ...[
                const SizedBox(height: 24),
                const Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Membaca file Excel...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ] else if (_summary != null) ...[
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 10),

                // Preview Info Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.insert_drive_file, size: 18, color: AppTheme.accent),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _summary!.fileName,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${_summary!.transactions.length} Transaksi',
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_summary!.startDate != null && _summary!.endDate != null) ...[
                        Text(
                          'Periode: ${CurrencyFormatter.formatDate(_summary!.startDate!)} - ${CurrencyFormatter.formatDate(_summary!.endDate!)}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.mutedText),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Pemasukan', style: TextStyle(fontSize: 11, color: AppTheme.incomeGreen)),
                                  const SizedBox(height: 2),
                                  Text(
                                    CurrencyFormatter.format(_summary!.totalIncome),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.incomeGreen),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Pengeluaran', style: TextStyle(fontSize: 11, color: AppTheme.expenseRed)),
                                  const SizedBox(height: 2),
                                  Text(
                                    CurrencyFormatter.format(_summary!.totalExpense),
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.expenseRed),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Wallet Selection
                const Text('Pilih Dompet Tujuan Impor:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int>(
                  value: _selectedWalletId,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _wallets.map((w) {
                    return DropdownMenuItem<int>(
                      value: w.id,
                      child: Text('${w.name} (${CurrencyFormatter.format(w.currentBalance)})'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() => _selectedWalletId = val);
                  },
                ),

                const SizedBox(height: 16),

                // Mode Option
                const Text('Mode Impor:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                RadioListTile<bool>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tambahkan ke transaksi saat ini (Append)', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Transaksi baru akan digabungkan tanpa menghapus data lama', style: TextStyle(fontSize: 11)),
                  value: false,
                  groupValue: _overwriteExisting,
                  onChanged: (val) => setState(() => _overwriteExisting = val!),
                ),
                RadioListTile<bool>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Timpa seluruh data transaksi (Overwrite)', style: TextStyle(fontSize: 13, color: AppTheme.expenseRed)),
                  subtitle: const Text('Menghapus data transaksi lama dan mengganti dengan file Excel ini', style: TextStyle(fontSize: 11)),
                  value: true,
                  groupValue: _overwriteExisting,
                  onChanged: (val) => setState(() => _overwriteExisting = val!),
                ),

                const SizedBox(height: 18),

                // Action Buttons
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _executeImport,
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text('Impor ${_summary!.transactions.length} Transaksi'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.incomeGreen,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
