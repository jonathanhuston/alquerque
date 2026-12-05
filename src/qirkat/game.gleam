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

/// How a game stands when `stuck`, the side to move, cannot move. The other
/// side has won if `stuck` has no pieces left, or if the other side could
/// itself still move; if neither side can move, the game is a draw
/// (`Error(Nil)`).
pub fn result_when_stuck(board: Board, stuck: Player) -> Result(Player, Nil) {
  let other = player.opponent(stuck)
  case board.count_pieces(board, stuck), move.generate_all_moves(board, other) {
    0, _ -> Ok(other)
    _, [] -> Error(Nil)
    _, _ -> Ok(other)
  }
}

/// The phase once `mover` has finished a move: the game goes on if the other
/// side can move, and is over if it cannot.
fn phase_after_move(board: Board, mover: Player) -> Phase {
  let next = player.opponent(mover)
  case move.generate_all_moves(board, next) {
    [] -> GameOver(result_when_stuck(board, next))
    _ -> Playing
  }
}

/// Apply a full move, switch turns, check for game over
pub fn apply_move(state: GameState, m: Move) -> GameState {
  let entry = HistoryEntry(state.board, state.current_player, state.phase)
  let new_board = move.apply_move(state.board, m)
  let next_player = player.opponent(state.current_player)

  let phase = phase_after_move(new_board, state.current_player)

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
  let new_board = board.jump_piece(state.board, seg.from, seg.over, seg.to)

  // Check if more jumps are available from the landing position
  let continuation_jumps =
    move.immediate_jumps(new_board, seg.to, state.current_player)

  case continuation_jumps {
    [] -> {
      // No more jumps, finalize turn
      let next_player = player.opponent(state.current_player)
      let phase = phase_after_move(new_board, state.current_player)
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
  let new_board = board.jump_piece(state.board, seg.from, seg.over, seg.to)

  let continuation_jumps =
    move.immediate_jumps(new_board, seg.to, state.current_player)

  case continuation_jumps {
    [] -> {
      let next_player = player.opponent(state.current_player)
      let phase = phase_after_move(new_board, state.current_player)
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
        // Neither side can move: a draw
        0, 0 -> 0.0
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
