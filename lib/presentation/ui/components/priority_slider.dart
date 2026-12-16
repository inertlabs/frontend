import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/color_helpers.dart';

class PrioritySlider extends StatelessWidget {
  static const _actionEndInset = 8.0;

  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? helperText;
  final bool showsHelperText;
  final HeliumIconButton? action;

  const PrioritySlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.helperText,
    this.showsHelperText = true,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final sliderTheme = SliderTheme.of(context);
    final overlaySize = (sliderTheme.overlayShape ?? const RoundSliderOverlayShape()).getPreferredSize(true, false);
    final thumbSize = (sliderTheme.thumbShape ?? const RoundSliderThumbShape()).getPreferredSize(true, false);
    final trackInset = max(overlaySize.width, thumbSize.width) / 2;
    final spaceBelowThumb = (overlaySize.height - thumbSize.height) / 2;
    final sliderHeight = [overlaySize.height, thumbSize.height, sliderTheme.trackHeight ?? 0].reduce(max);
    final actionExtent = action == null
        ? 0.0
        : (action!.size ?? HeliumIconButton.defaultIconSize(context)) +
              HeliumIconButton.padding.horizontal +
              _actionEndInset;
    final color = HeliumColors.getColorForPriority(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _buildLabeledSlider(context, sliderTheme, color)),
            if (action != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: _actionEndInset),
                child: SizedBox(
                  height: sliderHeight,
                  child: Center(child: action),
                ),
              ),
          ],
        ),
        if (helperText != null)
          Transform.translate(
            offset: Offset(0, 4 - spaceBelowThumb),
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: trackInset, end: trackInset + actionExtent),
              child: Visibility(
                visible: showsHelperText,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: Text(helperText!, style: AppStyles.formHelperText(context)),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLabeledSlider(BuildContext context, SliderThemeData sliderTheme, Color color) {
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppStyles.formLabel(context)),
          const SizedBox(height: AppConstants.labelGap),
          SliderTheme(
            data: sliderTheme.copyWith(
              activeTrackColor: color,
              thumbColor: color,
              overlayColor: color.withValues(alpha: 0.2),
              valueIndicatorTextStyle: AppStyles.buttonText(context),
            ),
            child: Slider(
              value: value,
              min: 0,
              max: 100,
              divisions: 10,
              label: '${(value / 10).round()}',
              onChanged: (newValue) {
                Feedback.forTap(context);
                onChanged(newValue);
              },
            ),
          ),
        ],
      ),
    );
  }
}
