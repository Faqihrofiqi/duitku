import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../database/database_helper.dart';

class BackupResult {
  final bool success;
  final String message;
  final File? file;

  BackupResult({required this.success, required this.message, this.file});
}

class RestoreResult {
  final bool success;
  final String message;
  final int totalRecords;

  RestoreResult({required this.success, required this.message, this.totalRecords = 0});
}

class BackupService {
  static final BackupService instance = BackupService._init();
  BackupService._init();

  /// 1. Export Data to JSON File
  Future<BackupResult> exportToJson() async {
    try {
      final db = await DatabaseHelper.instance.database;

      final wallets = await db.query('wallets');
      final categories = await db.query('categories');
      final transactions = await db.query('transactions');
      final debts = await db.query('debts');
      final debtPayments = await db.query('debt_payments');

      final backupData = {
        'app': 'Duitku',
        'version': 1,
        'exported_at': DateTime.now().toIso8601String(),
        'summary': {
          'wallets': wallets.length,
          'categories': categories.length,
          'transactions': transactions.length,
          'debts': debts.length,
          'debt_payments': debtPayments.length,
        },
        'data': {
          'wallets': wallets,
          'categories': categories,
          'transactions': transactions,
          'debts': debts,
          'debt_payments': debtPayments,
        },
      };

      final jsonString = const JsonEncoder.withIndent('  ').convert(backupData);

      final dateStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'duitku_backup_$dateStr.json';

      final dir = await getApplicationDocumentsDirectory();
      final backupFile = File(join(dir.path, fileName));
      await backupFile.writeAsString(jsonString);

      return BackupResult(
        success: true,
        message: 'Backup JSON berhasil dibuat: $fileName',
        file: backupFile,
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'Gagal membuat backup: $e',
      );
    }
  }

  /// 2. Share Backup File (WhatsApp, Google Drive, Email, etc.)
  Future<void> shareBackupFile(File file) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Backup Data Keuangan Duitku',
        text: 'File cadangan data keuangan Duitku (${basename(file.path)})',
      ),
    );
  }

  /// 3. Pick File from Storage & Restore
  Future<RestoreResult> pickAndRestoreJson() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result == null || result.files.single.path == null) {
        return RestoreResult(success: false, message: 'Pemilihan file dibatalkan');
      }

      final file = File(result.files.single.path!);
      final content = await file.readAsString();

      return await restoreFromJson(content);
    } catch (e) {
      return RestoreResult(success: false, message: 'Gagal membaca file: $e');
    }
  }

  /// 4. Restore Database from JSON content
  Future<RestoreResult> restoreFromJson(String jsonString) async {
    try {
      final dynamic decoded = jsonDecode(jsonString);
      if (decoded is! Map<String, dynamic> || decoded['app'] != 'Duitku') {
        return RestoreResult(
          success: false,
          message: 'Format file tidak valid. Pastikan file backup berasal dari aplikasi Duitku.',
        );
      }

      final data = decoded['data'] as Map<String, dynamic>?;
      if (data == null) {
        return RestoreResult(
          success: false,
          message: 'Data backup kosong atau rusak.',
        );
      }

      final wallets = (data['wallets'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final categories = (data['categories'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final transactions = (data['transactions'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final debts = (data['debts'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final debtPayments = (data['debt_payments'] as List?)?.cast<Map<String, dynamic>>() ?? [];

      final db = await DatabaseHelper.instance.database;

      int restoredCount = 0;

      await db.transaction((txn) async {
        // Clear existing data safely
        await txn.delete('debt_payments');
        await txn.delete('transactions');
        await txn.delete('debts');
        await txn.delete('categories');
        await txn.delete('wallets');

        // Restore Wallets
        for (var item in wallets) {
          await txn.insert('wallets', item);
          restoredCount++;
        }

        // Restore Categories
        for (var item in categories) {
          await txn.insert('categories', item);
          restoredCount++;
        }

        // Restore Transactions
        for (var item in transactions) {
          await txn.insert('transactions', item);
          restoredCount++;
        }

        // Restore Debts
        for (var item in debts) {
          await txn.insert('debts', item);
          restoredCount++;
        }

        // Restore Debt Payments
        for (var item in debtPayments) {
          await txn.insert('debt_payments', item);
          restoredCount++;
        }
      });

      return RestoreResult(
        success: true,
        message: 'Data berhasil dipulihkan! Total $restoredCount data diperbarui.',
        totalRecords: restoredCount,
      );
    } catch (e) {
      return RestoreResult(
        success: false,
        message: 'Gagal memulihkan database: $e',
      );
    }
  }

  /// 5. Get List of Existing Local Backups in App Storage
  Future<List<File>> getLocalBackupFiles() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final files = dir.listSync();
      return files
          .whereType<File>()
          .where((f) => basename(f.path).startsWith('duitku_backup_') && f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    } catch (_) {
      return [];
    }
  }
}
