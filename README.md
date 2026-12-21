# view_once

[![pub package](https://img.shields.io/pub/v/view_once.svg)](https://pub.dev/packages/view_once)

View-once and disappearing content for Flutter.

* **`ViewOnce`**: content that opens a single time. A countdown runs while it
  is open; when it ends, the content is gone for good.
* **`Vanishing`**: a widget that fades and shrinks away at a set time, such as
  a disappearing chat message.
* **`ViewOnceProgressBar`**: a thin bar that shows the time left.

Works with any chat UI or list. No dependencies besides Flutter.

<img src="https://raw.githubusercontent.com/Latth/view_once/main/doc/demo.gif" width="300" alt="A view-once photo opening full screen with a countdown, and chat messages disappearing">

## Install

```yaml
dependencies:
  view_once: ^0.1.0
```

## View once

```dart
ViewOnce(
  key: ValueKey(message.id),
  duration: const Duration(seconds: 10),
  consumed: message.viewed,                         // from your storage
  onOpened: () => repository.markViewed(message.id), // save it here
  sealedBuilder: (context, open) => TextButton(
    onPressed: open,
    child: const Text('Photo · tap to view'),
  ),
  contentBuilder: (context, remaining, close) => Column(
    children: [
      ViewOnceProgressBar(remaining: remaining),
      GestureDetector(onTap: close, child: Image.network(message.url)),
    ],
  ),
  consumedBuilder: (context) => const Text('Opened'),
)
```

The content closes when:

| Event | `onClosed` reason |
| --- | --- |
| The countdown reaches zero | `ViewOnceCloseReason.timeout` |
| You call `close` | `ViewOnceCloseReason.closed` |
| The app goes to the background (turn off with `closeOnBackground: false`) | `ViewOnceCloseReason.background` |
| The user leaves the full-screen page (back button or gesture) | `ViewOnceCloseReason.closed` |

### Full screen

For photos and videos, set `fullscreen: true`. The content then opens on its
own page with a black background, and the page closes by itself when the time
is up:

```dart
ViewOnce(
  fullscreen: true,
  duration: const Duration(seconds: 10),
  sealedBuilder: (context, open) =>
      TextButton(onPressed: open, child: const Text('Photo · tap to view')),
  contentBuilder: (context, remaining, close) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Column(
        children: [
          ViewOnceProgressBar(remaining: remaining, color: Colors.white),
          Expanded(child: InteractiveViewer(child: Image.network(url))),
        ],
      ),
    ),
  ),
  consumedBuilder: (context) => const Text('Opened'),
)
```

Return a `Scaffold` (or wrap your content in `Material`) so text is styled.
`InteractiveViewer` adds pinch to zoom.

`ViewOnce` keeps no storage of its own. Content counts as viewed the moment it
opens, so save that in `onOpened` and pass `consumed: true` next time. That
way it stays viewed even if the app is killed while the content is open.

## Vanishing

```dart
ListView(
  children: [
    for (final message in messages)
      Vanishing(
        key: ValueKey(message.id),
        expiresAt: message.expiresAt,
        onVanished: () => setState(() => messages.remove(message)),
        child: MessageBubble(message),
      ),
  ],
)
```

At `expiresAt` the child fades and shrinks away, then `onVanished` is called
so you can remove the item from your data. An item that is already expired
when it is built is not shown at all.

Options: `animationDuration` (default 300 ms), `curve`, and `axis`
(`Axis.horizontal` for items in a row).

## Progress bar

`ViewOnceProgressBar(remaining: remaining)` draws a thin bar that shrinks as
time runs out. Options: `height` (default 3), `color`, `backgroundColor`, and
`semanticsLabel`, which screen readers read before the time left (default
`'Time remaining'`; pass your own text for other languages). In
right-to-left layouts the bar shrinks toward the right.

## Good to know

* Give each item a `key` in lists, so Flutter does not reuse one item's state
  for another.
* This package does not block screenshots or screen recording; that needs
  platform code. Combine it with a plugin for that if you need it.
* The timer uses the device clock. For content that must expire on time
  across devices, check the expiry on your server too.

## Example

See [`example/lib/main.dart`](example/lib/main.dart) for a small chat screen
with a view-once photo and disappearing messages.

## Read more

[A photo that opens only once is harder than it looks in Flutter](https://latth.medium.com/a-photo-that-opens-only-once-is-harder-than-it-looks-in-flutter-4b684a1a3122):
the timing bugs behind this package and how they were fixed.

## License

MIT
