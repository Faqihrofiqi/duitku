import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/database/database_helper.dart';
import '../../../core/services/report_export_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/wallet_model.dart';

class ExportReportDialog extends StatefulWidget {
  const ExportReportDialog({super.key});

  @override
  State<ExportReportDialog> createState() => _ExportReportDialogState();
}

class _ExportReportDialogState extends State<ExportReportDialog> {
  final _exportService = ReportExportService.instance;

  String _periodChoice = 'this_month'; // 'all', 'this_month', 'last_30_days', 'custom'
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  int? _selectedWalletId;
  String? _selectedType; // null, 'income', 'expense'

  List<Wallet> _wallets = [];
  bool _isLoading = false;
  String? _loadingText;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    final list = await DatabaseHelper.instance.getWallets();
    if (mounted) {
      setState(() {
        _wallets = list;
      });
    }
  }

  ExportFilter _buildFilter() {
    DateTime? start;
    DateTime? end;
    final now = DateTime.now();

    if (_periodChoice == 'this_month') {
      start = DateTime(now.year, now.month, 1);
      end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
    } else if (_periodChoice == 'last_30_days') {
      start = now.subtract(const Duration(days: 30));
      end = now;
    } else if (_periodChoice == 'custom') {
      start = _customStartDate;
      end = _customEndDate;
    }

    return ExportFilter(
      startDate: start,
      endDate: end,
      walletId: _selectedWalletId,
      type: _selectedType,
    );
  }

  Future<void> _exportExcel() async {
    setState(() {
      _isLoading = true;
      _loadingText = 'Membuat Laporan Excel (.xlsx)...';
    });

    final filter = _buildFilter();
    final result = await _exportService.exportToExcel(filter);

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result.success && result.file != null) {
      Navigator.pop(context);
      _showExportSuccessDialog('Excel (.xlsx)', result.file!);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message), backgroundColor: AppTheme.expenseRed),
      );
    }
  }

  Future<void> _exportPdf() async {
    setState(() {
      _isLoading = true;
      _loadingText = 'Membuat Laporan PDF (.pdf)...';
    });

    final filter = _buildFilter();
    final result = await _exportService.exportToPdf(filter);

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result.success && result.file != null) {
      Navigator.pop(context);
      _showExportSuccessDialog('PDF (.pdf)', result.file!);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message), backgroundColor: AppTheme.expenseRed),
      );
    }
  }

  void _showExportSuccessDialog(String formatName, File file) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppTheme.incomeGreen, size: 28),
              const SizedBox(width: 8),
              Expanded(child: Text('Laporan $formatName Siap!')),
            ],
          ),
          content: Text(
            'File laporan telah berhasil dibuat:\n${file.path.split(Platform.pathSeparator).last}\n\nApakah Anda ingin membagikan atau menyimpan file ini?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Bagikan / Simpan File'),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
              onPressed: () {
                Navigator.pop(context);
                _exportService.shareFile(file, 'Laporan Keuangan Duitku');
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: _customStartDate != null && _customEndDate != null
          ? DateTimeRange(start: _customStartDate!, end: _customEndDate!)
          : DateTimeRange(start: DateTime(now.year, now.month, 1), end: now),
    );

    if (picked != null) {
      setState(() {
        _periodChoice = 'custom';
        _customStartDate = picked.start;
        _customEndDate = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 480),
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
                      color: const Color(0xFFE0F2FE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.download_rounded, color: AppTheme.accent, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Download Laporan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('Ekspor ke Excel (.xlsx) atau PDF (.pdf)', style: TextStyle(fontSize: 12, color: AppTheme.mutedText)),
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

              if (_isLoading) ...[
                const SizedBox(height: 24),
                Center(
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(_loadingText ?? 'Sedang memproses...', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ] else ...[
                // Filter 1: Periode Waktu
                const Text('Periode Laporan:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Bulan Ini'),
                      selected: _periodChoice == 'this_month',
                      onSelected: (val) => setState(() => _periodChoice = 'this_month'),
                    ),
                    ChoiceChip(
                      label: const Text('30 Hari Terakhir'),
                      selected: _periodChoice == 'last_30_days',
                      onSelected: (val) => setState(() => _periodChoice = 'last_30_days'),
                    ),
                    ChoiceChip(
                      label: const Text('Semua Waktu'),
                      selected: _periodChoice == 'all',
                      onSelected: (val) => setState(() => _periodChoice = 'all'),
                    ),
                    ChoiceChip(
                      label: Text(
                        _periodChoice == 'custom' && _customStartDate != null && _customEndDate != null
                            ? '${CurrencyFormatter.formatDate(_customStartDate!)} - ${CurrencyFormatter.formatDate(_customEndDate!)}'
                            : 'Pilih Tanggal...',
                      ),
                      selected: _periodChoice == 'custom',
                      onSelected: (val) => _pickCustomDateRange(),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Filter 2: Pilih Dompet
                const Text('Dompet:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  value: _selectedWalletId,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Semua Dompet'),
                    ),
                    ..._wallets.map((w) {
                      return DropdownMenuItem<int?>(
                        value: w.id,
                        child: Text(w.name),
                      );
                    }),
                  ],
                  onChanged: (val) => setState(() => _selectedWalletId = val),
                ),

                const SizedBox(height: 16),

                // Filter 3: Jenis Transaksi
                const Text('Jenis Transaksi:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String?>(
                  value: _selectedType,
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Semua Transaksi (Pemasukan & Pengeluaran)'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'income',
                      child: Text('Pemasukan Saja'),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'expense',
                      child: Text('Pengeluaran Saja'),
                    ),
                  ],
                  onChanged: (val) => setState(() => _selectedType = val),
                ),

                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 12),

                // Download Buttons
                const Text('Pilih Format Download:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 12),

                Row(
                  children: [
                    // Excel Button
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _exportExcel,
                        icon: const Icon(Icons.table_view_rounded, size: 18),
                        label: const Text('Excel (.xlsx)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // PDF Button
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _exportPdf,
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: const Text('PDF (.pdf)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
