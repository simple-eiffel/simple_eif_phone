# Changelog

## [Unreleased]

### Fixed
- **`PHONE_SENSORS.keep_running`:** Android 14 and later refuse the service to an app that is out of sight, and that refusal ended the app. It is now told as "failed"; "kept" is told once the service runs.

### Changed
- **`PHONE_SENSORS.ask_last_end`:** after a crash in Java, tells the exception's own words; a native crash is marked as one.
- **`PHONE_SENSORS.keep_running`:** called again, its four hours of holding the phone awake start anew, for an app that runs all day. The service now ends when the app is closed or swiped away, instead of leaving its notice behind.

### Added
- **`PHONE_SERVICES.send_to_back`:** hides the app without closing it, for the Back key of an app that must go on.
- **`PHONE_SENSORS.start_steps`:** the steps alone, for an app that runs all day.
- **`PHONE_OVERLAY`:** a small panel of the app's own that floats over whatever app is in front: a line of text with a running clock, and buttons. The user drags it; nothing of the app below is read. Needs the permission `android.permission.SYSTEM_ALERT_WINDOW` and the user's yes.
- **`reading = true`** under `[android]`: an app that reads aloud runs on with the screen off, as Android's kind of service for playing sound.
- **`PHONE_VOICES.set_tell_words`:** tells each word as it is spoken, so that a page can follow the voice.
- **`PHONE_LISTENER.start_long`:** dictation: listens through pauses until `finish`, tells each part as it is settled, and how loud it is.
- **`PHONE_WAVE`:** a running sound wave, to show a person that the phone hears them.
- **`PHONE_SENSORS.rest_until_moved`:** an app kept running lets the phone sleep until it is carried or driven off, then is told so. Uses the phone's significant motion sensor.
- **`PHONE_SENSORS.ask_last_end`:** why and when the app last ended: closed, updated, a crash, or Android short of memory (Android 11 or later).
- **`PHONE_WEB.trust_only_as`:** a server of your own reached at a second address, its certificate still naming the first.
- **`PHONE_UPDATER`:** replaces the app with a newer package of itself through Android's own installer, for an app no store updates. It hands over only a newer package of the same app whose bytes have the checksum given; Android refuses one signed with another key. A notice then offers to open the new version. Needs `updates = true` under `[android]`, which needs `controls = true`.
- **`PHONE_WEB.trust_only`:** takes one certificate of your own, and no other, from a host you name, so an app can send to a home server that no public authority vouches for. The certificate must still name the host and be in date.
- **`PHONE_PICTURES`:** reads picture files (WebP, JPEG, PNG) into plain memory off the drawing thread, for an app that draws them as textures. `examples/web_tests` tests it.
- **`PHONE_WEB`:** gets files over HTTPS and posts parts of files, off the drawing thread. Each request is answered exactly once, with the server's status or the reason there was none. Redirects are told, not followed, and the phone's model is not sent. Needs `internet = true` under `[android]`, which needs `controls = true`. `examples/web_tests` tests it on a phone against real servers.
- **`PHONE_LISTENER`:** turns speech into text with the phone's own recognizer (Android 12 or later); the sound never leaves the phone. Needs `listening = true` under `[android]`, which needs `controls = true`.
- **`PHONE_SAMPLES`:** short recorded sounds from the app's assets that ring over one another, each with its pan, loudness, speed and delay; `soften` lowers them for a voice.
- **A loudness for each tone:** a `PHONE_TONES` note may end in a loudness, 1 to 100 ("1100:400:80,1100:500:30": a ping, then its faint return); notes without one play at full, as before.
- **`PHONE_SENSORS`:** steps, the way the phone faces (by the compass, and by the gyroscope alone, with the raw rotation), and the air pressure, for walking where GPS is weak. `keep_running` keeps the app, its GPS and sensors running with the screen off (a foreground service of type location, with a notice) until `let_go`. Needs `sensors = true` under `[android]`, which needs `controls = true`; it asks for activity recognition (the step detector) and notifications.
- **`PHONE_RECORDER`:** records the microphone to a 16 kHz mono WAV file, with the screen locked if need be. It asks for the microphone, and Android shows a notification while it records. Needs `recorder = true` under `[android]`, which needs `controls = true`. The file stays readable if the app is killed, losing at most the last 10 seconds.

## [0.5.4] - 2026-11-05

### Changed
- **`gec` is found on your `PATH`.** `GOBO` is still used if you set it, but Gobo's tools do not need it, so neither does `eifphone`.
- **`GOBO_LIBRARY` is no longer required.** `doctor` checks a Gobo library only if `GOBO_LIBRARY` or `[tools]` names one.
- **`doctor` asks `gec` for its version.** It used to look for `26.10` in the folder name, so a correct `gec` in `C:\gobo\bin` was refused.
- **`eifphone new` turns on `exception_trace` in the `app` target.** `eifphone` compiles with `gec --finalize`, which leaves that setting off, so crash traces said only "root's creation". They now name each routine. `app_fast` stays without it.

