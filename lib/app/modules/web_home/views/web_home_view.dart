import 'package:flutter/material.dart';
import '../../home/view/home_view.dart';

/// Both platforms share the responsive home presentation. HomeView retains
/// native YouTube fullscreen handling separately from web launch behavior.
class WebHomeView extends StatelessWidget {
  const WebHomeView({super.key});
  @override
  Widget build(BuildContext context) => const HomeView();
}
