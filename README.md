# Alquerque

Qirkat, also known as alquerque, is a board game that was popular in medieval Spain and later grew into checkers. Alquerque is a small desktop version of it: you play against the computer, against another person at the same screen, or watch the computer play itself. It is the [Gleam](https://gleam.run) and [Lustre](https://hexdocs.pm/lustre) code of the web version, [Qirkat Gleam](https://github.com/jonathanhuston/qirkat-gleam), unchanged, in a [Tauri 2](https://v2.tauri.app) window, so that one source makes an app for Linux, Windows and the Mac.

<img src="docs/screenshots/playing.png" width="360" alt="The Alquerque window during a game: a five by five board of points joined by straight lines and, at every other point, diagonal ones; Dark rings above and Light rings below, blue lines marking Light's legal moves, the tally above and the Resign and Quit buttons below">

The full game is the [Qirkat app](https://apps.apple.com/us/app/qirkat/id1552978807) for iPhone, iPad and Mac, which comes with documentation, move suggestions, analysis tools and three short stories. The web version is played at <https://qirkat.com/play/>.

## Getting it

**On a Mac**, download the disk image from the [latest release](https://github.com/jonathanhuston/alquerque/releases/latest), open it, and drag Alquerque to your Applications folder. It needs an Apple-silicon Mac with macOS 13 or later, and it opens without a security warning, since the app is signed and notarised.

**On Linux and Windows** there is no package to download yet: build it from source, as below. The configuration for an RPM and for a Windows installer is in place, but neither has been built or tried so far.

## Playing

Each side has twelve pieces on a board of five points by five, with only the centre point free. Every point is joined by a line to the points beside, above and below it; diagonal lines meet only at every other point (the corners, the centre and the points in step with them). Light moves first.

- A piece moves along a line to the next point, if it is free, forward or sideways but never backward.
- A piece may not step straight back to the point it has just stepped from, however many turns it waits there. Once it has stepped somewhere else, or jumped, that point is open to it again.
- A piece captures by jumping over an opponent's piece next to it to the free point beyond, in any direction, backward included.
- If you can jump, you must. When more than one jump is open, you choose.
- A piece that can jump again from where it lands must go on jumping until it cannot.
- A player who cannot move loses, unless the other player could not move either: then the game is a draw.

To move, click a piece and then the point it should go to. A multiple jump is made one hop at a time.

The start screen asks how many players there are (0, 1 or 2; with one, you then choose your side) and holds the three settings:

- **AI Strength**, from 0 to 8, is how many moves ahead the computer looks. At 0 it plays the first move it finds; it starts at 3.
- **Show valid moves** draws a blue line from each piece that can move to the point it can reach.
- **Allow takebacks** adds the two arrows beside Resign and Quit, which take back and replay one move at a time.

**Resign** gives the game to the other side, and **Quit** goes back to the start screen. The tally above the board counts each side's wins, and the draws.

Two limits of this version:

- Nothing is saved. Quitting the app starts again with the settings as they were at first and the tally at zero.
- The computer thinks on the window's own thread, so at the highest strengths the window can stop responding for a few seconds while it does.

The window can be resized; the game grows and shrinks to fill it and stays in the middle.

## Running it from source

You need:

- Gleam (developed with 1.19.2) with Erlang/OTP and rebar3. The game compiles to JavaScript, but
  Lustre's dev tools, which bundle it, run on Erlang;
- Node and npm (developed with Node 26.13 and npm 11.20);
- Rust 1.92 or later through rustup (developed with 1.100.1), and the system libraries Tauri
  asks for on your platform (<https://v2.tauri.app/start/prerequisites/>).

```sh
git clone https://github.com/jonathanhuston/alquerque.git
cd alquerque
npm install
npm test         # gleam test
npm run dev      # the app in its window, with live reload
npm run build    # the package for the platform you are on
```

The first `npm run dev` or `npm run build` downloads Bun into `.lustre/` and compiles Tauri's
Rust crates, which takes a minute or two and leaves about 3 GB in `src-tauri/target/`.
`npm run web` runs the same page in an ordinary browser at <http://localhost:1234>.

`npm run build` makes:

| Platform | Package | Where |
|---|---|---|
| macOS | `Alquerque.app`, signed only for the Mac that built it (see [Releasing](#releasing)) | `src-tauri/target/release/bundle/macos/` |
| Linux | an RPM | `src-tauri/target/release/bundle/rpm/` |
| Windows | an NSIS installer | `src-tauri/target/release/bundle/nsis/` |

Only the Mac build has been run so far. Each platform's package has to be built on that
platform.

### On Fedora

Not yet tried; written from Tauri's prerequisites page, Gleam's install pages and the Fedora
trial of [Desdemona](https://github.com/jonathanhuston/desdemona), another game built this way. Tauri's libraries, from its page for Fedora:

```sh
sudo dnf check-update
sudo dnf install webkit2gtk4.1-devel openssl-devel curl wget file \
  libappindicator-gtk3-devel librsvg2-devel libxdo-devel
sudo dnf group install "c-development"
```

Rust through rustup (<https://www.rust-lang.org/tools/install>), then Node and Erlang:

```sh
sudo dnf install nodejs npm erlang rebar3
```

Gleam's install pages have no Fedora section and name no `dnf` package for Gleam or Erlang, so
the `erlang` and `rebar3` package names above are Fedora's as remembered, not checked; `dnf
search erlang rebar3` will say. Check the Erlang version against
<https://gleam.run/documentation/compatibility-reference/>. For Gleam itself the route its pages
give for any Linux is the precompiled executable: download the x86_64 Linux tarball and its
`.sha256` file from <https://github.com/gleam-lang/gleam/releases>, then

```sh
sha256sum -c gleam.tar.gz.sha256
tar xf gleam.tar.gz
chmod +x gleam
mv gleam ~/.local/bin/
```

Then:

```sh
git clone https://github.com/jonathanhuston/alquerque.git
cd alquerque
npm install
npm test
npm run dev
npm run build
sudo dnf install src-tauri/target/release/bundle/rpm/*.rpm
```

If the window is blank or flickers, see <https://v2.tauri.app/develop/debug/linux-graphics/>.

## Checking it

`npm run play` (with `npm run web` running) plays the page by clicking, in Playwright's WebKit:
every number of players, both sides, undo, redo, resign, quit, the settings, the tally, a
computer move overtaken by Undo or a new game, and a whole computer-against-computer game at
the lowest and the highest strength. It needs
`npx playwright install webkit` once.

## How it is built

| | |
|---|---|
| `src/`, `test/` | the game, copied unchanged from [Qirkat Gleam](https://github.com/jonathanhuston/qirkat-gleam): rules (`game`, `board`, `move`, `position`, `player`), the search (`ai`), the Lustre model and views. Changes to the game are made there and copied here |
| `gleam.toml` | the web version's, with the page (title, reset) generated by Lustre's dev tools |
| `assets/` | `fit.css` and `fit.js`, which scale the game to fill the window and keep it centred |
| `src-tauri/` | the Tauri shell as `tauri init` wrote it, the window and bundle settings, per-platform overrides, the icon |
| `dev/play.mjs` | the scripted check |
| `docs/` | the spec for this step, the risk check, screenshots, the original handoff |

What was learned on the way, and what still has to be looked at by eye, is in
[docs/risk-check.md](docs/risk-check.md).

## Releasing

To open on other Macs without a warning, the app has to be signed with a Developer ID and notarised by Apple. With a "Developer ID Application" certificate in the keychain:

```sh
APPLE_SIGNING_IDENTITY="Developer ID Application: <Your Name> (<TEAMID>)" npm run build
```

The identity's full name is listed by `security find-identity -v -p codesigning`. Tauri signs the app with the hardened runtime and, with no Apple ID or API key variables set, skips notarising. Before signing it runs `xattr -cr` on the bundle, which needs the system's `/usr/bin/xattr`: if another `xattr` comes first on your `PATH` (Anaconda installs one without `-r`), put `PATH="/usr/bin:$PATH"` in front of the command.

Notarising and the disk image are done by hand, from `src-tauri/target/release/bundle/macos/`, with notary credentials stored once with `xcrun notarytool store-credentials <profile>`:

```sh
ditto -c -k --keepParent Alquerque.app Alquerque.zip
xcrun notarytool submit Alquerque.zip --keychain-profile <profile> --wait
xcrun stapler staple Alquerque.app
spctl -a -vv Alquerque.app       # expect: Notarized Developer ID
```

Then the disk image, with the stapled app beside a link to `/Applications`:

```sh
mkdir <staging> && ditto Alquerque.app <staging>/Alquerque.app && ln -s /Applications <staging>/Applications
hdiutil create -volname Alquerque -srcfolder <staging> -ov -format UDZO Alquerque.dmg
codesign --sign "<identity>" --timestamp Alquerque.dmg
xcrun notarytool submit Alquerque.dmg --keychain-profile <profile> --wait
xcrun stapler staple Alquerque.dmg
spctl -a -t open --context context:primary-signature -v Alquerque.dmg
```

The dmg is made by hand because Tauri's own dmg step builds the app again and would lose the staple. The image is not in the repository: it is built into `release/`, which git ignores, and published on the [releases page](https://github.com/jonathanhuston/alquerque/releases).

## History

Jonathan Huston wrote Qirkat in Swift for iPhone, iPad and Mac. The Gleam web version was written in February 2026 and Alquerque in December 2026, both using Claude.

## Licence

The code in this repository is released under the [MIT licence](LICENSE). The full Qirkat app is a separate program and is not part of it.