## [0.5.3] - 2026-11-05

### Fixed
- **`eifphone run` could not start an app with `controls = true`.** It installed the app, then asked for the wrong activity. The manifest and `run` now take the name from one place.

## [0.5.2] - 2026-11-05

### Fixed
- **A project in a deep folder failed at the dex stage** with "The command line is too long". The Java helper's class files now reach `d8` through a file, so the path's length no longer matters.

## [0.5.1] - 2026-11-05

### Added
- **`orientation` under `[android]`:** `"portrait"` or `"landscape"` holds the screen that way. Leave it out and the app follows the phone, as before.

## [0.5.0] - 2026-11-05

### Added
- **16 new control classes.** `PHONE_FIELD`, a Material text field with a floating label. `PHONE_DIALOG`. `PHONE_SHEET`, a bottom sheet. `PHONE_PAGER`, swiping between pages. `PHONE_STACK`, `PHONE_FLOW`, `PHONE_FIT_ROW` and `PHONE_SIDEWAYS_SCROLL` for layout. `PHONE_ICON`, `PHONE_ON_OFF`, `PHONE_RANGE`, `PHONE_TAPPABLE_TEXT`, `PHONE_ATLAS`, `PHONE_RICH_ROW`.
- **`PHONE_SERVICES`:** timers, the clipboard, sharing, opening and saving files through the phone's picker, keeping the screen on, hiding the keyboard, opening the speech settings, and the phone's own date form.
- **`PHONE_VOICES`:** read-aloud across every voice engine on the phone, by language, with audio focus, so a call pauses the reading.
- **`PHONE_RICH_ROW`:** styled text with Compose's line rules. `add_block` for reading text, `add_material_block` for Material's text styles, and runs in semi-bold, underlined or tappable.
- **`PHONE_LIST`:** `set_on_press` for a long press, with the block and character pressed, and `show_row`.
- **`PHONE_CONTROL`:** `set_padding_each`, `set_least_width`, `set_least_height`.
- **`PHONE_ASSETS`:** a large file copied out of the APK in steps, with progress, so the screen stays alive.
- **Dropdown menus** sized and placed by Material's rules.

### Changed
- **Every app the tool builds now has three new manifest settings.** Rebuilding an existing app changes it:
  - `allowBackup="false"`: Android no longer backs up the app's data. An app that relied on that backup must set this back.
  - `supportsRtl="true"`: layouts follow right-to-left languages.
  - `adjustResize`: the window shrinks when the keyboard opens, instead of the keyboard covering it.

### Fixed
- **Text at a large font size.** Android 14 and later scale big text less than small text, and line heights were scaled on their own, which set big text 15 to 20% too close. Lines now keep their ratio to the text.

### Tested
- 103 tool tests, 60 logic tests, 30 on-device tests twice, 48 scripted control steps and 30 scripted widget steps pass. Nine example apps build.
- The new classes have no example of their own in this repository yet. They were tried in one large application, on the emulator and on one real phone at a large font size.

### Known limitations
- A menu too tall for the space below its button stays under the button, where Material's rises to the top margin. All of it can still be reached by scrolling.
- `PHONE_VOICES` skips a language the phone has no voice for, and says so. Latin has not been heard.

## [0.4.1] - 2026-11-04

### Fixed
- **`eifphone --help` and `--version` work.** The usage line promised `--help`, and it printed the usage line again.
- **The keyboard no longer covers a text box low on the screen.** `simple_widgets` slides its drawing up clear of the keyboard, and touches follow. `phone.keyboard.top` gives the keyboard's top edge.
- **Fonts under other names.** `android_shaping` tries Android's usual file, then a file named for the kind of font, then any file that really draws the script. A phone with no Hebrew font at all still shows boxes.
- Tested on Android 10 and 15, and on one real phone with Samsung's keyboard. Android 8 and 9 use the Android 10 path, untested.

## [0.4.0] - 2026-11-04

### Added
- **Android's own controls from Eiffel** (cluster `src/controls`, `controls = true`): label, button, text box, check box, switch, slider, progress bar, drop-down, radio group, list, scroll, column, row, canvas, image, toast, dialog, pop-up menu, date and time pickers.
- **Any other control, by name:** `PHONE_CONTROL.make_any`, with `call`, `ask` and `listen`. 26 more classes were made this way in testing.
- **`phone.run_controls`, `controls.set_on_back`, `PHONE_CONTROL.discard`, `PHONE_CONTROL.set_padding`.**
- **`examples/controls_demo`:** every control, a list of 31,000 rows, and drawing with a finger.
- **cairo for Android:** `runtime/native/build_cairo.sh` builds it and what it needs. `[native] libraries`, `$ABI` and `$EIFPHONE_NATIVE` link it. See `examples/cairo_draw`.
- **`simple_widgets` on the phone, unchanged** (cluster `android_shell`, `simple_widgets_android.ecf`). See `examples/widgets_demo` and `examples/widgets_7guis`.
- **`phone.keyboard`:** the phone's keyboard for screens that draw their own text boxes.
- **Hebrew, Greek and real fonts in `simple_widgets`** (cluster `android_shaping`, `window.enable_shaped_text`). HarfBuzz shapes, FriBidi orders, and fonts come from `/system/fonts`. `runtime/native/build_text.sh` builds both libraries. `simple_shaping`'s source is unchanged.

