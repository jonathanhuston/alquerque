// Plays the page by clicking, in WebKit (the engine of the Tauri window on the Mac and, as
// WebKitGTK, on Linux), and checks what a program can check.
//
//   npm run web      (in another terminal; or URL= a static server of dist/)
//   node dev/play.mjs
//
// Screenshots of each phase go to docs/screenshots/. Exits non-zero on any failed check.

import { webkit } from "playwright";
import { mkdirSync } from "node:fs";

const URL = process.env.URL || "http://localhost:1234";
const SHOTS = "docs/screenshots";
// The web view's size in the window of src-tauri/tauri.conf.json (514 x 860, minimum
// 300 x 515): on the Mac the configured height includes the 32 px title bar.
const WINDOW = { width: 514, height: 828 };
const MINIMUM = { width: 300, height: 483 };
// Shapes the window can be dragged to: the game must stay whole and centred in each.
const WIDE = { width: 1100, height: 700 };
const TALL = { width: 420, height: 900 };
const LIGHT = "#D2B48C";
const DARK = "#A0522D";

let passed = 0;
let failed = 0;
function check(name, ok, detail = "") {
  if (ok) {
    passed += 1;
    console.log(`  ok    ${name}`);
  } else {
    failed += 1;
    console.log(`  FAIL  ${name}${detail ? `: ${detail}` : ""}`);
  }
}

mkdirSync(SHOTS, { recursive: true });
const browser = await webkit.launch();
const page = await browser.newPage({ viewport: WINDOW });
const errors = [];
page.on("pageerror", (e) => errors.push(String(e)));
page.on("console", (m) => {
  if (m.type() === "error") errors.push(m.text());
});

// What the page shows, read from the DOM the Gleam view draws.
// The board is the alquerque board of the Swift app: diagonal lines meet only at the points
// where row + column is even. A blue line one point long and diagonal is a step, and must
// start from such a point. (A jump of several hops is hinted from its start to its last
// landing, so longer blue lines say nothing about single lines of the board.)
const even = ([r, c]) => (r + c) % 2 === 0;
const badSteps = [];
async function read() {
  const s = await readPage();
  for (const h of s.hints) {
    const dr = Math.abs(h.from[0] - h.to[0]);
    const dc = Math.abs(h.from[1] - h.to[1]);
    if (dr === 1 && dc === 1 && !even(h.from)) badSteps.push(`${h.from} to ${h.to}`);
  }
  return s;
}
async function readPage() {
  return page.evaluate(
    ([LIGHT, DARK]) => {
      const rc = (x, y) => [Math.round((y - 40) / 80), Math.round((x - 40) / 80)];
      const num = (e, a) => Number(e.getAttribute(a));
      const board = document.querySelector('svg[width="400"]');
      const pieces = [...board.querySelectorAll('circle[r="18.0"]')].map((c) => {
        const paint = [c.getAttribute("stroke"), c.getAttribute("fill")];
        const selected = c.getAttribute("fill") !== "#000";
        const owner = paint.includes(LIGHT) ? "light" : paint.includes(DARK) ? "dark" : "?";
        return { at: rc(num(c, "cx"), num(c, "cy")), owner, selected };
      });
      const hints = [...board.querySelectorAll('line[stroke="#4488ff"]')].map((l) => ({
        from: rc(num(l, "x1"), num(l, "y1")),
        to: rc(num(l, "x2"), num(l, "y2")),
      }));
      const diagonals = [...board.querySelectorAll('line[stroke="#999"]')]
        .map((l) => ({
          from: rc(num(l, "x1"), num(l, "y1")),
          to: rc(num(l, "x2"), num(l, "y2")),
        }))
        .filter((l) => l.from[0] !== l.to[0] && l.from[1] !== l.to[1]);
      const turnDot = document.querySelector('svg[width="16"] circle');
      const turn = !turnDot
        ? null
        : turnDot.getAttribute("fill") === LIGHT
          ? "light"
          : "dark";
      const root = document.getElementById("app").firstElementChild;
      const tally = [...root.children[1].querySelectorAll("span")].map((s) =>
        Number(s.textContent),
      );
      let bottom = 0;
      for (const e of root.querySelectorAll("button, svg, label, span")) {
        bottom = Math.max(bottom, e.getBoundingClientRect().bottom);
      }
      const doc = document.documentElement;
      const box = (e) => {
        const r = e.getBoundingClientRect();
        return { left: r.left, right: r.right, top: r.top, bottom: r.bottom, width: r.width };
      };
      return {
        frame: box(root),
        board: box(board),
        inner: { width: innerWidth, height: innerHeight },
        pieces,
        hints,
        diagonals,
        turn,
        tally,
        text: document.body.innerText,
        buttons: [...document.querySelectorAll("button")].map((b) => ({
          text: b.textContent,
          disabled: b.disabled,
        })),
        bottom,
        scrolls: doc.scrollHeight > innerHeight || doc.scrollWidth > innerWidth,
      };
    },
    [LIGHT, DARK],
  );
}

