## 0.1.1

* Replaced a deprecated Flutter API in `Vanishing`. It looks and works the
  same.
* Shorter package description, and links to the article about the timing bugs
  behind this package.

## 0.1.0

* First release.
* `ViewOnce`: content that opens a single time, with a countdown. Closes when
  the time is up, when `close` is called, or when the app leaves the
  foreground. With `fullscreen: true` the content opens on its own page.
* `Vanishing`: fades and shrinks a widget away at a given time.
* `ViewOnceProgressBar`: shows the remaining time, with a screen reader label
  you can translate.
