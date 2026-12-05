//// Tests for the lines of the board: which points are joined, in the rules
//// (`qirkat/position`, `qirkat/move`) and in the drawing (`qirkat/view/board_view`).
////
//// The board is the alquerque board of the full Qirkat app. Every point is
//// joined to the points beside, above and below it. Only the points where
//// row + column is even are joined diagonally as well, so each of the sixteen
//// squares has one diagonal, not two.

import gleam/int
import gleam/list
import gleam/order
import gleam/string
import lustre/element
import qirkat/board
import qirkat/move
import qirkat/player.{Dark, Light}
import qirkat/position.{type Position, Position}
import qirkat/view/board_view

fn sorted(positions: List(Position)) -> List(#(Int, Int)) {
  positions
  |> list.map(fn(p) { #(p.row, p.col) })
  |> list.sort(fn(a, b) {
    order.break_tie(int.compare(a.0, b.0), int.compare(a.1, b.1))
  })
}

// --- The rules ---

pub fn even_inner_point_has_eight_neighbors_test() {
  // (1,1): 1 + 1 is even, so straight and diagonal lines
  assert sorted(position.neighbors(Position(1, 1)))
    == [
      #(0, 0),
      #(0, 1),
      #(0, 2),
      #(1, 0),
      #(1, 2),
      #(2, 0),
      #(2, 1),
      #(2, 2),
    ]
}

pub fn odd_inner_point_has_four_neighbors_test() {
  // (1,2): 1 + 2 is odd, so straight lines only
  assert sorted(position.neighbors(Position(1, 2)))
    == [#(0, 2), #(1, 1), #(1, 3), #(2, 2)]
}

pub fn odd_edge_point_has_three_neighbors_test() {
  assert sorted(position.neighbors(Position(0, 1)))
    == [#(0, 0), #(0, 2), #(1, 1)]
}

pub fn even_edge_point_has_five_neighbors_test() {
  assert sorted(position.neighbors(Position(0, 2)))
    == [#(0, 1), #(0, 3), #(1, 1), #(1, 2), #(1, 3)]
}

pub fn the_board_has_fifty_six_lines_test() {
  // 40 straight segments and 16 diagonal ones, each counted from both ends
  let ends =
    position.all_positions()
    |> list.map(fn(p) { list.length(position.neighbors(p)) })
    |> list.fold(0, fn(a, b) { a + b })
  assert ends == 2 * { 40 + 16 }
}

pub fn every_line_runs_both_ways_test() {
  list.each(position.all_positions(), fn(p) {
    list.each(position.neighbors(p), fn(n) {
      assert list.contains(position.neighbors(n), p)
    })
  })
}

pub fn no_diagonal_step_from_an_odd_point_test() {
  // Light moves up the board (toward row 0). From (2,1) the lines lead to
  // (1,1) ahead and to (2,0) and (2,2) beside it, and not to (1,0) or (1,2).
  let b = board.empty() |> board.set(Position(2, 1), board.Piece(Light))
  let steps =
    move.generate_all_moves(b, Light)
    |> list.map(move.move_to)
  assert sorted(steps) == [#(1, 1), #(2, 0), #(2, 2)]
}

pub fn diagonal_step_from_an_even_point_test() {
  let b = board.empty() |> board.set(Position(2, 2), board.Piece(Light))
  let steps =
    move.generate_all_moves(b, Light)
    |> list.map(move.move_to)
  assert sorted(steps) == [#(1, 1), #(1, 2), #(1, 3), #(2, 1), #(2, 3)]
}

pub fn no_diagonal_jump_from_an_odd_point_test() {
  // Dark at (1,2) is diagonally next to Light at (2,1), with (0,3) free
  // beyond it, but no line joins (2,1) and (1,2): there is no jump, only steps.
  let b =
    board.empty()
    |> board.set(Position(2, 1), board.Piece(Light))
    |> board.set(Position(1, 2), board.Piece(Dark))
  let moves = move.generate_all_moves(b, Light)
  assert list.all(moves, fn(m) {
    case m {
      move.Step(_, _) -> True
      move.Jump(_) -> False
    }
  })
}

pub fn diagonal_jump_from_an_even_point_test() {
  let b =
    board.empty()
    |> board.set(Position(2, 2), board.Piece(Light))
    |> board.set(Position(1, 1), board.Piece(Dark))
  let assert [move.Jump([seg])] = move.generate_all_moves(b, Light)
  assert seg.to == Position(0, 0)
}

// --- The drawing ---

fn count(in text: String, of part: String) -> Int {
  list.length(string.split(text, part)) - 1
}

pub fn the_board_is_drawn_with_one_diagonal_a_square_test() {
  let svg =
    board_view.render_board(board.empty(), Error(Nil), [], fn(p) { p })
    |> element.to_string
  // 5 lines across, 5 down, and one diagonal in each of the 16 squares
  assert count(in: svg, of: "<line") == 5 + 5 + 16
}

pub fn the_drawn_diagonals_are_the_lines_of_the_rules_test() {
  // Each diagonal segment joins two points that are neighbors in the rules.
  list.each(board_view.diagonal_segments(), fn(segment) {
    let #(from, to) = segment
    assert list.contains(position.neighbors(from), to)
  })
  assert list.length(board_view.diagonal_segments()) == 16
}