const key = (s) =>
  s.pieces
    .map((p) => `${p.owner[0]}${p.at}`)
    .sort()
    .join(" ");
const count = (s, owner) => s.pieces.filter((p) => p.owner === owner).length;
const button = (text) => page.locator("button", { hasText: new RegExp(`^${text}$`) }).first();
const point = ([r, c]) =>
  page.locator('svg[width="400"] circle[fill="transparent"]').nth(r * 5 + c);
const sleep = (ms) => page.waitForTimeout(ms);
// Lustre draws on the next animation frame, so a click is followed by two frames' wait.
const settle = () =>
  page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
async function tap(locator) {
  await locator.click();
  await settle();
}

async function waitFor(what, test, timeout = 15000) {
  const start = Date.now();
  for (;;) {
    const s = await read();
    if (test(s)) return s;
    if (Date.now() - start > timeout) {
      check(what, false, `timed out after ${timeout} ms`);
      return s;
    }
    await sleep(50);
  }
}

// One whole human turn: pick the first hinted move and follow it (a jump may go on).
async function humanTurn(side) {
  let s = await read();
  const before = key(s);
  const first = s.hints[0];
  await tap(point(first.from));
  await tap(point(first.to));
  if (key(await read()) === before) {
    // A jump of several hops is hinted from its start to its last landing but played a hop
    // at a time: the first hop lands two points away along some line.
    const [r, c] = first.from;
    const hops = [-2, 0, 2]
      .flatMap((dr) => [-2, 0, 2].map((dc) => [r + dr, c + dc]))
      .filter(([hr, hc]) => (hr !== r || hc !== c) && hr >= 0 && hr <= 4 && hc >= 0 && hc <= 4);
    for (const hop of hops) {
      await tap(point(first.from));
      await tap(point(hop));
      if (key(await read()) !== before) break;
    }
  }
  for (let i = 0; i < 12; i += 1) {
    s = await read();
    // Mid-jump: the same side is still to move and the piece that jumped is shown selected.
    if (s.turn !== side || !s.pieces.some((p) => p.selected)) break;
    if (s.hints.length === 0) break;
    await tap(point(s.hints[0].to));
  }
  return { before, after: key(await read()) };
}

