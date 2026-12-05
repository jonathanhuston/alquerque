import gleam/int
import gleam/list
import lustre/attribute.{attribute}
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg
import lustre/event
import qirkat/player.{type Player, Dark, Light}

pub type Scores {
  Scores(light_wins: Int, dark_wins: Int, draws: Int)
}

pub fn render_score_bar(scores: Scores) -> Element(msg) {
  html.div(
    [attribute("style", score_bar_style())],
    [
      render_score_dot(Light),
      html.span(
        [attribute("style", "color: #D2B48C; margin: 0 6px;")],
        [element.text(int.to_string(scores.light_wins))],
      ),
      render_score_dot(Dark),
      html.span(
        [attribute("style", "color: #A0522D; margin: 0 6px;")],
        [element.text(int.to_string(scores.dark_wins))],
      ),
      render_half_dot(),
      html.span(
        [attribute("style", "color: #888; margin: 0 6px;")],
        [element.text(int.to_string(scores.draws))],
      ),
    ],
  )
}

fn render_score_dot(player: Player) -> Element(msg) {
  let #(fill, stroke) = case player {
    Light -> #("#D2B48C", "#A89060")
    Dark -> #("#A0522D", "#7A3B1E")
  }
  svg.svg(
    [
      attribute("width", "20"),
      attribute("height", "20"),
      attribute("viewBox", "0 0 20 20"),
      attribute("style", "vertical-align: middle;"),
    ],
    [
      svg.circle([
        attribute("cx", "10"),
        attribute("cy", "10"),
        attribute("r", "7"),
        attribute("fill", fill),
        attribute("stroke", stroke),
        attribute("stroke-width", "2"),
      ]),
    ],
  )
}

fn render_half_dot() -> Element(msg) {
  svg.svg(
    [
      attribute("width", "20"),
      attribute("height", "20"),
      attribute("viewBox", "0 0 20 20"),
      attribute("style", "vertical-align: middle;"),
    ],
    [
      svg.circle([
        attribute("cx", "10"),
        attribute("cy", "10"),
        attribute("r", "7"),
        attribute("fill", "#D2B48C"),
        attribute("stroke", "#A89060"),
        attribute("stroke-width", "2"),
        attribute("clip-path", "inset(0 50% 0 0)"),
      ]),
      svg.circle([
        attribute("cx", "10"),
        attribute("cy", "10"),
        attribute("r", "7"),
        attribute("fill", "#A0522D"),
        attribute("stroke", "#7A3B1E"),
        attribute("stroke-width", "2"),
        attribute("clip-path", "inset(0 0 0 50%)"),
      ]),
    ],
  )
}

// --- Setup controls: [0] [1] [2] [Quit] + "How many players?" ---

pub fn render_setup_controls(
  on_zero: msg,
  on_one: msg,
  on_two: msg,
  on_quit: msg,
) -> Element(msg) {
  html.div(
    [attribute("style", "text-align: center; padding: 8px 0;")],
    [
      html.div(
        [attribute("style", button_row_style())],
        [
          render_cell_button("0", on_zero),
          render_cell_button("1", on_one),
          render_cell_button("2", on_two),
          render_cell_button_last("Quit", on_quit),
        ],
      ),
      html.div(
        [attribute("style", prompt_style())],
        [element.text("How many players?")],
      ),
    ],
  )
}

// --- Choose side: [light-circle] [dark-circle] + "Choose your side" ---

pub fn render_choose_side(on_light: msg, on_dark: msg) -> Element(msg) {
  html.div(
    [attribute("style", "text-align: center; padding: 8px 0;")],
    [
      html.div(
        [attribute("style", button_row_style())],
        [
          render_circle_button(Light, on_light, cell_button_style()),
          render_circle_button(Dark, on_dark, cell_button_last_style()),
        ],
      ),
      html.div(
        [attribute("style", prompt_style())],
        [element.text("Choose your side")],
      ),
    ],
  )
}

