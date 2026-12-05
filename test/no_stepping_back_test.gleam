//// Tests for the rule of the full Qirkat app that a piece may not step
//// straight back: after a step, the point the piece came from is closed to it
//// for as long as it stays where it is. A jump lifts the bar, and jumps are
//// never barred. Steps go forward or sideways only, so in practice this stops
//// a piece from shuffling sideways and back, and with it a game from going
//// round in circles.

import gleam/int
import gleam/list
import gleam/order
import qirkat/ai
import qirkat/board.{type Board, Piece, Stepped}
import qirkat/game.{type GameState, GameOver, GameState, Playing}
import qirkat/move.{Jump, Step}
import qirkat/player.{type Player, Dark, Light}
import qirkat/position.{type Position, Position}

/// Where the piece at `pos` may step to, in order.
fn steps_from(b: Board, player: Player, pos: Position) -> List(#(Int, Int)) {
  move.generate_all_moves(b, player)
  |> list.filter_map(fn(m) {
    case m {
      Step(from, to) if from == pos -> Ok(#(to.row, to.col))
      _ -> Error(Nil)
    }
  })
  |> list.sort(fn(a, b) {
    order.break_tie(int.compare(a.0, b.0), int.compare(a.1, b.1))
  })
}

fn light_at(pos: Position) -> Board {
  board.empty() |> board.set(pos, Piece(Light))
}

/// Light, alone at the centre, steps sideways to (2,3).
fn after_sideways_step() -> Board {
  light_at(Position(2, 2))
  |> move.apply_move(Step(Position(2, 2), Position(2, 3)))
}

pub fn a_piece_set_down_may_step_either_way_test() {
  // Light moves up the board: ahead is (1,3), beside are (2,2) and (2,4)
  assert steps_from(light_at(Position(2, 3)), Light, Position(2, 3))
    == [#(1, 3), #(2, 2), #(2, 4)]
}

pub fn a_sideways_step_cannot_be_taken_back_test() {
  assert steps_from(after_sideways_step(), Light, Position(2, 3))
    == [#(1, 3), #(2, 4)]
}

pub fn a_step_is_remembered_on_the_board_test() {
  let b = after_sideways_step()
  assert board.get(b, Position(2, 3)) == Ok(Stepped(Light, Position(2, 2)))
  assert board.stepped_from(b, Position(2, 3)) == Ok(Position(2, 2))
  assert board.is_occupied_by(b, Position(2, 3), Light)
  assert board.count_pieces(b, Light) == 1
  assert board.player_positions(b, Light) == [Position(2, 3)]
}

pub fn the_bar_lasts_while_the_piece_stays_test() {
  // Dark makes a move elsewhere; Light's piece is still barred from (2,2)
  let b =
    after_sideways_step()
    |> board.set(Position(0, 0), Piece(Dark))
    |> move.apply_move(Step(Position(0, 0), Position(1, 0)))
  assert steps_from(b, Light, Position(2, 3)) == [#(1, 3), #(2, 4)]
}

pub fn the_bar_follows_the_latest_step_test() {
  // On to (2,4): now (2,3) is closed, and (2,2) is no longer next to it
  let b =
    after_sideways_step()
    |> move.apply_move(Step(Position(2, 3), Position(2, 4)))
  assert steps_from(b, Light, Position(2, 4)) == [#(1, 3), #(1, 4)]

  // Forward to (1,4), then sideways to (1,3): only (1,4) is closed
  let b =
    b
    |> move.apply_move(Step(Position(2, 4), Position(1, 4)))
    |> move.apply_move(Step(Position(1, 4), Position(1, 3)))
  assert steps_from(b, Light, Position(1, 3))
    == [#(0, 2), #(0, 3), #(0, 4), #(1, 2)]
}

pub fn a_jump_lifts_the_bar_test() {
  // Light stepped (2,2) to (2,3). Dark now stands on (2,2), and Light jumps
  // it, landing on (2,1). From there Light may step to (2,2) again.
  let b = after_sideways_step() |> board.set(Position(2, 2), Piece(Dark))
  let assert [Jump([seg]) as jump] = move.generate_all_moves(b, Light)
  assert seg.to == Position(2, 1)
  let b = move.apply_move(b, jump)
  assert board.get(b, Position(2, 1)) == Ok(Piece(Light))
  assert steps_from(b, Light, Position(2, 1)) == [#(1, 1), #(2, 0), #(2, 2)]
}

pub fn a_captured_piece_takes_its_bar_with_it_test() {
  // Light's piece on (2,3), barred from (2,2), is jumped by Dark. A second
  // Light piece that later jumps onto (2,3) is not barred from anything.
  let b =
    after_sideways_step()
    |> board.set(Position(2, 4), Piece(Dark))
    |> board.jump_piece(Position(2, 4), Position(2, 3), Position(2, 2))
  assert board.get(b, Position(2, 3)) == Error(Nil)
  let b =
    b
    |> board.set(Position(4, 3), Piece(Light))
    |> board.set(Position(3, 3), Piece(Dark))
    |> board.jump_piece(Position(4, 3), Position(3, 3), Position(2, 3))
  assert board.get(b, Position(2, 3)) == Ok(Piece(Light))
  assert board.stepped_from(b, Position(2, 3)) == Error(Nil)
}

pub fn a_piece_with_only_the_way_back_cannot_move_test() {
  // On the far row a piece can only step sideways. Light steps (0,3) to the
  // corner (0,4): the one point beside it is the one it came from.
  let b =
    light_at(Position(0, 3))
    |> move.apply_move(Step(Position(0, 3), Position(0, 4)))
  assert move.generate_all_moves(b, Light) == []
  assert ai.choose_move(b, Light, 2) == Error(Nil)
}

pub fn a_side_left_with_only_the_way_back_loses_test() {
  let b =
    board.empty()
    |> board.set(Position(0, 4), Stepped(Light, Position(0, 3)))
    |> board.set(Position(2, 0), Piece(Dark))
  let state =
    GameState(
      board: b,
      current_player: Dark,
      phase: Playing,
      history: [],
      redo_stack: [],
    )
  let after = game.apply_move(state, Step(Position(2, 0), Position(3, 0)))
  assert after.phase == GameOver(Ok(Dark))
}

pub fn undo_and_redo_carry_the_bar_test() {
  // The opening's sideways step into the centre
  let state = game.new_game()
  let after = game.apply_move(state, Step(Position(2, 3), Position(2, 2)))
  assert board.get(after.board, Position(2, 2))
    == Ok(Stepped(Light, Position(2, 3)))
  let undone = game.undo(after)
  assert undone.board == state.board
  assert game.redo(undone).board == after.board
}

/// The computer plays itself at `depth` until the game is over, or `left`
/// moves have been made.
fn play_out(state: GameState, depth: Int, left: Int) -> GameState {
  case state.phase, left {
    Playing, n if n > 0 ->
      case ai.choose_move(state.board, state.current_player, depth) {
        Ok(m) -> play_out(game.apply_move(state, m), depth, left - 1)
        Error(_) -> state
      }
    _, _ -> state
  }
}

pub fn a_game_between_computers_ends_test() {
  // Without the rule the computer shuffles pieces sideways and back for ever.
  list.each([1, 2, 3], fn(depth) {
    let end = play_out(game.new_game(), depth, 400)
    let assert GameOver(_) = end.phase
  })
}