// assets/fit.css and fit.js: at any window size the game is whole, centred both ways, and as
// large as fits; and the board is in the same place on every screen of the game.
const near = (a, b, by = 1) => Math.abs(a - b) <= by;
const boardAt = {};
async function fits(label) {
  for (const size of [WINDOW, MINIMUM, WIDE, TALL]) {
    await page.setViewportSize(size);
    await settle();
    const s = await read();
    const name = `${size.width} x ${size.height}`;
    const f = s.frame;
    check(
      `${label} fits ${name} without scrolling`,
      !s.scrolls && f.top >= -1 && f.left >= -1 && s.bottom <= size.height + 1
        && f.right <= size.width + 1,
      `content ends at ${s.bottom}, frame ${f.left} to ${f.right}`,
    );
    check(
      `${label} is centred in ${name}`,
      near(f.left, size.width - f.right) && near(f.top, size.height - f.bottom)
        && near(s.board.left, size.width - s.board.right),
      `margins left ${f.left}, right ${size.width - f.right}, top ${f.top}, `
        + `bottom ${size.height - f.bottom}`,
    );
    check(
      `${label} fills ${name} one way`,
      near(f.left, 0) || near(f.top, 0),
      `margins left ${f.left}, top ${f.top}`,
    );
    const at = `${Math.round(s.board.left)},${Math.round(s.board.top)},${Math.round(s.board.width)}`;
    boardAt[name] ??= at;
    check(`${label}: the board is where it was, in ${name}`, boardAt[name] === at,
      `${at}, was ${boardAt[name]}`);
  }
  await page.setViewportSize(WINDOW);
  await settle();
}

const shot = (name) => page.screenshot({ path: `${SHOTS}/${name}.png` });

// 1. The page as it opens -------------------------------------------------------------------
console.log(`1. Opening ${URL}`);
await page.goto(URL);
await page.waitForSelector("button");
let s = await read();
check("title is Alquerque", (await page.title()) === "Alquerque");
check("asks how many players", s.text.includes("How many players?"));
check("empty board, tally 0 0 0", s.pieces.length === 0 && s.tally.join() === "0,0,0");
check("the board has 16 diagonals, all between points where diagonals meet",
  s.diagonals.length === 16 && s.diagonals.every((l) => even(l.from) && even(l.to)),
  `${s.diagonals.length} diagonals`);
check("page background is black", await page.evaluate(
  () => getComputedStyle(document.body).backgroundColor === "rgb(0, 0, 0)",
));
check("no Tauri here: an ordinary browser", await page.evaluate(
  () => !("__TAURI_INTERNALS__" in window),
));
await fits("setup");
s = await read();
check("in the window's own size the game fills it both ways",
  near(s.frame.left, 0) && near(s.frame.top, 0) && near(s.board.width, WINDOW.width),
  `frame at ${s.frame.left}, ${s.frame.top}; board ${s.board.width} wide`);
await shot("setup");

// 2. One player, Light, against the computer ------------------------------------------------
console.log("2. One player as Light");
await tap(button("1"));
s = await read();
check("asks for a side", s.text.includes("Choose your side"));
await fits("choose side");
await shot("choose-side");
await tap(page.locator("button:has(svg)").first());
s = await read();
check("12 light and 12 dark pieces", count(s, "light") === 12 && count(s, "dark") === 12);
check("Light to move, legal moves shown", s.turn === "light" && s.hints.length > 0);
check("undo and redo start disabled",
  s.buttons.find((b) => b.text === "←").disabled && s.buttons.find((b) => b.text === "→").disabled);
await fits("playing");

const start = key(s);
for (let n = 1; n <= 3; n += 1) {
  const turn = await humanTurn("light");
  check(`move ${n}: the board changed`, turn.before !== turn.after);
  s = await waitFor(
    `move ${n}: the computer replies`,
    (t) => t.turn === "light" && key(t) !== turn.after,
  );
}
check("pieces were taken", s.pieces.length < 24, `${s.pieces.length} left`);
await shot("playing");

const beforeUndo = key(s);
await tap(button("←"));
s = await read();
check("undo changes the board", key(s) !== beforeUndo);
check("redo is now enabled", !s.buttons.find((b) => b.text === "→").disabled);
for (let i = 0; i < 20 && !(await read()).buttons.find((b) => b.text === "←").disabled; i += 1) {
  await tap(button("←"));
}
s = await read();
check("undo all the way returns the opening position", key(s) === start);

