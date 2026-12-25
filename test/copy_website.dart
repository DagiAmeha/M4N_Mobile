import 'package:church_app/app/widgets/website_purchase_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tapWebsiteAddress(WidgetTester tester) async {
  final text = find
      .descendant(
        of: find.byType(WebsitePurchaseNotice),
        matching: find.byType(RichText),
      )
      .first;
  await tester.ensureVisible(text);
  await tester.pumpAndSettle();
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final index = paragraph.text
      .toPlainText(includeSemanticsLabels: false)
      .indexOf(WebsitePurchaseNotice.website);
  expect(index, greaterThanOrEqualTo(0));
  final box = paragraph
      .getBoxesForSelection(
        TextSelection(
          baseOffset: index,
          extentOffset: index + WebsitePurchaseNotice.website.length,
        ),
      )
      .first;
  await tester.tapAt(tester.getTopLeft(text) + box.toRect().center);
  await tester.pumpAndSettle();
}
