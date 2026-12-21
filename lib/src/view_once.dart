import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

enum _Stage {
  /// Not opened yet. [ViewOnce.sealedBuilder] is shown.
  sealed,

  /// Open, and the countdown is running. [ViewOnce.contentBuilder] is shown.
  open,

  /// Opened before and now closed for good. [ViewOnce.consumedBuilder] is
  /// shown.
  consumed,
}

/// Why an open [ViewOnce] closed.
enum ViewOnceCloseReason {
  /// The countdown reached zero.
  timeout,

  /// The `close` callback given to [ViewOnce.contentBuilder] was called.
  closed,

  /// The app left the foreground while the content was open.
  background,
}

/// Builds the widget shown before the content is opened. Call [open] to open
/// it, for example from a button's `onPressed`.
typedef ViewOnceSealedBuilder = Widget Function(
  BuildContext context,
  VoidCallback open,
);

/// Builds the content while it is open.
///
/// [remaining] goes from 1.0 down to 0.0 over [ViewOnce.duration]; pass it to
/// a [ViewOnceProgressBar] or listen to it yourself. Call [close] to close the
/// content before the time is up.
typedef ViewOnceContentBuilder = Widget Function(
  BuildContext context,
  Animation<double> remaining,
  VoidCallback close,
);

/// Content that can be opened a single time.
///
/// The widget starts sealed and shows [sealedBuilder]. When the `open`
/// callback is called it shows [contentBuilder] and starts a countdown of
/// [duration]. When the countdown ends, when `close` is called, or (if
/// [closeOnBackground] is true) when the app leaves the foreground, the
/// content closes and [consumedBuilder] is shown from then on.
///
/// By default the content is shown in place of the sealed widget. Set
/// [fullscreen] to `true` to show it on a full-screen page instead, which suits
/// photos and videos.
///
/// The widget does not store anything. To keep content consumed after a
/// restart, save it in [onOpened] and pass [consumed] as `true` next time:
///
/// ```dart
/// ViewOnce(
///   key: ValueKey(message.id),
///   consumed: message.viewed,
///   onOpened: () => repository.markViewed(message.id),
///   duration: const Duration(seconds: 10),
///   sealedBuilder: (context, open) =>
///       TextButton(onPressed: open, child: const Text('Tap to view')),
///   contentBuilder: (context, remaining, close) =>
///       Column(children: [ViewOnceProgressBar(remaining: remaining), photo]),
///   consumedBuilder: (context) => const Text('Opened'),
/// )
/// ```
///
/// Once consumed, the widget stays consumed for the life of its [State], even
/// if [consumed] later changes back to `false`. Give each item its own [key]
/// in lists so that state is not reused for a different item.
class ViewOnce extends StatefulWidget {
  /// Creates a view-once widget.
  const ViewOnce({
    super.key,
    required this.duration,
    required this.sealedBuilder,
    required this.contentBuilder,
    required this.consumedBuilder,
    this.consumed = false,
    this.closeOnBackground = true,
    this.fullscreen = false,
    this.onOpened,
    this.onClosed,
  });

  /// How long the content stays open.
  final Duration duration;

  /// Builds the widget shown before the content is opened.
  final ViewOnceSealedBuilder sealedBuilder;

  /// Builds the content while it is open.
  final ViewOnceContentBuilder contentBuilder;

  /// Builds the widget shown after the content was opened and closed.
  final WidgetBuilder consumedBuilder;

  /// Whether the content was already opened, for example in an earlier
  /// session. When `true` the widget starts consumed.
  final bool consumed;

  /// Whether to close the content when the app leaves the foreground
  /// (inactive, hidden or paused). Defaults to `true`.
  final bool closeOnBackground;

  /// Whether to show the content on a full-screen page instead of in place.
  ///
  /// The page is pushed on the nearest [Navigator] and has a black
  /// background. It closes like inline content does, and also when the user
  /// leaves it with the back button or a back gesture (reported as
  /// [ViewOnceCloseReason.closed]). While the page is open the widget in the
  /// list behind it shows [consumedBuilder]. Defaults to `false`.
  final bool fullscreen;