await tap(button("Resign"));
s = await read();
check("resigning ends the game: Dark wins", s.text.includes("wins") && s.tally.join() === "0,1,0",
  `tally ${s.tally}`);
check("asks how many players again", s.text.includes("How many players?"));
await fits("game over");
await shot("game-over");

// 3. One player as Dark: the computer opens -------------------------------------------------
console.log("3. One player as Dark");
await tap(button("1"));
await tap(page.locator("button:has(svg)").nth(1));
s = await read();
const opening = key(s);
s = await waitFor("the computer (Light) moves first", (t) => t.turn === "dark" && key(t) !== opening);
check("Dark to move after the computer's opening", s.turn === "dark" && s.hints.length > 0);
const reply = await humanTurn("dark");
check("Dark's move is played", reply.before !== reply.after);
// Quit at once, with the computer's answer still on its 500 ms timer: section 4 then starts a
// two-player game that the stale move must not touch.
await tap(button("Quit"));
s = await read();
check("Quit returns to setup, tally kept", s.text.includes("How many players?")
  && s.pieces.length === 0 && s.tally.join() === "0,1,0");

// 4. Two players: no computer ---------------------------------------------------------------
console.log("4. Two players");
await tap(button("2"));
let two = await humanTurn("light");
s = await read();
check("Light moves, then it is Dark's turn", two.before !== two.after && s.turn === "dark");
await sleep(1200);
check("no computer move follows", key(await read()) === two.after);
two = await humanTurn("dark");
s = await read();
check("Dark moves, then it is Light's turn", two.before !== two.after && s.turn === "light");
await tap(button("Quit"));

// 4b. A computer move scheduled before the game changed is dropped ----------------------------
// The computer moves 500 ms after it is scheduled. Until qirkat-gleam 48c04ef nothing cancelled
// that: Undo inside the half second and the computer moved one of the human's pieces; Quit and
// a two-player game inside it and the computer made a move there.
console.log("4b. Stale computer moves");
const QUICK = 400; // the change must land well inside the 500 ms for the check to mean anything
await tap(button("1"));
await tap(page.locator("button:has(svg)").first());
s = await read();
const fresh = key(s);
let t0 = Date.now();
await tap(point(s.hints[0].from));
await tap(point(s.hints[0].to));
await tap(button("←"));
let took = Date.now() - t0;
s = await read();
check(`undo straight after a move (${took} ms) restores the position`,
  took < QUICK && key(s) === fresh && s.turn === "light", `took ${took} ms`);
await sleep(900);
s = await read();
check("the computer's dropped move does not touch the human's pieces",
  key(s) === fresh && s.turn === "light");
const again = await humanTurn("light");
s = await waitFor("the computer still answers the next move",
  (t) => t.turn === "light" && key(t) !== again.after);
check("the computer still answers the next move", s.turn === "light" && key(s) !== again.after);

s = await read();
t0 = Date.now();
await tap(point(s.hints[0].from));
await tap(point(s.hints[0].to));
await tap(button("Quit"));
await tap(button("2"));
took = Date.now() - t0;
s = await read();
check(`a two-player game started straight after a move (${took} ms) is at the opening`,
  took < QUICK && key(s) === fresh && s.turn === "light", `took ${took} ms`);
await sleep(900);
s = await read();
check("the computer's dropped move does not play in the two-player game",
  key(s) === fresh && s.turn === "light");
await tap(button("Quit"));

// 5. Settings --------------------------------------------------------------------------------
console.log("5. Settings");
await tap(page.locator("label", { hasText: "Show valid moves" }));
await tap(page.locator("label", { hasText: "Allow takebacks" }));
await tap(button("2"));
s = await read();
check("Show valid moves off: no hints", s.hints.length === 0 && s.pieces.length === 24);
check("Allow takebacks off: no arrows", !s.buttons.some((b) => b.text === "←" || b.text === "→"));
await tap(button("Quit"));
await tap(page.locator("label", { hasText: "Show valid moves" }));
await tap(page.locator("label", { hasText: "Allow takebacks" }));

