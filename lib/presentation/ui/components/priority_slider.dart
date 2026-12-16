import 'dart:math';

import 'package:flutter/material.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/color_helpers.dart';

class PrioritySlider extends StatelessWidget {
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final String? helperText;

  const PrioritySlider({super.key, required this.label, required this.value, required this.onChanged, this.helperText});

  @override
  Widget build(BuildContext context) {
    final sliderTheme = SliderTheme.of(context);
    final overlaySize = (sliderTheme.overlayShape ?? const RoundSliderOverlayShape()).getPreferredSize(true, false);
    final thumbSize = (sliderTheme.thumbShape ?? const RoundSliderThumbShape()).getPreferredSize(true, false);
    final trackInset = max(overlaySize.width, thumbSize.width) / 2;
    final spaceBelowThumb = (overlaySize.height - thumbSize.height) / 2;
    final color = HeliumColors.getColorForPriority(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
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
        ),
        if (helperText != null)
          Transform.translate(
            offset: Offset(0, 4 - spaceBelowThumb),
            child: Padding(
              padding: EdgeInsetsDirectional.symmetric(horizontal: trackInset),
              child: Text(helperText!, style: AppStyles.formHelperText(context)),
            ),
          ),
      ],
    );
  }
}
