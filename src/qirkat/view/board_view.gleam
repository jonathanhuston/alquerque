import gleam/dict
import gleam/float
import gleam/int
import gleam/list
import lustre/attribute.{attribute}
import lustre/element.{type Element}
import lustre/element/svg
import lustre/event
import qirkat/board.{type Board, Piece}
import qirkat/move.{type Move}
import qirkat/player.{Dark, Light}
import qirkat/position.{type Position, Position}

// Board layout constants
const padding = 40.0

const grid_size = 80.0

const board_size = 320.0

const piece_radius = 18.0

const piece_stroke_width = 3.5

const dot_radius = 5.0

fn pos_to_xy(pos: Position) -> #(Float, Float) {
  let x = padding +. int.to_float(pos.col) *. grid_size
  let y = padding +. int.to_float(pos.row) *. grid_size
  #(x, y)
}

pub fn render_board(
  board: Board,
  selected: Result(Position, Nil),
  valid_moves: List(Move),
  on_click: fn(Position) -> msg,
) -> Element(msg) {
  let total = board_size +. padding *. 2.0
  svg.svg(
    [
      attribute("viewBox", "0 0 " <> ftoa(total) <> " " <> ftoa(total)),
      attribute("width", "400"),
      attribute("height", "400"),
      attribute(
        "style",
        "display: block; margin: 0 auto; background-color: #000;",
      ),
    ],
    list.flatten([
      render_grid_lines(),
      render_valid_move_indicators(valid_moves),
      render_pieces(board, selected),
      render_click_targets(on_click),
    ]),
  )
}

fn render_grid_lines() -> List(Element(msg)) {
  let horizontal =
    list.map([0, 1, 2, 3, 4], fn(r) {
      let y = padding +. int.to_float(r) *. grid_size
      svg.line([
        attribute("x1", ftoa(padding)),
        attribute("y1", ftoa(y)),
        attribute("x2", ftoa(padding +. board_size)),
        attribute("y2", ftoa(y)),
        attribute("stroke", "#999"),
        attribute("stroke-width", "2"),
      ])
    })

  let vertical =
    list.map([0, 1, 2, 3, 4], fn(c) {
      let x = padding +. int.to_float(c) *. grid_size
      svg.line([
        attribute("x1", ftoa(x)),
        attribute("y1", ftoa(padding)),
        attribute("x2", ftoa(x)),
        attribute("y2", ftoa(padding +. board_size)),
        attribute("stroke", "#999"),
        attribute("stroke-width", "2"),
      ])
    })

  // Diagonals in every cell
  let diagonals =
    list.flat_map([0, 1, 2, 3], fn(r) {
      list.flat_map([0, 1, 2, 3], fn(c) {
        let x1 = padding +. int.to_float(c) *. grid_size
        let y1 = padding +. int.to_float(r) *. grid_size
        let x2 = x1 +. grid_size
        let y2 = y1 +. grid_size
        [
          // Top-left to bottom-right
          svg.line([
            attribute("x1", ftoa(x1)),
            attribute("y1", ftoa(y1)),
            attribute("x2", ftoa(x2)),
            attribute("y2", ftoa(y2)),
            attribute("stroke", "#999"),
            attribute("stroke-width", "2"),
          ]),
          // Top-right to bottom-left
          svg.line([
            attribute("x1", ftoa(x2)),
            attribute("y1", ftoa(y1)),
            attribute("x2", ftoa(x1)),
            attribute("y2", ftoa(y2)),
            attribute("stroke", "#999"),
            attribute("stroke-width", "2"),
          ]),
        ]
      })
    })

  list.flatten([horizontal, vertical, diagonals])
}

/// Render blue lines from each piece to its valid move destinations,
/// plus blue dots at each destination.
fn render_valid_move_indicators(valid_moves: List(Move)) -> List(Element(msg)) {
  list.flat_map(valid_moves, fn(m) {
    let from = move.move_from(m)
    let dest = move.move_to(m)
    let #(sx, sy) = pos_to_xy(from)
    let #(dx, dy) = pos_to_xy(dest)
    [
      svg.line([
        attribute("x1", ftoa(sx)),
        attribute("y1", ftoa(sy)),
        attribute("x2", ftoa(dx)),
        attribute("y2", ftoa(dy)),
        attribute("stroke", "#4488ff"),
        attribute("stroke-width", "3"),
      ]),
      svg.circle([
        attribute("cx", ftoa(dx)),
        attribute("cy", ftoa(dy)),
        attribute("r", ftoa(dot_radius)),
        attribute("fill", "#4488ff"),
      ]),
    ]
  })
}

fn render_pieces(
  board: Board,
  selected: Result(Position, Nil),
) -> List(Element(msg)) {
  dict.fold(board, [], fn(acc, pos, piece) {
    let #(x, y) = pos_to_xy(pos)
    let Piece(owner) = piece
    let is_selected = case selected {
      Ok(sel) -> sel == pos
      Error(_) -> False
    }
    let #(fill, stroke) = case owner, is_selected {
      // Selected pieces are filled solid
      Dark, True -> #("#A0522D", "#7A3B1E")
      Light, True -> #("#D2B48C", "#A89060")
      // Unselected pieces are outlined rings (hollow)
      Dark, False -> #("#000", "#A0522D")
      Light, False -> #("#000", "#D2B48C")
    }
    let circle =
      svg.circle([
        attribute("cx", ftoa(x)),
        attribute("cy", ftoa(y)),
        attribute("r", ftoa(piece_radius)),
        attribute("fill", fill),
        attribute("stroke", stroke),
        attribute("stroke-width", ftoa(piece_stroke_width)),
      ])
    [circle, ..acc]
  })
}

fn render_click_targets(on_click: fn(Position) -> msg) -> List(Element(msg)) {
  list.flat_map([0, 1, 2, 3, 4], fn(r) {
    list.map([0, 1, 2, 3, 4], fn(c) {
      let pos = Position(r, c)
      let #(x, y) = pos_to_xy(pos)
      svg.circle([
        attribute("cx", ftoa(x)),
        attribute("cy", ftoa(y)),
        attribute("r", ftoa(piece_radius +. 4.0)),
        attribute("fill", "transparent"),
        attribute("cursor", "pointer"),
        event.on_click(on_click(pos)),
      ])
    })
  })
}

fn ftoa(f: Float) -> String {
  float.to_string(f)
}
