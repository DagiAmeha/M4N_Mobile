import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../data/models/live_stream_model.dart';
import '../../../data/services/home_repository.dart';

class HomeController extends GetxController with WidgetsBindingObserver {
  final homeRepository = Get.find<HomeRepository>();
  final liveStream = LiveStreamModel.offline.obs;
  Future<void>? _pending;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    final state = binding.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) _startPolling();
  }

  void _startPolling() {
    unawaited(loadDashboard());
    _timer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(loadDashboard()),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> loadDashboard() =>
      _pending ??= _refreshLive().whenComplete(() => _pending = null);

  Future<void> _refreshLive() async {
    try {
      final status = await homeRepository.getLiveStream();
      if (!isClosed) liveStream.value = status;
    } catch (_) {
      if (!isClosed) liveStream.value = LiveStreamModel.offline;
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }
}
