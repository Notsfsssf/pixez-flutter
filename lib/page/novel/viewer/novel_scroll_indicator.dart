import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Shows reading position while scrolling, without taking over navigation or
/// changing the scroll controller used for the reader's saved position.
class NovelScrollIndicator extends StatelessWidget {
  const NovelScrollIndicator({
    super.key,
    required this.controller,
    required this.child,
  });

  final ScrollController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Desktop already has a platform scrollbar.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return child;
    return RawScrollbar(
      key: const ValueKey('novel.android.scrollbar'),
      controller: controller,
      thumbVisibility: false,
      trackVisibility: false,
      interactive: false,
      thickness: 4,
      radius: const Radius.circular(8),
      mainAxisMargin: 4,
      crossAxisMargin: 2,
      scrollbarOrientation: ScrollbarOrientation.right,
      thumbColor: Theme.of(context).colorScheme.onSurfaceVariant.withAlpha(150),
      child: child,
    );
  }
}
