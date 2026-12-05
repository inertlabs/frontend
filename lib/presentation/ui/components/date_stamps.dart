import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/utils/app_globals.dart';

/// Small icons stamped at 45 degrees off the top-right corner of a single line of [text], as [child] lays it out in
/// [style]: the repeat icon when the item [repeats], then the bell when it [hasReminders]. Measured from the laid-out
/// glyphs, so the stamps sit the same way on every row wherever its text ends. The stamps overhang into the table
/// cell's trailing inset; when they need more room than that, the text gives up the difference.
class DateStamps extends StatelessWidget {
  final String text;
  final TextStyle style;
  final bool ellipsize;
  final Color color;
  final bool repeats;
  final bool hasReminders;
  final Widget child;

  static const _stampSize = 10.0;
  static const _diagonalGap = 1.0;
  static const _stampGap = 2.0;
  static const _poppinsCapHeightEm = 0.698;

  const DateStamps({
    super.key,
    required this.text,
    required this.style,
    required this.ellipsize,
    required this.color,
    this.repeats = false,
    this.hasReminders = false,
    required this.child,
  });

  static String? tooltipFor(AppLocalizations l10n, {required bool repeats, required bool hasReminders}) =>
      switch ((repeats, hasReminders)) {
        (true, true) => l10n.todosRepeatsAndHasRemindersTooltip,
        (true, false) => l10n.todosRepeatsTooltip,
        (false, true) => l10n.todosHasRemindersTooltip,
        (false, false) => null,
      };

  @override
  Widget build(BuildContext context) {
    if (!repeats && !hasReminders) return child;
    final overhang = _stamps.fold(
      _diagonalGap - _stampGap,
      (width, stamp) => width + stamp.inkWidth * _stampSize + _stampGap,
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(end: math.max(0, overhang - AppConstants.tableCellInset)),
      child: LayoutBuilder(builder: _buildStamped),
    );
  }

  List<_Stamp> get _stamps => [if (repeats) _Stamp.repeat, if (hasReminders) _Stamp.bell];

  Widget _buildStamped(BuildContext context, BoxConstraints constraints) {
    final textScaler = MediaQuery.textScalerOf(context);
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: text, style: effectiveStyle),
      textDirection: Directionality.of(context),
      textScaler: textScaler,
      maxLines: 1,
      ellipsis: ellipsize ? '\u2026' : null,
    );
    if (ellipsize) {
      painter.layout(maxWidth: constraints.maxWidth);
    } else {
      painter.layout();
    }
    final baseline = painter.computeLineMetrics().first.baseline;
    final renderedEnd = painter
        .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length))
        .fold(0.0, (end, box) => math.max(end, box.right));
    painter.dispose();

    final textEnd = math.min(renderedEnd, constraints.maxWidth);
    final inkBottom = baseline - textScaler.scale(effectiveStyle.fontSize!) * _poppinsCapHeightEm - _diagonalGap;

    final stamps = <Widget>[];
    var inkLeft = textEnd + _diagonalGap;
    for (final stamp in _stamps) {
      stamps.add(
        Positioned(
          left: inkLeft - stamp.inkInsetLeft * _stampSize,
          top: inkBottom - _stampSize + stamp.inkInsetBottom * _stampSize,
          child: Icon(stamp.icon, size: _stampSize, color: color),
        ),
      );
      inkLeft += stamp.inkWidth * _stampSize + _stampGap;
    }

    return Stack(clipBehavior: Clip.none, children: [child, ...stamps]);
  }
}

enum _Stamp {
  repeat(Icons.repeat, inkInsetLeft: 3 / 24, inkWidth: 18 / 24, inkInsetBottom: 2 / 24),
  bell(Icons.notifications_outlined, inkInsetLeft: 4 / 24, inkWidth: 16 / 24, inkInsetBottom: 2 / 24);

  const _Stamp(this.icon, {required this.inkInsetLeft, required this.inkWidth, required this.inkInsetBottom});

  final IconData icon;
  final double inkInsetLeft;
  final double inkWidth;
  final double inkInsetBottom;
}