// 6. No players: the computer against itself, at each end of the strength scale -------------
// A piece may not step straight back to the point it last stepped from (the Swift app's
// rule), which is what makes a game between two computers end. While the games run, the
// script keeps its own note of where each piece last stepped from and checks that no blue
// line ever offers that step back. The computer moves at most twice a second and the page
// is read every 50 ms, so each change seen is one move.
const STUCK = 90000; // no move for this long, or this many moves, and the game is not ending
const TOO_LONG = 400;
const adjacent = (a, b) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1])) === 1;
console.log("6. No players (computer against computer)");
for (const strength of ["0", "8"]) {
  await tap(page.locator("button", { hasText: new RegExp(`^${strength}$`) }).last());
  const tallyBefore = (await read()).tally.reduce((a, b) => a + b, 0);
  await tap(button("0"));
  const t0 = Date.now();
  let moves = 0;
  let steps = 0;
  s = await read();
  let last = key(s);
  let before = s.pieces;
  let slowest = 0;
  let lastChange = Date.now();
  const cameFrom = new Map(); // "row,col" of a piece -> the point it last stepped from
  const steppedBack = [];
  for (;;) {
    s = await read();
    const k = key(s);
    if (k !== last) {
      moves += 1;
      slowest = Math.max(slowest, Date.now() - lastChange);
      lastChange = Date.now();
      last = k;
      const has = (list, p) => list.some((q) => q.owner === p.owner && `${q.at}` === `${p.at}`);
      const gone = before.filter((p) => !has(s.pieces, p));
      const come = s.pieces.filter((p) => !has(before, p));
      for (const p of gone) cameFrom.delete(`${p.at}`);
      for (const p of come) cameFrom.delete(`${p.at}`);
      if (gone.length === 1 && come.length === 1 && adjacent(gone[0].at, come[0].at)) {
        cameFrom.set(`${come[0].at}`, `${gone[0].at}`);
        steps += 1;
      }
      before = s.pieces;
    }
    for (const h of s.hints) {
      if (adjacent(h.from, h.to) && cameFrom.get(`${h.from}`) === `${h.to}`) {
        steppedBack.push(`${h.from} back to ${h.to}`);
      }
    }
    if (s.text.includes("How many players?")) break;
    if (moves >= TOO_LONG || Date.now() - lastChange > STUCK) break;
    await sleep(50);
  }
  const over = s.text.includes("How many players?");
  const tallyAfter = s.tally.reduce((a, b) => a + b, 0);
  check(
    `strength ${strength}: the game ends and is counted`,
    over && tallyAfter === tallyBefore + 1,
    `${moves} moves in ${Math.round((Date.now() - t0) / 1000)} s, tally ${s.tally}`,
  );
  check(
    `strength ${strength}: no piece is offered the step straight back (${steps} steps watched)`,
    steppedBack.length === 0 && steps > 0,
    [...new Set(steppedBack)].slice(0, 5).join("; "),
  );
  console.log(
    `        ${moves} moves in ${Math.round((Date.now() - t0) / 1000)} s; slowest move ${slowest} ms `
      + `(includes the 500 ms pause); tally ${s.tally.join(" ")}`,
  );
  await tap(button("Quit")); // back to setup, where the settings are
}
await tap(page.locator("button", { hasText: /^3$/ }).last());

// 7. Nothing went wrong on the page ----------------------------------------------------------
console.log("7. Errors");
check("no diagonal step was ever offered from a point without diagonals",
  badSteps.length === 0, [...new Set(badSteps)].slice(0, 5).join("; "));
check("no page errors or console errors", errors.length === 0, errors.join(" | "));

await browser.close();
console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed === 0 ? 0 : 1);
