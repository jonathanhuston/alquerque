import gleam/dict
import gleam/float
import gleam/int
import gleam/list
import qirkat/board.{type Board}
import qirkat/move.{type Move}
import qirkat/player.{type Player, Dark, Light}
import qirkat/position.{Position}

pub type Phase {
  Setup
  ChooseSide
  Playing
  MidJump(pos: position.Position)
  GameOver(winner: Result(Player, Nil))
}

pub type GameState {
  GameState(
    board: Board,
    current_player: Player,
    phase: Phase,
    history: List(HistoryEntry),
    redo_stack: List(HistoryEntry),
  )
}

pub type HistoryEntry {
  HistoryEntry(board: Board, player: Player, phase: Phase)
}

pub fn new_game() -> GameState {
  GameState(
    board: board.initial_board(),
    current_player: Light,
    phase: Playing,
    history: [],
    redo_stack: [],
  )
}

/// Apply a full move, switch turns, check for game over
pub fn apply_move(state: GameState, m: Move) -> GameState {
  let entry = HistoryEntry(state.board, state.current_player, state.phase)
  let new_board = move.apply_move(state.board, m)
  let next_player = player.opponent(state.current_player)

  // Check game over
  let next_moves = move.generate_all_moves(new_board, next_player)
  let phase = case next_moves {
    [] -> {
      // Next player has no moves - current player wins
      // But also check if next player has any pieces
      let next_count = board.count_pieces(new_board, next_player)
      case next_count {
        0 -> GameOver(Ok(state.current_player))
        _ -> GameOver(Ok(state.current_player))
      }
    }
    _ -> Playing
  }

  GameState(
    board: new_board,
    current_player: next_player,
    phase: phase,
    history: [entry, ..state.history],
    redo_stack: [],
  )
}

/// Apply a single jump segment during MidJump phase
pub fn apply_jump_segment(
  state: GameState,
  seg: move.JumpSegment,
) -> GameState {
  let new_board =
    state.board
    |> board.move_piece(seg.from, seg.to)
    |> board.remove(seg.over)

  // Check if more jumps are available from the landing position
  let continuation_jumps =
    move.immediate_jumps(new_board, seg.to, state.current_player)

  case continuation_jumps {
    [] -> {
      // No more jumps, finalize turn
      let next_player = player.opponent(state.current_player)
      let next_moves = move.generate_all_moves(new_board, next_player)
      let phase = case next_moves {
        [] -> GameOver(Ok(state.current_player))
        _ -> Playing
      }
      GameState(
        ..state,
        board: new_board,
        current_player: next_player,
        phase: phase,
        redo_stack: [],
      )
    }
    _ -> {
      // More jumps available, stay in MidJump
      GameState(
        ..state,
        board: new_board,
        phase: MidJump(seg.to),
        redo_stack: [],
      )
    }
  }
}

/// Start a multi-jump: apply the first segment, save history entry
pub fn begin_jump(state: GameState, seg: move.JumpSegment) -> GameState {
  let entry = HistoryEntry(state.board, state.current_player, state.phase)
  let new_board =
    state.board
    |> board.move_piece(seg.from, seg.to)
    |> board.remove(seg.over)

  let continuation_jumps =
    move.immediate_jumps(new_board, seg.to, state.current_player)

  case continuation_jumps {
    [] -> {
      let next_player = player.opponent(state.current_player)
      let next_moves = move.generate_all_moves(new_board, next_player)
      let phase = case next_moves {
        [] -> GameOver(Ok(state.current_player))
        _ -> Playing
      }
      GameState(
        board: new_board,
        current_player: next_player,
        phase: phase,
        history: [entry, ..state.history],
        redo_stack: [],
      )
    }
    _ ->
      GameState(
        board: new_board,
        current_player: state.current_player,
        phase: MidJump(seg.to),
        history: [entry, ..state.history],
        redo_stack: [],
      )
  }
}

/// Undo the last move
pub fn undo(state: GameState) -> GameState {
  case state.history {
    [] -> state
    [entry, ..rest] -> {
      let redo_entry =
        HistoryEntry(state.board, state.current_player, state.phase)
      GameState(
        board: entry.board,
        current_player: entry.player,
        phase: entry.phase,
        history: rest,
        redo_stack: [redo_entry, ..state.redo_stack],
      )
    }
  }
}

/// Redo a previously undone move
pub fn redo(state: GameState) -> GameState {
  case state.redo_stack {
    [] -> state
    [entry, ..rest] -> {
      let history_entry =
        HistoryEntry(state.board, state.current_player, state.phase)
      GameState(
        board: entry.board,
        current_player: entry.player,
        phase: entry.phase,
        history: [history_entry, ..state.history],
        redo_stack: rest,
      )
    }
  }
}

/// Resign: current player loses
pub fn resign(state: GameState) -> GameState {
  GameState(..state, phase: GameOver(Ok(player.opponent(state.current_player))))
}

/// Evaluate the board from Light's perspective (positive = good for Light)
pub fn evaluate(board: Board) -> Float {
  let light_count = board.count_pieces(board, Light)
  let dark_count = board.count_pieces(board, Dark)
  let material = int.to_float(light_count - dark_count) *. 10.0

  let light_moves =
    list.length(move.generate_all_moves(board, Light)) |> int.to_float
  let dark_moves =
    list.length(move.generate_all_moves(board, Dark)) |> int.to_float
  let mobility = { light_moves -. dark_moves } *. 1.0

  // Positional bonus: reward advancement
  let positional =
    dict.fold(board, 0.0, fn(acc, pos, piece) {
      let Position(row, _col) = pos
      case piece.owner {
        Light -> acc +. int.to_float(4 - row) *. 0.5
        Dark -> acc -. int.to_float(row) *. 0.5
      }
    })

  // Terminal state bonuses
  let terminal = case light_count, dark_count {
    0, _ -> -1000.0
    _, 0 -> 1000.0
    _, _ ->
      case
        list.length(move.generate_all_moves(board, Light)),
        list.length(move.generate_all_moves(board, Dark))
      {
        0, _ -> -1000.0
        _, 0 -> 1000.0
        _, _ -> 0.0
      }
  }

  material +. mobility +. positional +. terminal
}

/// Evaluate from a specific player's perspective
pub fn evaluate_for(board: Board, player: Player) -> Float {
  let score = evaluate(board)
  case player {
    Light -> score
    Dark -> float.negate(score)
  }
}
