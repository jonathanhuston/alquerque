# Alquerque

Qirkat, Jonathan's board game (Qirkat is the Arabic name of Alquerque), as a cross-platform
desktop app: the Gleam web app in a Tauri 2 window. Linux (Fedora, GNOME) is the first target,
Windows can follow, and the Mac build is a convenience while developing. The Swift app stays
the app for iOS and macOS and keeps the name Qirkat.

The short spec for step 1 is `docs/superpowers/specs/2026-12-04-alquerque-step-1.md`; what was
learned on the way, and what is still to be checked by eye, is `docs/risk-check.md`; the
original handoff is `docs/handoff-2026-12-04.md`, which is kept in this folder only: git
ignores it, and it is not in the public repository.

## Where things stand

- **Released:** 0.1.0 on 5 December 2026: a disk image for the Mac, signed and notarised, and
  an RPM for Fedora (x86_64), unsigned, added to the same release later that day; an aarch64
  RPM was added on 13 December 2026
  (<https://github.com/jonathanhuston/alquerque/releases/tag/v0.1.0>).
- **Step 1, wrap what exists: done** on the Mac (4 December 2026) and on the ThinkPad
  (5 December 2026: toolchain, tests, `npm run dev`, the RPM, installed and pinned to the
  dash). The record is "Linux trial" in `docs/risk-check.md`; what is left is for Jonathan to
  look at the window there.
- **Also built and installed on the Mac mini under Fedora Asahi Remix 45** (aarch64, KDE
  Plasma; 13 December 2026), from source, since the published RPM is x86_64. Jonathan: "works
  like a charm". The record is "Second Linux trial" in the risk check. That build is the
  aarch64 RPM in the release.
- **Step 2 has not started and must not start unasked:** ask Jonathan which of the Swift app's
  features he wants (settings, Stories and Help, a menu, saving between launches; the list is in
  the handoff). It gets the full treatment: brainstorm, spec, plan, then code. The Swift source
  (`jonathanhuston/qirkat`, private) is in `../Qirkat`.

## Commands

```sh
npm install
npm run web          # gleam run -m lustre/dev start: the page at http://localhost:1234, live reload
npm run dev          # tauri dev: the real window on the same dev server
npm test             # gleam test
npm run build:web    # gleam run -m lustre/dev build → dist/index.html, dist/qirkat.js
npm run build        # tauri build → the package for the platform it runs on (see below)
npm run play         # dev/play.mjs: plays the page by clicking, in WebKit (needs npm run web)
```

`npm run build` makes `src-tauri/target/release/bundle/macos/Alquerque.app` on the Mac, an RPM
in `src-tauri/target/release/bundle/rpm/` on Linux and an NSIS installer on Windows: the
bundle format and the binary's name are set per platform in `src-tauri/tauri.macos.conf.json`,
`tauri.linux.conf.json` and `tauri.windows.conf.json`, which Tauri merges over
`tauri.conf.json`. The Mac and the Linux ones have been run.

`npm run play` against the built page: `npm run build:web`, `python3 -m http.server 8391 -d dist`,
`URL=http://127.0.0.1:8391 npm run play`. It writes `docs/screenshots/`.

## Layout

- `src/`, `test/`, `manifest.toml`: copied from `../Qirkat Gleam/qirkat` at `4873969`
  (on its `main`, pushed on 5 December 2026),
  byte for byte; see
  "Carrying fixes across". `src/qirkat.gleam` starts Lustre on `#app`; `qirkat/model` is the `Model`,
  `Msg` and `update`; `game`, `board`, `move`, `position`, `player` are the rules; `ai` is the
  search; `view`, `view/board_view`, `view/controls_view` draw with inline styles and SVG;
  `qirkat_ffi.mjs` wraps `setTimeout`.
- `gleam.toml`: the original's, except `[tools.lustre]`: the build writes `index.html` itself
  (title `Alquerque`, the reset as an inline stylesheet) and minifies.
- `src-tauri/`: as `tauri init` generated it, plus the per-platform configs and `app-icon.svg`
  (source of `icons/`, made with `npx tauri icon src-tauri/app-icon.svg`; delete the `android/`
  and `ios/` folders it also writes).
- `assets/fit.css`, `assets/fit.js`: Alquerque's own layer over the page. The view draws at a
  fixed size (a 400 px board; 644 px tall on the setup screen); these lay that box out in the
  middle of the window and scale it to the largest size that fits, so the game fills the
  window, is centred both ways, and the board stays put from screen to screen. Lustre's dev
  tools serve and copy `assets/` as it is; `gleam.toml` links the two files.
- `dev/play.mjs`: the scripted check, Playwright's WebKit.
- `docs/`: the spec, the risk check, screenshots; and, untracked, the handoff.

## Carrying fixes across

Fixes to the game are made in `../Qirkat Gleam` first (by a session there, or by Jonathan) and
copied here, never the other way round and never edited here:

```sh
SRC="../Qirkat Gleam/qirkat"
git -C "../Qirkat Gleam" status --short          # must be clean: copy committed code only
rsync -a --delete --exclude .DS_Store "$SRC/src/" src/
rsync -a --delete --exclude .DS_Store "$SRC/test/" test/
diff "$SRC/manifest.toml" manifest.toml           # copy it too if it differs
gleam test && gleam format --check src test
npm run build:web && npm run play                 # against dist/, as in Commands
```

`gleam.toml` is not copied: only its `[tools.lustre]` part differs, on purpose. Record the
commit copied from in Layout above and in the risk check. If a change to `board_view.gleam`
or the controls breaks `dev/play.mjs`, the script is what changes.

## Conventions

- **Leave `../Qirkat Gleam` alone unless Jonathan asks for a change there.** It is the deployed
  web version. When he does ask (as on 5 December 2026, for the board), work on a local branch
  there, test there, and tell him the branch; push or deploy only at his word. Its `dist/` is
  committed (since `44145fb`), so a change to its source there goes with a rebuilt
  `dist/qirkat.js` (`gleam run -m lustre/dev build`), as its README says. The
  folder name has a space; quote it.
- **Change the copied modules as little as possible** (so far: not at all), so fixes carry
  between the two. Desktop-only code (Tauri calls, saved settings, a menu) goes in new modules.
  The Gleam package stays `qirkat`.
- The name is **Alquerque** (title bar, launcher, package); the identifier is
  `com.jonathanhuston.alquerque`. Never `com.jonathanhuston.Qirkat` in any letter case.
- Every Tauri call goes behind a check that Tauri is there: the page must keep working in an
  ordinary browser. (There are no Tauri calls yet.)
- No Rust beyond what `tauri init` generated. Check the web side or an official plugin first.
- The game's own colours (`#A0522D`, `#D2B48C`, `#4488ff`) stay as they are unless he asks; the
  icon uses the Swift app's (`#87421f`, `#e0c299`, `#b3825c`, `#264db3`).
- Run `gleam test` and `gleam format --check src test` before every commit.
- Git on `main`; `origin` is the public <https://github.com/jonathanhuston/alquerque>, with
  GitHub Pages on: every Markdown file pushed is also a page at
  <https://jonathanhuston.github.io/alquerque/>. Pushing
  and publishing a release are Jonathan's call each time: prepare, then ask. Commit messages
  end with a `Co-Authored-By:` trailer.
- The repository is public and MIT-licensed: no credentials, team identifier, certificate hash
  or home-directory paths in any committed file (the team identifier is written `<team>`).

## Gotchas met so far

- **The computer's move is a 500 ms timer** (`ffi.after(500, AiMove(revision))`). Since
  `48c04ef` a move scheduled before the game changed (Undo, Quit, a new game) is dropped;
  before that it fired anyway and could move the human's pieces. `dev/play.mjs` section 4b
  holds it to that, and fails against the old code.
- **The search runs on the page's own thread.** At AI strength 8 one move took about 3 s in
  WebKit here on the present board (over 20 s on the old one, which had more moves to search), and the window cannot repaint or take a click meanwhile. Strength 3, the
  default, is instant.
- **Lustre draws on the next animation frame.** A script that clicks and reads the DOM at once
  sees the old page; `dev/play.mjs` waits two frames after each click.
- **The window is 514 x 860** (minimum 300 x 515), the game's own 400 : 644 once the title bar
  is taken off: on the Mac the configured height turned out to include the 32 px title bar, so
  the web view is 514 x 828. Whether GNOME's header bar is counted the same way is not known;
  if it is not, the game sits 16 px short of the top and bottom, centred. Under KDE Plasma on
  the Asahi machine Jonathan saw no band above or below the game (13 December 2026).
- **The setup screen is the tallest** (its settings end 629 px down, of 644), so while a game is
  being played the bottom sixth of the window is empty: the board must not move between
  screens. Moving the settings off the setup screen (the Swift app has a Preferences window)
  would let the window take the Swift app's proportions; that is a step 2 change to the game.
- **The board is the Swift app's**: diagonal lines meet only at the points where row + column
  is even (`position.has_diagonals`), so a piece elsewhere moves and jumps straight only, and
  each square is drawn with one diagonal. Until `40c939c` the Gleam game joined every point to
  all eight around it. `test/board_lines_test.gleam` and `dev/play.mjs` hold it to this, and
  the icon shows the same lines.
- **A jump of several hops is hinted as one blue line** from where it starts to where it ends,
  which need not lie along a line of the board, though it is played one hop at a time.
  `dev/play.mjs` finds the first hop by trying the points two away.
- **A piece may not step straight back** to the point it last stepped from, as in the Swift
  app (since `751802c`): the board remembers it in the piece itself, `Stepped(owner, from)`,
  until the piece steps on or jumps. This is what makes a game between two computers end;
  before it, at strength 8, they shuffled sideways and back without end.
  `test/no_stepping_back_test.gleam` and section 6 of `dev/play.mjs` hold it to this.
- **When the side to move cannot move**, the side that just moved wins if it could itself
  still move, and the game is a draw if neither can (since `4873969`, as in the Swift app;
  `game.result_when_stuck`, `test/draw_test.gleam`). A side with no pieces has lost either
  way. The tally's third counter counts the draws.
- **No known difference from the Swift app's rules remains.** The last one was on the Swift
  side: its table of last positions kept a captured piece's entry, so a piece that later
  jumped onto that point inherited its bar. That was fixed in the Swift source on 5 December
  2026 by clearing the entry when a piece is captured, which is how this game has behaved
  since it took the rule (the bar goes with the piece). Whether a build of the app with the
  fix has been released is not known here.
- **`../Qirkat` is the Swift app's repository**, there since 5 December 2026. Read it freely;
  change nothing in it unless Jonathan asks.
- **`npm run dev` needs port 1234 free**: `tauri dev` starts its own `lustre/dev start`, so stop
  `npm run web` first. Killing `tauri dev` can leave the `gleam run -m lustre/dev start` process
  (and its `beam.smp`) holding the port; kill those too.
- **With `node_modules/` present the dev server bundles through Bun** (`/qirkat.dev.js`);
  without it, it serves the compiled modules unbundled. Both were seen to work.
- **The dev tools download their own Bun** (1.2.22) into `.lustre/` on first run, so the first
  build on a new machine needs the network. They run on Erlang, which is why Erlang (and
  rebar3, for one dependency) is needed although the app itself compiles to JavaScript.
- **`.gitignore`'s `Icon?`** (for the macOS `Icon\r` file) would also match `src-tauri/icons/`
  because `core.ignorecase` is true; `!src-tauri/icons/` after it keeps the icons tracked.
- **`csp` is `null`**, as generated. Fine while developing; say so if this is ever distributed.
- **A plain `npm run build` on the Mac is signed ad hoc**, so it runs only on the Mac that
  built it. A release is signed, notarised and put in a disk image by hand (README,
  Releasing; the record of 0.1.0 is in the risk check). Signing needs
  `PATH="/usr/bin:$PATH"` in front, because Anaconda's `xattr` shadows the system's here.
- **The bundle's minimum macOS is 13.0** (`tauri.macos.conf.json`): the JavaScript uses
  `Object.hasOwn` and private class fields, which need the WebKit of macOS 12.3 or later, and
  nothing older than this Mac's system has been tried. The build is arm64 only.
- **On the ThinkPad, Gleam, Erlang and rebar3 come from Homebrew** (`brew install gleam`), and
  Homebrew's `bin` is first on the `PATH`. Its GLib came along, so a bare `gsettings` is
  Homebrew's, which knows nothing of the desktop's settings: it reads GNOME's defaults and
  writes to a file of its own. For the desktop use `/usr/bin/gsettings`. The built binary
  links the system's libraries only (`ldd` shows nothing from Homebrew); check that again if
  the build ever picks up Homebrew's `pkg-config`.
- **On the Mac mini under Fedora Asahi Remix there is no Homebrew**: Erlang (OTP 27), Rust and
  Cargo (1.100) and Tauri's libraries come from `dnf`, and Gleam (the aarch64 musl executable)
  and rebar3 are single files in `~/.local/bin`, to be replaced by hand when a newer one is
  wanted. The kernel has 16 KiB pages; Lustre's Bun and WebKitGTK both run on it. The desktop
  is KDE Plasma, not GNOME. `sudo` asks for a password, so anything needing root is Jonathan's
  to run. `npm run build` there makes `Alquerque-0.1.0-1.aarch64.rpm`.
- **Fedora's npm 10 rewrites `package-lock.json`** on `npm install` (it drops the `libc`
  fields npm 11 wrote). Use `npm ci` there, or `git checkout package-lock.json` after.
- **Under `npm run dev` the binary is `target/debug/app`**, on every platform; only the
  packaged one is called `alquerque` (Linux) or `Alquerque`.
- **The RPM carries the licence and homepage** from `bundle.license` and `bundle.homepage` in
  `tauri.conf.json`. Tauri writes it without `rpmbuild`. It is not signed.
- **The native window and the installed app cannot be seen from here** (no screen-recording
  permission). Check what a program can, then ask Jonathan to look, saying exactly what to look
  for; the list is at the end of the risk check.
