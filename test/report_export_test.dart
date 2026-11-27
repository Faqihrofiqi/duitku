import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:duitku/core/services/report_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const MethodChannel channel = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    channel,
    (MethodCall methodCall) async {
      return '.';
    },
  );

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  test('Generates Excel and PDF reports without error', () async {
    final filter = ExportFilter();
    final excelResult = await ReportExportService.instance.exportToExcel(filter);
    expect(excelResult.success, isTrue, reason: excelResult.message);
    expect(excelResult.file, isNotNull);
    expect(excelResult.file!.existsSync(), isTrue);

    final pdfResult = await ReportExportService.instance.exportToPdf(filter);
    expect(pdfResult.success, isTrue, reason: pdfResult.message);
    expect(pdfResult.file, isNotNull);
    expect(pdfResult.file!.existsSync(), isTrue);
  });
}
