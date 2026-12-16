import 'package:get/get.dart';
import '../api_constants.dart';
import '../models/sermon_model.dart';
import 'auth_service.dart';

class SermonsRepository extends GetConnect {
  final _auth = Get.find<AuthService>();

  @override
  void onInit() {
    httpClient.baseUrl = ApiConstants.baseUrl;
    super.onInit();
  }

  // GET /api/sermons/categories
  Future<List<Map<String, dynamic>>> getCategories() async {
    final res = await get(
      "/sermons/categories",
      headers: {'Authorization': 'Bearer ${_auth.authToken}'},
    );
    if (res.isOk) {
      return List<Map<String, dynamic>>.from(res.body['data'] ?? []);
    }
    throw StateError('Unable to load teachings');
  }

  // GET /api/sermons/all OR /api/sermons?categoryId=...
  Future<List<SermonModel>> getSermonsByCategory(String categoryId) async {
    // For "All", use the dedicated endpoint requested by backend.
    final String endpoint = (categoryId == "all")
        ? "/sermons/all"
        : "/sermons?categoryId=$categoryId";

    final res = await get(
      endpoint,
      headers: {'Authorization': 'Bearer ${_auth.authToken}'},
    );

    if (res.isOk) {
      final List data = res.body['data'] ?? [];
      return data.map((e) => SermonModel.fromJson(e)).toList();
    }
    throw StateError('Unable to load teachings');
  }

  Future<SermonModel> getSermonById(String id) async {
    final res = await get('/sermons/${Uri.encodeComponent(id)}',
      headers: {'Authorization': 'Bearer ${_auth.authToken}'});
    if (!res.isOk || res.body?['data'] is! Map) {
      throw StateError('Unable to load teaching');
    }
    return SermonModel.fromJson(Map<String, dynamic>.from(res.body['data']));
  }
}