fn render_circle_button(
  player: Player,
  on_click: msg,
  style: String,
) -> Element(msg) {
  let #(stroke_color) = case player {
    Light -> #("#D2B48C")
    Dark -> #("#A0522D")
  }
  html.button(
    [
      attribute("style", style),
      event.on_click(on_click),
    ],
    [
      svg.svg(
        [
          attribute("width", "20"),
          attribute("height", "20"),
          attribute("viewBox", "0 0 20 20"),
          attribute("style", "vertical-align: middle;"),
        ],
        [
          svg.circle([
            attribute("cx", "10"),
            attribute("cy", "10"),
            attribute("r", "7"),
            attribute("fill", "#000"),
            attribute("stroke", stroke_color),
            attribute("stroke-width", "2.5"),
          ]),
        ],
      ),
    ],
  )
}

// --- Playing controls: ← [Resign] [Quit] → ---

pub fn render_playing_controls(
  on_undo: msg,
  on_resign: msg,
  on_quit: msg,
  on_redo: msg,
  can_undo: Bool,
  can_redo: Bool,
  allow_takebacks: Bool,
) -> Element(msg) {
  html.div(
    [
      attribute(
        "style",
        "display: flex; justify-content: center; align-items: center; gap: 12px; padding: 8px 0;",
      ),
    ],
    [
      case allow_takebacks {
        True -> render_arrow("\u{2190}", on_undo, can_undo)
        False -> element.none()
      },
      html.div(
        [attribute("style", button_row_style())],
        [
          render_cell_button("Resign", on_resign),
          render_cell_button_last("Quit", on_quit),
        ],
      ),
      case allow_takebacks {
        True -> render_arrow("\u{2192}", on_redo, can_redo)
        False -> element.none()
      },
    ],
  )
}

fn render_arrow(label: String, on_click: msg, enabled: Bool) -> Element(msg) {
  let color = case enabled {
    True -> "#ccc"
    False -> "#444"
  }
  html.button(
    [
      attribute(
        "style",
        "background: none; border: none; color: "
          <> color
          <> "; font-size: 20px; cursor: "
          <> case enabled {
          True -> "pointer"
          False -> "default"
        }
          <> "; padding: 4px 8px;",
      ),
      attribute.disabled(!enabled),
      event.on_click(on_click),
    ],
    [element.text(label)],
  )
}

// --- Turn indicator ---

pub fn render_turn_indicator(current_player: Player) -> Element(msg) {
  let #(fill, stroke) = case current_player {
    Light -> #("#D2B48C", "#A89060")
    Dark -> #("#A0522D", "#7A3B1E")
  }
  html.div(
    [attribute("style", "text-align: center; padding: 8px 0;")],
    [
      svg.svg(
        [
          attribute("width", "16"),
          attribute("height", "16"),
          attribute("viewBox", "0 0 16 16"),
          attribute("style", "vertical-align: middle;"),
        ],
        [
          svg.circle([
            attribute("cx", "8"),
            attribute("cy", "8"),
            attribute("r", "6"),
            attribute("fill", fill),
            attribute("stroke", stroke),
            attribute("stroke-width", "1.5"),
          ]),
        ],
      ),
    ],
  )
}

// --- Game over message ---

pub fn render_game_over_message(
  winner: Result(Player, Nil),
) -> Element(msg) {
  case winner {
    Ok(player) -> {
      let #(stroke_color, text_color) = case player {
        Light -> #("#D2B48C", "#D2B48C")
        Dark -> #("#A0522D", "#A0522D")
      }
      html.div(
        [
          attribute(
            "style",
            "display: flex; justify-content: center; align-items: center; gap: 8px; padding: 12px 0;",
          ),
        ],
        [
          svg.svg(
            [
              attribute("width", "20"),
              attribute("height", "20"),
              attribute("viewBox", "0 0 20 20"),
              attribute("style", "vertical-align: middle;"),
            ],
            [
              svg.circle([
                attribute("cx", "10"),
                attribute("cy", "10"),
                attribute("r", "7"),
                attribute("fill", "#000"),
                attribute("stroke", stroke_color),
                attribute("stroke-width", "2.5"),
              ]),
            ],
          ),
          html.span(
            [
              attribute(
                "style",
                "color: " <> text_color <> "; font-size: 16px;",
              ),
            ],
            [element.text("wins")],
          ),
        ],
      )
    }
    Error(_) ->
      html.div(
        [
          attribute(
            "style",
            "text-align: center; color: #888; font-size: 16px; padding: 12px 0;",
          ),
        ],
        [element.text("Draw")],
      )
  }
}

