import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../routes/app_routes.dart';
import '../../../data/models/sermon_model.dart';
import '../../../data/services/sermons_repository.dart';

class SermonsController extends GetxController {
  final repository = Get.find<SermonsRepository>();

  var isLoading = true.obs;
  var gateLoading = false.obs;
  var categories = <Map<String, dynamic>>[].obs;
  var sermons = <SermonModel>[].obs;

  var selectedCategoryKey = "".obs;
  var selectedCategoryApiId = "".obs;
  var selectedCategoryName = "".obs;
  var selectedCategoryIndex = (-1).obs;
  final searchQuery = "".obs;
  final searchController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    loadInitialData();
  }

  // 🔥 ROBUST ID EXTRACTION: Backend uses _id for MongoDB
  String getCategoryApiId(Map<String, dynamic> category) {
    final rawId = category['_id'] ?? category['id'];
    final id = rawId?.toString().trim() ?? '';
    return id;
  }

  String getCategoryName(Map<String, dynamic> category) {
    return (category['name'] ?? 'Untitled').toString();
  }

  String getCategoryKey(Map<String, dynamic> category) {
    final apiId = getCategoryApiId(category);
    if (apiId.isNotEmpty) {
      return apiId;
    }
    return getCategoryName(category).trim().toLowerCase();
  }

  List<Map<String, dynamic>> _dedupeCategoriesByName(
    List<Map<String, dynamic>> source,
  ) {
    final seen = <String>{};
    final result = <Map<String, dynamic>>[];

    for (final cat in source) {
      final name = getCategoryName(cat).trim().toLowerCase();
      if (name.isEmpty) continue;
      if (seen.contains(name)) continue;
      seen.add(name);
      result.add(cat);
    }

    return result;
  }

  void filterSermons(String query) {
    searchQuery.value = query;
  }

  final error = RxnString();
  Future<void>? _pending;
  Future<void> loadInitialData() =>
      _pending ??= _load().whenComplete(() => _pending = null);
  Future<void> _load() async {
    error.value = null;
    isLoading(true);
    try {
      final cats = await repository.getCategories();
      final groups = await Future.wait(
        cats.map((c) => repository.getSermonsByCategory(getCategoryApiId(c))),
      );
      categories.assignAll([
        {'_id': 'all', 'name': 'All'},
        ..._dedupeCategoriesByName(cats),
      ]);
      final index = categories.indexWhere(
        (c) => getCategoryApiId(c) == selectedCategoryApiId.value,
      );
      selectCategoryAt(index < 0 ? 0 : index);
      sermons.assignAll(
        {
          for (final group in groups)
            for (final s in group) s.id: s,
        }.values,
      );
    } catch (_) {
      error.value = 'Unable to load teachings.';
    } finally {
      isLoading(false);
    }
  }

  void selectCategoryAt(int index) {
    if (index < 0 || index >= categories.length) return;
    final c = categories[index];
    selectedCategoryIndex.value = index;
    selectedCategoryApiId.value = getCategoryApiId(c);
    selectedCategoryKey.value = getCategoryKey(c);
    selectedCategoryName.value = getCategoryName(c);
  }

  Map<String, dynamic>? categoryFor(SermonModel teaching) =>
      categories.firstWhereOrNull(
        (category) => getCategoryApiId(category) == teaching.seriesId,
      );

  String seriesFor(SermonModel teaching) {
    final category = categoryFor(teaching);
    return category == null ? teaching.series : getCategoryName(category);
  }

  String seriesCoverFor(SermonModel teaching) {
    final category = categoryFor(teaching);
    if (category == null) return teaching.imageUrl;
    return category['imageUrl']?.toString().trim() ?? '';
  }
  List<SermonModel> get filteredSermons {
    final category = selectedCategoryApiId.value,
        query = searchQuery.value.trim().toLowerCase();
    return sermons
        .where(
          (s) =>
              (category == 'all' || category == s.seriesId) &&
              s.title.toLowerCase().contains(query),
        )
        .toList();
  }

  Future<void> onSermonTap(SermonModel sermon, {VoidCallback? open}) async {
    if (sermon.comingSoon) return;
    if (open != null) {
      open();
    } else {
      Get.toNamed(Routes.SERMON_DETAILS, arguments: sermon);
    }
  }
}
