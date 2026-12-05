import gleam/list
import gleam/set.{type Set}
import qirkat/board.{type Board, Piece}
import qirkat/player.{type Player}
import qirkat/position.{type Position, Position}

pub type Move {
  Step(from: Position, to: Position)
  Jump(segments: List(JumpSegment))
}

pub type JumpSegment {
  JumpSegment(from: Position, over: Position, to: Position)
}

/// Check if a step direction is forward or sideways (not backward)
fn is_forward_or_sideways(
  from: Position,
  to: Position,
  player: Player,
) -> Bool {
  let dr = to.row - from.row
  let forward = player.forward_direction(player)
  // Forward: dr matches forward direction
  // Sideways: dr == 0
  // Backward: dr is opposite of forward
  dr == forward || dr == 0
}

/// Generate all step moves for a player: forward or sideways to an empty
/// adjacent point, but not straight back to the point the piece last stepped
/// from.
fn generate_steps_for_piece(
  board: Board,
  pos: Position,
  player: Player,
) -> List(Move) {
  let barred = board.stepped_from(board, pos)
  position.neighbors(pos)
  |> list.filter_map(fn(neighbor) {
    case
      board.is_empty(board, neighbor)
      && is_forward_or_sideways(pos, neighbor, player)
      && barred != Ok(neighbor)
    {
      True -> Ok(Step(pos, neighbor))
      False -> Error(Nil)
    }
  })
}

/// Generate all single-jump moves from a position (any direction)
fn single_jumps_from(
  board: Board,
  pos: Position,
  player: Player,
  already_captured: Set(Position),
) -> List(JumpSegment) {
  position.neighbors(pos)
  |> list.filter_map(fn(neighbor) {
    case
      board.is_occupied_by(board, neighbor, player.opponent(player))
      && !set.contains(already_captured, neighbor)
    {
      True ->
        case position.jump_landing(pos, neighbor) {
          Ok(landing) ->
            case board.is_empty(board, landing) || landing == pos {
              True -> Ok(JumpSegment(pos, neighbor, landing))
              False -> Error(Nil)
            }
          Error(_) -> Error(Nil)
        }
      False -> Error(Nil)
    }
  })
}

/// DFS to find all maximal jump chains from a position
fn find_jump_chains(
  board: Board,
  pos: Position,
  player: Player,
  captured: Set(Position),
  chain_so_far: List(JumpSegment),
) -> List(List(JumpSegment)) {
  let jumps = single_jumps_from(board, pos, player, captured)
  case jumps {
    [] ->
      // No more jumps - return current chain if non-empty
      case chain_so_far {
        [] -> []
        _ -> [list.reverse(chain_so_far)]
      }
    _ ->
      list.flat_map(jumps, fn(seg) {
        let new_captured = set.insert(captured, seg.over)
        let new_board =
          board
          |> board.remove(seg.from)
          |> board.remove(seg.over)
          |> board.set(seg.to, Piece(player))
        find_jump_chains(new_board, seg.to, player, new_captured, [
          seg,
          ..chain_so_far
        ])
      })
  }
}

/// Generate all jump moves for a piece
fn generate_jumps_for_piece(
  board: Board,
  pos: Position,
  player: Player,
) -> List(Move) {
  find_jump_chains(board, pos, player, set.new(), [])
  |> list.map(fn(chain) { Jump(chain) })
}

/// Generate all legal moves for a player.
/// If any jumps exist, only jumps are legal (mandatory capture).
pub fn generate_all_moves(board: Board, player: Player) -> List(Move) {
  let positions = board.player_positions(board, player)

  let jumps =
    list.flat_map(positions, fn(pos) {
      generate_jumps_for_piece(board, pos, player)
    })

  case jumps {
    [] ->
      list.flat_map(positions, fn(pos) {
        generate_steps_for_piece(board, pos, player)
      })
    _ -> jumps
  }
}

/// Get immediate single jumps from a position (for MidJump UI).
/// Returns list of single JumpSegments available right now.
pub fn immediate_jumps(
  board: Board,
  pos: Position,
  player: Player,
) -> List(JumpSegment) {
  single_jumps_from(board, pos, player, set.new())
}

/// Apply a complete move to the board, returning the new board
pub fn apply_move(board: Board, m: Move) -> Board {
  case m {
    Step(from, to) -> board.step_piece(board, from, to)
    Jump(segments) -> apply_jump_segments(board, segments)
  }
}

fn apply_jump_segments(board: Board, segments: List(JumpSegment)) -> Board {
  case segments {
    [] -> board
    [seg, ..rest] -> {
      let new_board = board.jump_piece(board, seg.from, seg.over, seg.to)
      apply_jump_segments(new_board, rest)
    }
  }
}

/// Get the starting position of a move
pub fn move_from(m: Move) -> Position {
  case m {
    Step(from, _) -> from
    Jump(segments) ->
      case segments {
        [first, ..] -> first.from
        [] -> Position(-1, -1)
      }
  }
}

/// Get the ending position of a move
pub fn move_to(m: Move) -> Position {
  case m {
    Step(_, to) -> to
    Jump(segments) ->
      case list.last(segments) {
        Ok(last) -> last.to
        Error(_) -> Position(-1, -1)
      }
  }
}

/// Check if only jumps are available (mandatory capture is active)
pub fn has_jumps(board: Board, player: Player) -> Bool {
  let positions = board.player_positions(board, player)
  list.any(positions, fn(pos) {
    case generate_jumps_for_piece(board, pos, player) {
      [] -> False
      _ -> True
    }
  })
}
