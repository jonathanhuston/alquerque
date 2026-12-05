// Alquerque only (not part of the copied game): scales the game to fill the window.
//
// The Gleam view draws at a fixed size: a 400 px board with the tally above and the controls
// below, 644 px tall on its tallest screen (setup, with the settings). This sets --fit to the
// largest scale at which that box fits the window; assets/fit.css centres the box and applies
// the scale. The window's own size (src-tauri/tauri.conf.json) has the same proportions.
(function () {
  var WIDTH = 400;
  var HEIGHT = 644;
  var root = document.documentElement;
  root.style.setProperty("--game-width", WIDTH + "px");
  root.style.setProperty("--game-height", HEIGHT + "px");
  function fit() {
    var scale = Math.min(window.innerWidth / WIDTH, window.innerHeight / HEIGHT);
    if (scale > 0) root.style.setProperty("--fit", String(scale));
  }
  window.addEventListener("resize", fit);
  window.addEventListener("load", fit);
  fit();
})();
