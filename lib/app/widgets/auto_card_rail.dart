import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

// One shared cadence for all Home rails.
// ignore: constant_identifier_names
const AUTO_SCROLL_DELAY_MS = 4000;
const _stride = 252.0;

class AutoCardRail extends StatefulWidget {
  const AutoCardRail({
    super.key,
    required this.count,
    required this.builder,
    this.order = 0,
  });
  final int count, order;
  final IndexedWidgetBuilder builder;
  @override
  State<AutoCardRail> createState() => _AutoCardRailState();
}

class _AutoCardRailState extends State<AutoCardRail>
    with WidgetsBindingObserver {
  late final ScrollController controller;
  Timer? advance, visibility;
  bool foreground = true, visible = false, touching = false, reduced = false;
  bool automatic = false, interacted = false;
  int interaction = 0;
  bool get loop => widget.count >= 4 && !reduced;
  double get origin => loop ? widget.count * 1000 * _stride : 0;
  @override
  void initState() {
    super.initState();
    controller = ScrollController(
      initialScrollOffset: widget.count >= 4
          ? widget.count * 1000 * _stride
          : 0,
    );
    WidgetsBinding.instance.addObserver(this);
    visibility = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => checkVisibility(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = MediaQuery.disableAnimationsOf(context);
    if (next != reduced) {
      reduced = next;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && controller.hasClients) controller.jumpTo(origin);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkVisibility();
    });
  }

  @override
  void didUpdateWidget(AutoCardRail old) {
    super.didUpdateWidget(old);
    if (old.count != widget.count) {
      advance?.cancel();
      visible = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && controller.hasClients) controller.jumpTo(origin);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    checkVisibility();
  }

  void checkVisibility() {
    if (!mounted) return;
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    bool inView = false;
    if (box is RenderBox &&
        box.hasSize &&
        viewport is RenderBox &&
        viewport.hasSize) {
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final bounds = viewport.localToGlobal(Offset.zero) & viewport.size;
      inView = rect.overlaps(bounds);
    }
    final next =
        inView &&
        foreground &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true) &&
        !reduced &&
        widget.count > 1;
    if (next == visible) return;
    visible = next;
    advance?.cancel();
    if (!visible && controller.hasClients && automatic) {
      interaction++;
      controller.jumpTo(controller.offset);
    }
    if (visible && !touching) {
      schedule(interacted ? 6000 : AUTO_SCROLL_DELAY_MS + widget.order * 1300);
    }
  }

  void schedule(int delay) {
    advance?.cancel();
    if (!visible || touching || reduced) return;
    advance = Timer(Duration(milliseconds: delay), () async {
      checkVisibility();
      if (!visible || touching || !controller.hasClients) return;
      final next = (controller.offset / _stride).round() + 1;
      final target = loop
          ? next * _stride
          : (next >= widget.count ? 0.0 : next * _stride).clamp(
              0.0,
              controller.position.maxScrollExtent,
            );
      automatic = true;
      final version = interaction;
      await controller.animateTo(
        target,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
      automatic = false;
      if (mounted && !touching && visible && version == interaction) {
        schedule(AUTO_SCROLL_DELAY_MS - 600);
      }
    });
  }

  void pause() {
    interaction++;
    touching = true;
    interacted = true;
    advance?.cancel();
    if (controller.hasClients && automatic) {
      controller.jumpTo(controller.offset);
    }
  }

  void resume() {
    touching = false;
    schedule(6000);
  }

  @override
  void dispose() {
    advance?.cancel();
    visibility?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 300,
    child: Listener(
      onPointerDown: (_) => pause(),
      onPointerUp: (_) => resume(),
      onPointerCancel: (_) => resume(),
      onPointerSignal: (_) {
        pause();
        resume();
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollStartNotification && n.dragDetails != null) pause();
          if (n is ScrollEndNotification && !automatic && interacted) resume();
          return false;
        },
        child: LayoutBuilder(
          builder: (context, box) => ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
                PointerDeviceKind.stylus,
              },
            ),
            child: ListView.builder(
              key: PageStorageKey('home-rail-${widget.order}'),
              controller: controller,
              scrollDirection: Axis.horizontal,
              physics: const CardSnapPhysics(),
              padding: EdgeInsets.only(
                left: 20,
                right: loop ? 8 : math.max(20, box.maxWidth - 260),
              ),
              itemExtent: _stride,
              itemCount: loop ? null : widget.count,
              semanticChildCount: loop ? null : widget.count,
              addSemanticIndexes: !loop,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(right: 12),
                child: widget.builder(context, i % widget.count),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class CardSnapPhysics extends ScrollPhysics {
  const CardSnapPhysics({super.parent});
  @override
  CardSnapPhysics applyTo(ScrollPhysics? ancestor) =>
      CardSnapPhysics(parent: buildParent(ancestor));
  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final p = position;
    if (p.outOfRange) return super.createBallisticSimulation(p, velocity);
    final target =
        ((p.pixels / _stride + (velocity.abs() > 200 ? velocity.sign * .5 : 0))
                    .round() *
                _stride)
            .clamp(p.minScrollExtent, p.maxScrollExtent);
    if ((p.pixels - target).abs() < .5) return null;
    return ScrollSpringSimulation(spring, p.pixels, target, velocity);
  }
}
