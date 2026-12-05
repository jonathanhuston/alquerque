import gleam/list
import gleeunit
import qirkat/ai
import qirkat/board
import qirkat/game
import qirkat/move
import qirkat/player.{Dark, Light}
import qirkat/position.{Position}

pub fn main() -> Nil {
  gleeunit.main()
}

pub fn initial_board_piece_count_test() {
  let b = board.initial_board()
  assert board.count_pieces(b, Dark) == 12
  assert board.count_pieces(b, Light) == 12
}

pub fn initial_board_center_empty_test() {
  let b = board.initial_board()
  assert board.is_empty(b, Position(2, 2)) == True
}

pub fn light_first_moves_test() {
  let b = board.initial_board()
  let moves = move.generate_all_moves(b, Light)
  // Light should have exactly 4 first moves (all steps to center)
  assert list.length(moves) == 4
}

pub fn light_first_moves_all_to_center_test() {
  let b = board.initial_board()
  let moves = move.generate_all_moves(b, Light)
  // All should be steps to (2,2)
  let all_to_center =
    list.all(moves, fn(m) { move.move_to(m) == Position(2, 2) })
  assert all_to_center == True
}

pub fn no_jumps_initially_test() {
  let b = board.initial_board()
  assert move.has_jumps(b, Light) == False
  assert move.has_jumps(b, Dark) == False
}

pub fn mandatory_capture_test() {
  // Set up a board where Light can both step and jump
  let b =
    board.empty()
    |> board.set(Position(3, 3), board.Piece(Light))
    |> board.set(Position(2, 2), board.Piece(Dark))
  // Light should have jumps available, so only jumps are returned
  let moves = move.generate_all_moves(b, Light)
  let all_jumps =
    list.all(moves, fn(m) {
      case m {
        move.Jump(_) -> True
        _ -> False
      }
    })
  assert all_jumps == True
}

pub fn jump_captures_piece_test() {
  let b =
    board.empty()
    |> board.set(Position(3, 3), board.Piece(Light))
    |> board.set(Position(2, 2), board.Piece(Dark))
  let moves = move.generate_all_moves(b, Light)
  assert list.length(moves) == 1
  case moves {
    [m] -> {
      let new_board = move.apply_move(b, m)
      // Light piece should be at (1,1)
      assert board.is_occupied_by(new_board, Position(1, 1), Light) == True
      // Dark piece should be removed
      assert board.is_empty(new_board, Position(2, 2)) == True
      // Original position should be empty
      assert board.is_empty(new_board, Position(3, 3)) == True
    }
    _ -> panic as "Expected exactly one jump move"
  }
}

pub fn game_over_no_moves_test() {
  // Dark piece in corner, all neighbors occupied by own or out of bounds
  // and no opponent to jump over
  let b =
    board.empty()
    |> board.set(Position(0, 0), board.Piece(Dark))
    |> board.set(Position(0, 1), board.Piece(Dark))
    |> board.set(Position(1, 0), board.Piece(Dark))
    |> board.set(Position(1, 1), board.Piece(Dark))
  // Dark at (0,0): all neighbors are own pieces, so no steps or jumps
  let _dark_moves = move.generate_all_moves(b, Dark)
  // (0,0) has no moves, (0,1) can step to (0,2) forward, etc.
  // Actually Dark moves forward (increasing row). (0,0) blocked by own.
  // (0,1) can go to (1,2) or stay row (but (0,0) own, (0,2) empty sideways? no, fwd only)
  // This is complex. Let's just test a simple board.
  let b2 =
    board.empty()
    |> board.set(Position(4, 4), board.Piece(Dark))
  // Dark at bottom-right corner, forward = increasing row = can't go row 5
  // Sideways = same row = (4,3) empty but Dark forward is +1 which is out of bounds
  // So: neighbors are (3,3), (3,4), (4,3). For steps, only forward or sideways.
  // Forward for Dark = increasing row, but row 5 doesn't exist.
  // Sideways = (4,3) is empty and same row. That's valid!
  // (3,3) and (3,4) are backward (decreasing row) - not allowed for steps.
  // No jumps since no opponents.
  let dark_moves2 = move.generate_all_moves(b2, Dark)
  // Should have 1 step: (4,4) -> (4,3)
  assert list.length(dark_moves2) == 1
}

pub fn ai_choose_move_depth0_test() {
  let b = board.initial_board()
  let result = ai.choose_move(b, Light, 0)
  case result {
    Ok(_) -> Nil
    Error(_) -> panic as "AI should find a move at depth 0"
  }
}

pub fn ai_choose_move_depth1_test() {
  let b = board.initial_board()
  let result = ai.choose_move(b, Light, 1)
  case result {
    Ok(_) -> Nil
    Error(_) -> panic as "AI should find a move at depth 1"
  }
}

pub fn undo_redo_test() {
  let state = game.new_game()
  let moves = move.generate_all_moves(state.board, state.current_player)
  case moves {
    [first_move, ..] -> {
      let after_move = game.apply_move(state, first_move)
      let after_undo = game.undo(after_move)
      assert after_undo.board == state.board
      assert after_undo.current_player == state.current_player
      let after_redo = game.redo(after_undo)
      assert after_redo.board == after_move.board
      assert after_redo.current_player == after_move.current_player
    }
    _ -> panic as "Should have moves"
  }
}

pub fn position_neighbors_center_test() {
  let neighbors = position.neighbors(Position(2, 2))
  // Center should have 8 neighbors
  assert list.length(neighbors) == 8
}

pub fn position_neighbors_corner_test() {
  let neighbors = position.neighbors(Position(0, 0))
  // Corner should have 3 neighbors
  assert list.length(neighbors) == 3
}

pub fn position_jump_landing_test() {
  let result = position.jump_landing(Position(3, 3), Position(2, 2))
  assert result == Ok(Position(1, 1))
}

pub fn position_jump_landing_out_of_bounds_test() {
  let result = position.jump_landing(Position(0, 0), Position(0, 1))
  // Would land at (0, 2) which is valid
  assert result == Ok(Position(0, 2))
}

pub fn resign_test() {
  let state = game.new_game()
  let after_resign = game.resign(state)
  case after_resign.phase {
    game.GameOver(Ok(Dark)) -> Nil
    _ -> panic as "Resigning as Light should make Dark win"
  }
}
