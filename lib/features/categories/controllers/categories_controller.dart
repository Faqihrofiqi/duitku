import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/category_model.dart';
import '../../dashboard/controllers/dashboard_controller.dart';

// Provider for all categories (both income and expense)
final categoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) async {
  final db = ref.watch(dbHelperProvider);
  return await db.getCategories();
});