  /// Called once, right when the content opens. This is the place to save
  /// that the content was viewed: it runs even if the app is killed while the
  /// content is open.
  final VoidCallback? onOpened;

  /// Called once, when open content closes, with the reason.
  ///
  /// Not called if the widget is removed from the tree while open.
  final ValueChanged<ViewOnceCloseReason>? onClosed;

  @override
  State<ViewOnce> createState() => _ViewOnceState();
}

class _ViewOnceState extends State<ViewOnce> implements TickerProvider {
  late _Stage _state;
  late final AnimationController _countdown;
  late final AppLifecycleListener _lifecycle;

  /// The full-screen page, while it is shown.
  Route<void>? _route;

  @override
  void initState() {
    super.initState();
    _state = widget.consumed ? _Stage.consumed : _Stage.sealed;
    _countdown = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener(_onCountdownStatus);
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycleChange);
  }

  /// The countdown uses a plain [Ticker] instead of one from
  /// [SingleTickerProviderStateMixin]. That one stops while the widget is
  /// hidden (for example behind the full-screen page or another route), but
  /// the time to view must keep running.
  @override
  Ticker createTicker(TickerCallback onTick) =>
      Ticker(onTick, debugLabel: 'ViewOnce countdown');

  @override
  void didUpdateWidget(ViewOnce oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.duration != oldWidget.duration) {
      _countdown.duration = widget.duration;
    }
    if (widget.consumed && _state == _Stage.sealed) {
      _state = _Stage.consumed;
    }
  }

  @override
  void dispose() {
    final route = _route;
    if (route != null) {
      // The tree is locked during dispose, so remove the page afterwards.
      WidgetsBinding.instance.addPostFrameCallback((_) => _removeRoute(route));
    }
    _lifecycle.dispose();
    _countdown.dispose();
    super.dispose();
  }

  void _open() {
    if (_state != _Stage.sealed) return;
    setState(() => _state = _Stage.open);
    widget.onOpened?.call();
    if (widget.fullscreen) _pushRoute();
    // Count down from 1.0 to 0.0; reaching 0.0 ends with "dismissed".
    _countdown.reverse(from: 1.0);
  }

  void _pushRoute() {
    final route = PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) => ColoredBox(
        color: const Color(0xFF000000),
        child: widget.contentBuilder(
          context,
          _countdown.view,
          () => _close(ViewOnceCloseReason.closed),
        ),
      ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
    _route = route;
    // Completes when the page is popped, for example by the back button.
    Navigator.of(context).push(route).then((_) {
      if (mounted) _close(ViewOnceCloseReason.closed);
    });
  }

  void _removeRoute(Route<void> route) {
    if (!route.isActive) return;
    final navigator = route.navigator;
    if (navigator == null) return;
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  void _close(ViewOnceCloseReason reason) {
    if (_state != _Stage.open) return;
    _countdown.stop();
    setState(() => _state = _Stage.consumed);
    final route = _route;
    _route = null;
    if (route != null) _removeRoute(route);
    widget.onClosed?.call(reason);
  }

  void _onCountdownStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      _close(ViewOnceCloseReason.timeout);
    }
  }

  void _onLifecycleChange(AppLifecycleState lifecycleState) {
    if (widget.closeOnBackground &&
        lifecycleState != AppLifecycleState.resumed) {
      _close(ViewOnceCloseReason.background);
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _Stage.sealed:
        return widget.sealedBuilder(context, _open);
      case _Stage.open:
        if (_route != null) return widget.consumedBuilder(context);
        return widget.contentBuilder(
          context,
          _countdown.view,
          () => _close(ViewOnceCloseReason.closed),
        );
      case _Stage.consumed:
        return widget.consumedBuilder(context);
    }
  }
}