### Changed
- **Apps start in their own private folder,** so plain relative file names work. They used to start in `/`, which they cannot write.

### Known limitations
- This version has run on one real phone, without rotation or the list's fast-scroll thumb.
- Fonts in `simple_widgets` are found by file name, so a phone that names them differently shows boxes.
- Emoji in `simple_widgets` show as boxes: no emoji pictures are packed.
- Lines in `simple_widgets` break only after a space, hyphen or maqaf.

## [0.3.0] - 2026-11-04

### Added
- **Read-aloud:** `phone.speech` reads text aloud, Hebrew included if the engine has it. Needs `java_helper = true`.
- **File picker:** `phone.files` opens Android's picker. A chosen file arrives as a plain file in the app's cache.
- **Java answers Eiffel:** the helper's results arrive as ordinary events, through a locked mailbox in the C glue.
- **`examples/read_aloud`:** choose a text file and hear it.
- **Tests:** 6 more logic tests and 6 more on-device tests.

### Known limitations
- Read-aloud needs the language's voice on the phone. On the one real phone tried, Hebrew stayed silent, with a failure reported, until its voice was downloaded in the phone's text-to-speech settings.

## [0.2.0] - 2026-11-04

### Added
- **SQLite on the phone:** `simple_sql` runs unchanged, full-text search and Hebrew text included.
- **`[native]` in `eifphone.toml`:** a project can name extra C sources, include folders and defines. Each is checked when the project loads.
- **Touch pad:** saves strokes in a SQLite database, and brings in the save file of earlier versions.
- **On-device tests:** three more, for SQLite. Total 21.

### Fixed
- **Old generated C is cleared before each build:** a target that generates fewer files could otherwise compile leftovers from the last one.
- **A silent `adb` no longer hangs the tool:** it is ended after 5 minutes, and the tool exits with code 5. `EIFPHONE_ADB_SECONDS` sets a different limit.

## [0.1.0] - 2026-11-04

### Added
- **`eifphone` tool:** doctor, new, build, install, run, log, test. Builds without Gradle, compiles only changed C, and reports each stage's first error.
- **`simple_eif_phone` library:**
  - pulled event queue;
  - app-life and touch models with contracts;
  - frames, including ARGB32 present;
  - metrics with system-bar insets;
  - storage, assets, log, Back policy, keep-screen-on, clean process end.
- **Runtime:** C glue (`sephone_`) and the Java helper scaffold.
- **Examples:** hello, touch_pad, phone_tests (18 on-device tests), java_scaffold, touch_bench (speed measures).
- **Icons:** `[app] icon` now reaches the APK; a missing icon file is a settings error.
- **`[signing] debug_keystore`:** keeps a project's debug key elsewhere.
- **Devices not ready:** the tool names them, for example a phone that has not allowed this PC.
- **Two kinds of build:** `eifphone new` writes `app` (contracts on) and `app_fast` (contracts off).

### Fixed
- **Touch pad lag on a real phone:** contract checks ran per pixel and per touch, and each one made a system call on Android. `runtime/c/sephone_fastjmp.h` removes the system call from every phone build; the pad now ships with contracts off. A stroke segment went from 17 ms to 6 microseconds on the emulator.
- **Two Eiffel systems in one process:** a quick relaunch while the app was ending aborted in the garbage collector. The first main now owns the process, and a later one ends it for a fresh start. Every app gets this.
- **Process end:** uses `_exit`, avoiding a race with Android's own threads.
- **Empty files:** an empty `eifphone.toml`, save file or hash file no longer crashes anything.
- **Tool errors:** an unexpected failure now ends in one line, never a stack trace.
- **Labels:** a label may start with `@` or `?`.
- **hello:** the text no longer overlaps in landscape.
- **Touch pad:** full redraw only when the window size changes; at most 64 events between frames.

### Known limitations
- The tool runs on Windows only. Threads and SCOOP are not supported on the phone yet.
- `eifphone run` shows the first 3 seconds of the log; use `eifphone log` for the rest.
- On-device tests have run on the emulator only. One real ARM phone was checked by hand.
- Two one-off failures are unexplained: `tap_arrives` failed once after a stress session, and one stress run stopped on a crash from a process that was not identified. Both passed when repeated.
