import 'book_model.dart';

class DownloadedBook {
  const DownloadedBook({
    required this.book,
    required this.byteCount,
    required this.savedAt,
  });

  final BookModel book;
  final int byteCount;
  final DateTime savedAt;
}
