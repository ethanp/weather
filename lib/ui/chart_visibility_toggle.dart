import 'package:ethan_ui/ethan_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A city row's switch for whether its line is on the cities chart. On, it is
/// a pill glowing in the city's own line color, so it doubles as that line's
/// swatch; off, an outlined muted pill with a struck-through eye.
class const ChartVisibilityToggle({
  required final String cityName,
  required final bool isOnChart,
  required final Color lineColor,
  required final ValueChanged<bool> onChanged,
}) extends StatelessWidget {
  static const _pillWidth = 28.0;
  static const _pillHeight = 22.0;
  static const _iconSize = 14.0;
  static const _glowFillAlpha = 0.18;
  static const _glowBorderAlpha = 0.55;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: isOnChart
          ? 'Hide $cityName from the chart'
          : 'Show $cityName on the chart',
      child: Semantics(
        button: true,
        toggled: isOnChart,
        label: '$cityName on the chart',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(!isOnChart),
          child: AnimatedContainer(
            duration: EMotion.fast,
            curve: EMotion.curve,
            width: _pillWidth,
            height: _pillHeight,
            decoration: BoxDecoration(
              color: isOnChart
                  ? lineColor.withValues(alpha: _glowFillAlpha)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(_pillHeight / 2),
              border: Border.all(
                color: isOnChart
                    ? lineColor.withValues(alpha: _glowBorderAlpha)
                    : EColors.border,
              ),
            ),
            child: Icon(
              isOnChart ? Icons.visibility : Icons.visibility_off,
              size: _iconSize,
              color: isOnChart ? lineColor : EColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
