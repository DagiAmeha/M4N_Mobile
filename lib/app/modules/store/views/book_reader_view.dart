import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../data/services/offline_books_service.dart';

class BookReaderView extends StatefulWidget {
  const BookReaderView({super.key, required this.bookId});

  final String? bookId;

  @override
  State<BookReaderView> createState() => _BookReaderViewState();
}

class _BookReaderViewState extends State<BookReaderView> {
  final _library = Get.isRegistered<OfflineBooksService>()
      ? Get.find<OfflineBooksService>()
      : null;
  String? _owner;
  Worker? _ownerWatch;
  CancelToken? _request;
  Uint8List? _pdf;
  String? _error;

  @override
  void initState() {
    super.initState();
    _owner = _library?.owner;
    _ownerWatch = _library?.watchOwner((owner) {
      if (!mounted || owner == _owner) return;
      _request?.cancel();
      _request = null;
      setState(() {
        _pdf = null;
        _error = 'signInToContinue';
      });
    });
    _open();
  }

  Future<void> _open() async {
    final library = _library;
    final id = widget.bookId;
    if (library == null || id == null || id.isEmpty) {
      setState(() => _error = 'bookPdfUnavailable');
      return;
    }
    if (_owner == null || _owner != library.owner) {
      setState(() => _error = 'signInToContinue');
      return;
    }
    final request = CancelToken();
    _request = request;
    setState(() => _error = null);
    try {
      final pdf = await library.read(id, request);
      if (mounted && identical(_request, request) && _owner == library.owner) {
        setState(() => _pdf = pdf);
      }
    } catch (error) {
      if (!mounted || request.isCancelled) return;
      setState(
        () => _error = error is BookAccessException
            ? error.messageKey
            : 'bookReadRetry',
      );
    }
  }

  @override
  void dispose() {
    _request?.cancel();
    _ownerWatch?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Sanctuary.of(context);
    final pdf = _pdf;
    final error = _error;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.gold,
        foregroundColor: colors.onGold,
        title: Text(
          'Reading mode',
          style: colors.title().copyWith(color: colors.onGold),
        ),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'close'.tr,
          icon: const Icon(QuietIcons.x),
          onPressed: () => Get.back(),
        ),
      ),
      body: pdf != null
          ? SfPdfViewer.memory(
              pdf,
              onDocumentLoadFailed: (_) {
                if (mounted && identical(_pdf, pdf)) {
                  setState(() {
                    _pdf = null;
                    _error = 'bookPdfUnavailable';
                  });
                }
              },
            )
          : Center(
              child: error == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(error.tr, textAlign: TextAlign.center),
                          if (error == 'bookReadRetry')
                            TextButton(
                              onPressed: _open,
                              child: Text('tryAgain'.tr),
                            ),
                        ],
                      ),
                    ),
            ),
    );
  }
}
