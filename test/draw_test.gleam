//// Tests for how a game ends, as in the full Qirkat app. When the side to
//// move cannot move, the side that has just moved wins, provided it could
//// itself still move. If neither side can move, the game is a draw. A side
//// with no pieces left has lost whatever the other can do.

import gleam/float
import qirkat/ai
import qirkat/board.{type Board, Piece, Stepped}
import qirkat/game.{type GameState, GameOver, GameState, Playing}
import qirkat/model.{BoardClick, Human, Model}
import qirkat/move.{Jump, JumpSegment, Step}
import qirkat/player.{type Player, Dark, Light}
import qirkat/position.{Position}

fn playing(b: Board, to_move: Player) -> GameState {
  GameState(
    board: b,
    current_player: to_move,
    phase: Playing,
    history: [],
    redo_stack: [],
  )
}

/// Light's one piece is in the corner of the far row, having stepped there
/// from (0,3): it cannot move. Dark's one piece is on (4,1), on its own far
/// row, where it can only step sideways.
fn light_stuck() -> Board {
  board.empty()
  |> board.set(Position(0, 4), Stepped(Light, Position(0, 3)))
  |> board.set(Position(4, 1), Piece(Dark))
}

pub fn neither_side_can_move_is_a_draw_test() {
  // Dark steps into its own corner: the way back is closed, so now neither
  // side can move.
  let after =
    game.apply_move(
      playing(light_stuck(), Dark),
      Step(Position(4, 1), Position(4, 0)),
    )
  assert move.generate_all_moves(after.board, Light) == []
  assert move.generate_all_moves(after.board, Dark) == []
  assert after.phase == GameOver(Error(Nil))
}

pub fn the_side_that_can_still_move_wins_test() {
  // Dark steps the other way and could go on to (4,3): Dark wins.
  let after =
    game.apply_move(
      playing(light_stuck(), Dark),
      Step(Position(4, 1), Position(4, 2)),
    )
  assert after.phase == GameOver(Ok(Dark))
}

pub fn taking_the_last_piece_wins_even_with_no_move_left_test() {
  // Light fills its far row by jumping Dark's last piece. Light has no move
  // left, but Dark has no pieces: Light wins.
  let b =
    board.empty()
    |> board.set(Position(0, 0), Piece(Light))
    |> board.set(Position(0, 1), Piece(Light))
    |> board.set(Position(0, 2), Piece(Light))
    |> board.set(Position(0, 3), Piece(Light))
    |> board.set(Position(2, 4), Piece(Light))
    |> board.set(Position(1, 4), Piece(Dark))
  let jump = Jump([JumpSegment(Position(2, 4), Position(1, 4), Position(0, 4))])
  let after = game.apply_move(playing(b, Light), jump)
  assert move.generate_all_moves(after.board, Light) == []
  assert after.phase == GameOver(Ok(Light))
}

pub fn a_jump_made_hop_by_hop_can_end_in_a_draw_test() {
  // The same ending reached the way a person plays a jump, one hop at a
  // time: Dark on (2,0) jumps Light's piece on (3,0) and lands in the corner
  // (4,0), next to its own piece on (4,1), which came from (4,2) and may not
  // step back. Neither Dark piece can move, and Light's last piece is stuck
  // in its corner.
  let b =
    board.empty()
    |> board.set(Position(0, 4), Stepped(Light, Position(0, 3)))
    |> board.set(Position(3, 0), Piece(Light))
    |> board.set(Position(2, 0), Piece(Dark))
    |> board.set(Position(4, 1), Stepped(Dark, Position(4, 2)))
  let seg = JumpSegment(Position(2, 0), Position(3, 0), Position(4, 0))
  let after = game.begin_jump(playing(b, Dark), seg)
  assert move.generate_all_moves(after.board, Light) == []
  assert move.generate_all_moves(after.board, Dark) == []
  assert after.phase == GameOver(Error(Nil))
}

pub fn a_drawn_game_is_counted_as_a_draw_test() {
  // Two people at the board: Dark clicks its piece and then the corner.
  let #(m, _) = model.init(Nil)
  let m =
    Model(
      ..m,
      game: playing(light_stuck(), Dark),
      num_players: 2,
      light_mode: Human,
      dark_mode: Human,
    )
  let #(m, _) = model.update(m, BoardClick(Position(4, 1)))
  let #(m, _) = model.update(m, BoardClick(Position(4, 0)))
  assert m.game.phase == GameOver(Error(Nil))
  assert #(m.light_wins, m.dark_wins, m.draws) == #(0, 0, 1)
}

pub fn the_computer_prefers_a_win_to_a_draw_test() {
  // From (4,1) Dark can step to (4,0), a draw, or to (4,2), a win.
  let assert Ok(m) = ai.choose_move(light_stuck(), Dark, 2)
  assert m == Step(Position(4, 1), Position(4, 2))
}

pub fn a_position_where_neither_can_move_is_scored_level_test() {
  // One piece each, neither able to move: no thousand-point win either way.
  let b =
    board.empty()
    |> board.set(Position(0, 4), Stepped(Light, Position(0, 3)))
    |> board.set(Position(4, 0), Stepped(Dark, Position(4, 1)))
  assert float.absolute_value(game.evaluate(b)) <. 100.0
}
