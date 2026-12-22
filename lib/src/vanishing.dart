import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The clock [Vanishing] reads. Tests replace it to move time forward.
@visibleForTesting
DateTime Function() vanishingClock = DateTime.now;

/// The longest single wait. Longer waits are split into steps, because on the
/// web a timer longer than about 24.8 days fires at once.
const Duration _maxWait = Duration(days: 1);

/// Shows [child] until [expiresAt], then fades and shrinks it away.
///
/// When the animation ends, [onVanished] is called and the widget takes no
/// space. Use [onVanished] to remove the item from your data, for example a
/// disappearing message from a chat list:
///
/// ```dart
/// Vanishing(
///   key: ValueKey(message.id),
///   expiresAt: message.expiresAt,
///   onVanished: () => setState(() => messages.remove(message)),
///   child: MessageBubble(message),
/// )
/// ```
///
/// If [expiresAt] is already in the past when the widget is created, nothing
/// is shown and [onVanished] is called after the first frame.
///
/// Changing [expiresAt] before the item starts to vanish reschedules it.
/// Once the animation has started it runs to the end.
///
/// The time left is checked again whenever the app comes back to the
/// foreground, so an item that expired while the app was suspended vanishes
/// right away.
class Vanishing extends StatefulWidget {
  /// Creates a widget that disappears at [expiresAt].
  const Vanishing({
    super.key,
    required this.expiresAt,
    required this.child,
    this.onVanished,
    this.animationDuration = const Duration(milliseconds: 300),
    this.curve = Curves.easeInOut,
    this.axis = Axis.vertical,
  });

  /// When the child starts to disappear.
  final DateTime expiresAt;

  /// The widget to show until it expires.
  final Widget child;

  /// Called once, when the child has fully disappeared.
  final VoidCallback? onVanished;

  /// How long the fade and shrink animation takes. Defaults to 300 ms.
  final Duration animationDuration;

  /// The curve of the fade and shrink animation.
  final Curve curve;

  /// The direction the child shrinks in. Use [Axis.vertical] for items in a
  /// vertical list (the default) and [Axis.horizontal] for a row.
  final Axis axis;

  @override
  State<Vanishing> createState() => _VanishingState();
}

class _VanishingState extends State<Vanishing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _visibility;
  late CurvedAnimation _curved;
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  bool _vanishing = false;
  bool _vanished = false;

  @override
  void initState() {
    super.initState();
    _visibility = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
      value: 1.0,
    )..addStatusListener(_onVisibilityStatus);
    _curved = CurvedAnimation(parent: _visibility, curve: widget.curve);
    _lifecycle = AppLifecycleListener(onResume: _onResume);

    if (_timeLeft() <= Duration.zero) {
      _vanishing = true;
      _vanished = true;
      _visibility.value = 0.0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onVanished?.call();
      });
    } else {
      _schedule();
    }
  }

  @override
  void didUpdateWidget(Vanishing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animationDuration != oldWidget.animationDuration) {
      _visibility.duration = widget.animationDuration;
    }
    if (widget.curve != oldWidget.curve) {
      _curved.dispose();
      _curved = CurvedAnimation(parent: _visibility, curve: widget.curve);
    }
    if (widget.expiresAt != oldWidget.expiresAt && !_vanishing) {
      _schedule();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _curved.dispose();
    _visibility.dispose();
    super.dispose();
  }

  Duration _timeLeft() => widget.expiresAt.difference(vanishingClock());

  void _schedule() {
    _timer?.cancel();
    final left = _timeLeft();
    if (left > _maxWait) {
      // Wait one step, then look at the clock again.
      _timer = Timer(_maxWait, _schedule);
    } else {
      _timer = Timer(left.isNegative ? Duration.zero : left, _startVanishing);
    }
  }

  /// Timers can fire late after the app was suspended, so check again.
  void _onResume() {
    if (!_vanishing) _schedule();
  }

  void _startVanishing() {
    if (_vanishing) return;
    _vanishing = true;
    _visibility.reverse();
  }

  void _onVisibilityStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_vanished) {
      setState(() => _vanished = true);
      widget.onVanished?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_vanished) return const SizedBox.shrink();
    final isVertical = widget.axis == Axis.vertical;
    // Like SizeTransition, whose alignment parameter differs between Flutter
    // versions.
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        // Some curves go below 0, which Align doesn't accept.
        final factor = math.max(_curved.value, 0.0);
        return ClipRect(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            heightFactor: isVertical ? factor : null,
            widthFactor: isVertical ? null : factor,
            child: child,
          ),
        );
      },
      child: FadeTransition(opacity: _curved, child: widget.child),
    );
  }
}
