import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/sanctuary.dart';
import '../../../core/theme/typography.dart';
import '../../../core/theme/sanctuary_icons.dart';
import '../../../data/models/testimony_model.dart';
import '../../../widgets/app_feedback.dart';
import '../../../widgets/image_story_card.dart';
import '../../../widgets/sanctuary_components.dart';
import '../controllers/testimonies_controller.dart';

class TestimoniesView extends GetView<TestimoniesController> {
  const TestimoniesView({super.key});
  @override
  Widget build(BuildContext context) => Obx(
    () => ScreenScaffold(
      'Testimonies',
      refresh: controller.fetchTestimonies,
      children: [
        StateView(
          loading: controller.isLoading.value,
          error: controller.error.value,
          empty: controller.testimonies.isEmpty,
          retry: controller.fetchTestimonies,
          title: 'No testimonies yet',
          action: 'Refresh',
          hint: 'Pull down to refresh.',
          content: Column(
            children: [
              for (final item in controller.testimonies)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: TestimonyStoryCard(item),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class TestimonyStoryCard extends StatelessWidget {
  const TestimonyStoryCard(this.item, {super.key});
  final TestimonyModel item;

  @override
  Widget build(BuildContext context) {
    final t = Sanctuary.of(context);
    return ImageStoryCard(
      image: item.images.firstOrNull ?? '',
      story: true,
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => TestimonySheet(item.id),
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.postedBy,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.caption(item.postedBy).copyWith(color: t.goldLight),
          ),
          const SizedBox(height: 6),
          Text(
            item.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.title(item.title).copyWith(color: Sanctuary.onImage),
          ),
          if (item.content.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t
                  .caption(item.content)
                  .copyWith(color: Sanctuary.onImage.withValues(alpha: .8)),
            ),
          ],
        ],
      ),
    );
  }
}

class TestimonySheet extends StatefulWidget {
  const TestimonySheet(this.id, {super.key});
  final String id;
  @override
  State<TestimonySheet> createState() => _TestimonySheetState();
}

class _TestimonySheetState extends State<TestimonySheet> {
  Future<void> _watchOnYouTube(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Show the same message if the device cannot open the URL.
    }
    if (mounted) showAppFeedback('YouTube', 'Couldn’t open the video.');
  }

  @override
  Widget build(BuildContext context) {
    final c = Get.find<TestimoniesController>();
    return FractionallySizedBox(
      heightFactor: .82,
      child: Obx(() {
        final index = c.testimonies.indexWhere((x) => x.id == widget.id);
        if (index < 0) {
          return const Center(child: Text('Testimony unavailable.'));
        }
        final item = c.testimonies[index];
        final video = item.watchUrl;
        return ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          children: [
            Text(item.title, style: Sanctuary.of(context).heading(item.title)),
            Text(
              item.postedBy,
              style: Sanctuary.of(context).caption(item.postedBy),
            ),
            if (item.images.isNotEmpty)
              AspectRatio(aspectRatio: 16 / 9, child: cover(item.images.first)),
            if (video != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => _watchOnYouTube(video),
                  icon: const Icon(QuietIcons.youtubeLogo, size: 20),
                  label: const Text('Watch on YouTube'),
                ),
              ),
            ],
            const SizedBox(height: 16),
            AppParagraph(
              item.content,
              style: Sanctuary.of(context).body(item.content),
            ),
            if (item.verse.isNotEmpty)
              AppParagraph(
                item.verse,
                style: Sanctuary.of(context).quote(item.verse),
              ),
            TextButton.icon(
              onPressed: () => c.toggleLike(index),
              icon: Icon(
                item.isLiked ? QuietIcons.heartFill : QuietIcons.heart,
              ),
              label: Text('${item.likeCount} likes'),
            ),
          ],
        );
      }),
    );
  }
}
