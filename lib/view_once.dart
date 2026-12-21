/// View-once and disappearing content widgets.
///
/// * [ViewOnce]: content that can be opened a single time, with a countdown.
/// * [Vanishing]: a widget that animates away when it expires.
/// * [ViewOnceProgressBar]: a thin bar that shows the remaining time.
library;

export 'src/vanishing.dart' show Vanishing;
export 'src/view_once.dart';
export 'src/view_once_progress_bar.dart';
