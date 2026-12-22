// Newer Flutter versions move Theme to the material_ui package. This import
// still works in all versions, and keeps the package free of dependencies.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

/// A thin bar that shrinks as [remaining] goes from 1.0 to 0.0.
///
/// Made for the `remaining` animation that [ViewOnce.contentBuilder] gets,
/// but it works with any `Animation<double>` between 0.0 and 1.0.
class ViewOnceProgressBar extends AnimatedWidget {
  /// Creates a progress bar driven by [remaining].
  const ViewOnceProgressBar({
    super.key,
    required Animation<double> remaining,
    this.height = 3,
    this.color,
    this.backgroundColor,
    this.semanticsLabel = 'Time remaining',
  }) : super(listenable: remaining);

  /// The bar's height in logical pixels. Defaults to 3.
  final double height;

  /// The color of the remaining part. Defaults to the theme's primary color.
  final Color? color;

  /// The color of the track behind the bar. Defaults to a faint version of
  /// [color].
  final Color? backgroundColor;

  /// What screen readers call the bar, followed by the time left as a
  /// percentage. Defaults to `'Time remaining'`; pass your own text for other
  /// languages.
  final String semanticsLabel;

  Animation<double> get _remaining => listenable as Animation<double>;

  @override
  Widget build(BuildContext context) {
    final barColor = color ?? Theme.of(context).colorScheme.primary;
    final value = _remaining.value.clamp(0.0, 1.0);
    // Round to steps of 10% so screen readers get about ten updates in all,
    // not one every frame.
    final percent = (value * 10).round() * 10;
    return Semantics(
      label: semanticsLabel,
      value: '$percent%',
      child: Container(
        height: height,
        color: backgroundColor ?? barColor.withAlpha(51),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: value,
          heightFactor: 1,
          child: ColoredBox(color: barColor),
        ),
      ),
    );
  }
}
