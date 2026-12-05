# Alquerque

Qirkat, Jonathan's board game (Qirkat is the Arabic name of Alquerque), as a cross-platform
desktop app: the Gleam web app in a Tauri 2 window. Linux (Fedora, GNOME) is the first target,
Windows can follow, and the Mac build is a convenience while developing. The Swift app stays
the app for iOS and macOS and keeps the name Qirkat.

The short spec for step 1 is `docs/superpowers/specs/2026-12-04-alquerque-step-1.md`; what was
learned on the way, and what is still to be checked by eye, is `docs/risk-check.md`; the
original handoff is `docs/handoff-2026-12-04.md`.

## Where things stand

- **Step 1, wrap what exists: done on the Mac** (4 December 2026). Not yet done: the trial on
  the ThinkPad (toolchain, `gleam test`, `npx tauri dev`, the RPM, installed). The commands are
  in the README; record the trial in `docs/risk-check.md` as Desdemona's does.
- **Step 2 has not started and must not start unasked:** ask Jonathan which of the Swift app's
  features he wants (settings, Stories and Help, a menu, saving between launches; the list is in
  the handoff). It gets the full treatment: brainstorm, spec, plan, then code. The Swift source
  (`jonathanhuston/qirkat`, private) is not in this folder's parent; ask him to copy it in.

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
`tauri.conf.json`. Only the Mac one has been run.

`npm run play` against the built page: `npm run build:web`, `python3 -m http.server 8391 -d dist`,
`URL=http://127.0.0.1:8391 npm run play`. It writes `docs/screenshots/`.

## Layout

- `src/`, `test/`, `manifest.toml`: copied from `../Qirkat Gleam/qirkat` at `59955f5`,
  byte for byte. `src/qirkat.gleam` starts Lustre on `#app`; `qirkat/model` is the `Model`,
  `Msg` and `update`; `game`, `board`, `move`, `position`, `player` are the rules; `ai` is the
  search; `view`, `view/board_view`, `view/controls_view` draw with inline styles and SVG;
  `qirkat_ffi.mjs` wraps `setTimeout`.
- `gleam.toml`: the original's, except `[tools.lustre]`: the build writes `index.html` itself
  (title `Alquerque`, the reset as an inline stylesheet) and minifies.
- `src-tauri/`: as `tauri init` generated it, plus the per-platform configs and `app-icon.svg`
  (source of `icons/`, made with `npx tauri icon src-tauri/app-icon.svg`; delete the `android/`
  and `ios/` folders it also writes).
- `dev/play.mjs`: the scripted check, Playwright's WebKit.
- `docs/`: the spec, the risk check, screenshots, the handoff.

## Conventions

- **Leave `../Qirkat Gleam` alone**: no edits, no commits, no builds in it. It is the deployed
  web version. The folder name has a space; quote it.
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
- Run `gleam test` before every commit, and `gleam format --check` on any *new* Gleam module.
  The copied modules fail the format check as they came (see Gotchas) and are left that way.
- No credentials, team identifier, certificate hash or home-directory paths in any committed
  file.
- Git on `main`, no remote yet. Creating a GitHub repository, pushing and publishing are
  Jonathan's call each time: prepare, then ask. Commit messages end with a `Co-Authored-By:`
  trailer.

## Gotchas met so far

- **`gleam format --check src test` fails on seven copied files** under Gleam 1.19.2, exactly as
  they are in the original. Formatting them would make every one differ from the original;
  Jonathan decides (best done in the original first, then copied again).
- **A computer move outlives the game it was scheduled in.** `model.gleam` schedules the
  computer with a 500 ms timer and `handle_ai_move` checks only that a game is in progress, not
  whose turn it is. Undo (or Quit and a new game) inside that half second and the computer plays
  the move for the side now to move, the human's included. It is in the deployed web version
  too. Not fixed here (step 1 changes nothing in the game); `dev/play.mjs` waits for the
  computer's reply before it leaves a game. See the risk check.
- **The search runs on the page's own thread.** At AI strength 8 one move took about 21 s in
  WebKit here, and the window cannot repaint or take a click meanwhile. Strength 3, the
  default, is instant.
- **Lustre draws on the next animation frame.** A script that clicks and reads the DOM at once
  sees the old page; `dev/play.mjs` waits two frames after each click.
- **The setup screen is the tallest**: its content ends 629 px down, so the window's minimum
  height is 680, not Desdemona's 600.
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
- **The Mac build is unsigned** (ad hoc), so it runs only on the Mac that built it. Signing and
  notarising are in `../desdemona`'s README if ever wanted.
- **The native window and the installed app cannot be seen from here** (no screen-recording
  permission). Check what a program can, then ask Jonathan to look, saying exactly what to look
  for; the list is at the end of the risk check.
