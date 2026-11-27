import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' show basename;
import '../../../core/services/backup_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../about/presentation/about_dialog.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../debts/controllers/debt_controller.dart';
import '../../transactions/presentation/transaction_list_screen.dart';
import 'import_excel_dialog.dart';
import 'export_report_dialog.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  ConsumerState<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen> {
  final _backupService = BackupService.instance;
  bool _isLoading = false;
  List<File> _localBackups = [];

  @override
  void initState() {
    super.initState();
    _loadLocalBackups();
  }

  Future<void> _loadLocalBackups() async {
    final list = await _backupService.getLocalBackupFiles();
    if (mounted) {
      setState(() {
        _localBackups = list;
      });
    }
  }

  void _refreshAllProviders() {
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(recentTransactionsProvider);
    ref.invalidate(allTransactionsProvider);
    ref.invalidate(expenseCategoryDistributionProvider);
    ref.invalidate(walletsListProvider);
    ref.invalidate(debtsListProvider);
    ref.read(transactionFilterMonthProvider.notifier).setMonth(null);
  }

  Future<void> _createBackup() async {
    setState(() => _isLoading = true);
    final result = await _backupService.exportToJson();
    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result.success && result.file != null) {
      await _loadLocalBackups();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppTheme.incomeGreen,
        ),
      );

      // Offer to share immediately
      _showShareDialog(result.file!);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppTheme.expenseRed,
        ),
      );
    }
  }

  Future<void> _pickAndRestore() async {
    final confirm = await _showRestoreWarningDialog();
    if (confirm != true) return;

    setState(() => _isLoading = true);
    final result = await _backupService.pickAndRestoreJson();
    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result.success) {
      _refreshAllProviders();
      await _loadLocalBackups();
      _showSuccessDialog(result.message);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppTheme.expenseRed,
        ),
      );
    }
  }

  Future<void> _restoreFromLocalFile(File file) async {
    final confirm = await _showRestoreWarningDialog();
    if (confirm != true) return;

    setState(() => _isLoading = true);
    final content = await file.readAsString();
    final result = await _backupService.restoreFromJson(content);
    setState(() => _isLoading = false);

    if (!mounted) return;

    if (result.success) {
      _refreshAllProviders();
      _showSuccessDialog(result.message);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppTheme.expenseRed,
        ),
      );
    }
  }

  Future<bool?> _showRestoreWarningDialog() {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.expenseRed),
              SizedBox(width: 8),
              Text('Peringatan Pemulihan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: const Text(
            'Memulihkan data akan menggantikan seluruh data transaksi, dompet, dan hutang saat ini dengan data dari file cadangan.\n\nApakah Anda yakin ingin melanjutkan?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.expenseRed),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ya, Pulihkan Data'),
            ),
          ],
        );
      },
    );
  }

  void _showSuccessDialog(String message) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AppTheme.incomeGreen),
              SizedBox(width: 8),
              Text('Pemulihan Sukses'),
            ],
          ),
          content: Text(message),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  void _showShareDialog(File file) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Cadangan Berhasil Dibuat!'),
          content: const Text(
            'Apakah Anda ingin mengirim atau menyimpan file cadangan ini ke Google Drive, WhatsApp, atau folder lain?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Nanti Saja'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Bagikan File'),
              onPressed: () {
                Navigator.pop(context);
                _backupService.shareBackupFile(file);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadangan & Pemulihan Data'),
        actions: [
          IconButton(
            tooltip: 'Tentang Aplikasi',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => AboutDialogWidget.show(context),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Sedang memproses database...', style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Info Box
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.security_rounded, color: AppTheme.primaryLight, size: 28),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Aplikasi ini sepenuhnya offline. Untuk menghindari kehilangan data, rutin buat file cadangan ke Google Drive atau WhatsApp.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF334155), height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Card 1: Buat Cadangan (Export)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(0xFFE0F2FE),
                            child: Icon(Icons.cloud_upload_outlined, color: AppTheme.accent),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Cadangkan Data (Backup)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                Text('Simpan seluruh saldo, transaksi, dan hutang ke file .json', style: TextStyle(fontSize: 12, color: AppTheme.mutedText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _createBackup,
                          icon: const Icon(Icons.file_download_outlined, size: 18),
                          label: const Text('Buat Cadangan Baru'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Card 2: Pulihkan Data (Restore)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(0xFFDCFCE7),
                            child: Icon(Icons.settings_backup_restore_rounded, color: AppTheme.incomeGreen),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Pulihkan Data (Restore)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                Text('Impor data dari file backup Duitku (.json)', style: TextStyle(fontSize: 12, color: AppTheme.mutedText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _pickAndRestore,
                          icon: const Icon(Icons.file_open_outlined, size: 18),
                          label: const Text('Pilih File Cadangan dari HP'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFFCBD5E1)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Card 2.5: Impor dari Excel (.xls / .xlsx)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(0xFFFEF3C7),
                            child: Icon(Icons.table_chart_rounded, color: Color(0xFFD97706)),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Impor dari Excel (.xls / .xlsx)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                Text('Impor catatan Buku Kas atau file Excel transaksi', style: TextStyle(fontSize: 12, color: AppTheme.mutedText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => const ImportExcelDialog(),
                            );
                          },
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: const Text('Impor File Excel'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Card 2.6: Download Laporan (Excel & PDF)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(0xFFE0F2FE),
                            child: Icon(Icons.picture_as_pdf_rounded, color: AppTheme.primary),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Download Laporan (PDF / Excel)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                Text('Cetak laporan bulanan/kustom ke file PDF atau Excel', style: TextStyle(fontSize: 12, color: AppTheme.mutedText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => const ExportReportDialog(),
                            );
                          },
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Download Laporan Keuangan'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Card 3: File Cadangan Lokal Tersimpan
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Cadangan di Perangkat Ini',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    Text(
                      '${_localBackups.length} File',
                      style: const TextStyle(fontSize: 12, color: AppTheme.mutedText),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (_localBackups.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Center(
                      child: Text(
                        'Belum ada riwayat file cadangan di penyimpanan lokal.',
                        style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
                      ),
                    ),
                  )
                else
                  ..._localBackups.map((file) {
                    final modified = file.lastModifiedSync();
                    final sizeKb = (file.lengthSync() / 1024).toStringAsFixed(1);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFFF1F5F9),
                          child: Icon(Icons.insert_drive_file_outlined, color: AppTheme.primaryLight, size: 20),
                        ),
                        title: Text(
                          basename(file.path),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${CurrencyFormatter.formatDate(modified)} • $sizeKb KB',
                          style: const TextStyle(fontSize: 11, color: AppTheme.mutedText),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Bagikan / Kirim',
                              icon: const Icon(Icons.share_rounded, size: 18, color: AppTheme.accent),
                              onPressed: () => _backupService.shareBackupFile(file),
                            ),
                            IconButton(
                              tooltip: 'Pulihkan',
                              icon: const Icon(Icons.restore_rounded, size: 20, color: AppTheme.incomeGreen),
                              onPressed: () => _restoreFromLocalFile(file),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: 24),
                // Card 4: Developer Info Card (Bondowoso Tech)
                InkWell(
                  onTap: () => AboutDialogWidget.show(context),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Color(0xFFE0E7FF),
                          child: Icon(Icons.code_rounded, color: AppTheme.primary, size: 20),
                        ),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Duitku v1.0.0+1', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textDark)),
                              Text('Pengembang: Bondowoso Tech', style: TextStyle(fontSize: 11, color: AppTheme.primary, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: AppTheme.mutedText),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