// --- Settings ---

pub fn render_settings(
  ai_strength: Int,
  show_moves: Bool,
  allow_takebacks: Bool,
  on_strength: fn(Int) -> msg,
  on_toggle_moves: msg,
  on_toggle_takebacks: msg,
) -> Element(msg) {
  html.div(
    [
      attribute(
        "style",
        "text-align: center; padding: 16px 0; color: #D2B48C; font-size: 14px;",
      ),
    ],
    [
      html.div(
        [attribute("style", "margin-bottom: 12px;")],
        [
          html.span(
            [attribute("style", "color: #998060; margin-right: 8px;")],
            [element.text("AI Strength")],
          ),
          render_strength_selector(ai_strength, on_strength),
        ],
      ),
      html.div(
        [
          attribute(
            "style",
            "display: flex; justify-content: center; gap: 20px;",
          ),
        ],
        [
          render_toggle("Show valid moves", show_moves, on_toggle_moves),
          render_toggle("Allow takebacks", allow_takebacks, on_toggle_takebacks),
        ],
      ),
    ],
  )
}

fn render_strength_selector(
  current: Int,
  on_select: fn(Int) -> msg,
) -> Element(msg) {
  html.span(
    [attribute("style", "display: inline-flex; border: 1px solid #665540;")],
    list.map([0, 1, 2, 3, 4, 5, 6, 7, 8], fn(n) {
      let style = case n == current {
        True ->
          "background: #A0522D; color: #fff; border: none; border-right: 1px solid #665540; padding: 3px 8px; cursor: pointer; font-size: 13px;"
        False ->
          "background: none; color: #998060; border: none; border-right: 1px solid #665540; padding: 3px 8px; cursor: pointer; font-size: 13px;"
      }
      html.button(
        [attribute("style", style), event.on_click(on_select(n))],
        [element.text(int.to_string(n))],
      )
    }),
  )
}

fn render_toggle(label: String, active: Bool, on_toggle: msg) -> Element(msg) {
  let color = case active {
    True -> "#D2B48C"
    False -> "#665540"
  }
  html.label(
    [
      attribute(
        "style",
        "cursor: pointer; user-select: none; color: " <> color <> ";",
      ),
    ],
    [
      html.input([
        attribute("type", "checkbox"),
        attribute.checked(active),
        event.on_click(on_toggle),
        attribute(
          "style",
          "margin-right: 6px; cursor: pointer; accent-color: #A0522D;",
        ),
      ]),
      element.text(label),
    ],
  )
}

// --- Shared button styles ---

fn render_cell_button(label: String, on_click: msg) -> Element(msg) {
  html.button(
    [
      attribute("style", cell_button_style()),
      event.on_click(on_click),
    ],
    [element.text(label)],
  )
}

fn render_cell_button_last(label: String, on_click: msg) -> Element(msg) {
  html.button(
    [
      attribute("style", cell_button_last_style()),
      event.on_click(on_click),
    ],
    [element.text(label)],
  )
}

fn button_row_style() -> String {
  "display: inline-flex; border: 1px solid #888;"
}

fn cell_button_style() -> String {
  "background: none; color: #D2B48C; border: none; border-right: 1px solid #888; padding: 8px 24px; cursor: pointer; font-size: 15px; min-width: 60px;"
}

fn cell_button_last_style() -> String {
  "background: none; color: #D2B48C; border: none; padding: 8px 24px; cursor: pointer; font-size: 15px; min-width: 60px;"
}

fn score_bar_style() -> String {
  "display: flex; justify-content: center; align-items: center; padding: 8px 0; font-size: 16px;"
}

fn prompt_style() -> String {
  "color: #D2B48C; font-size: 15px; padding: 12px 0;"
}
