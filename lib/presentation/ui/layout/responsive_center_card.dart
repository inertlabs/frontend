import 'package:flutter/material.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/platform_behavior.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';

class ResponsiveCenterCard extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final bool showCard;

  /// Pads the scroll extent by [Responsive.bottomSafeAreaInset] so content can
  /// flow edge-to-edge past a disabled bottom `SafeArea` while its last item
  /// rests above the home indicator. Enable only when the enclosing scaffold
  /// uses `SafeArea(bottom: false)`, else the inset double-counts.
  final bool flowIntoBottomInset;

  final double keyboardInset;

  final bool alignTopOnMobile;
  final bool fillHeightOnMobile;

  /// Rests at the bottom of the viewport below the centered content, and
  /// scrolls with it once the content is taller than the viewport. Not shown
  /// in the mobile layout.
  final Widget? footer;

  const ResponsiveCenterCard({
    super.key,
    required this.child,
    this.maxWidth = 450,
    this.showCard = true,
    this.flowIntoBottomInset = false,
    this.keyboardInset = 0,
    this.alignTopOnMobile = false,
    this.fillHeightOnMobile = false,
    this.footer,
  });

  /// The padding between the card's edge and its content on the current layout.
  static double contentInsetOf(BuildContext context, {bool showCard = true}) =>
      showCard && !Responsive.isMobile(context)
      ? AppConstants.containerContentInset
      : AppConstants.centerCardContentInset;

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final padded = Padding(
      padding: EdgeInsets.all(contentInsetOf(context, showCard: showCard)),
      child: child,
    );

    final content = isMobile
        ? padded
        : Container(
            constraints: BoxConstraints(maxWidth: maxWidth),
            margin: const EdgeInsets.symmetric(vertical: AppConstants.centerCardSectionGap),
            child: showCard ? Card(child: padded) : padded,
          );

    final inset = flowIntoBottomInset ? Responsive.bottomSafeAreaInset(context) : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          keyboardDismissBehavior: PlatformBehavior.keyboardDismissBehavior,
          padding: EdgeInsets.only(bottom: inset + keyboardInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: footer != null && !isMobile
                ? _placeAboveFooter(content, footer!)
                : switch ((isMobile, fillHeightOnMobile, alignTopOnMobile)) {
                    (true, true, _) => IntrinsicHeight(child: content),
                    (true, _, true) => Align(alignment: AlignmentDirectional.topCenter, child: content),
                    _ => Center(child: content),
                  },
          ),
        );
      },
    );
  }

  Widget _placeAboveFooter(Widget content, Widget footer) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [const SizedBox.shrink(), content, footer],
      ),
    );
  }
}
