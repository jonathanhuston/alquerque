import gleam/float
import qirkat/board.{type Board}
import qirkat/game
import qirkat/move.{type Move}
import qirkat/player.{type Player}

const neg_infinity = -100_000.0

const pos_infinity = 100_000.0

/// Choose the best move for a player at the given depth
pub fn choose_move(
  board: Board,
  player: Player,
  depth: Int,
) -> Result(Move, Nil) {
  let moves = move.generate_all_moves(board, player)
  case moves {
    [] -> Error(Nil)
    [first, ..] ->
      case depth {
        0 -> Ok(first)
        _ -> {
          let result =
            find_best_move(
              board,
              player,
              moves,
              depth,
              neg_infinity,
              Error(Nil),
            )
          case result {
            Ok(m) -> Ok(m)
            Error(_) -> Ok(first)
          }
        }
      }
  }
}

fn find_best_move(
  board: Board,
  player: Player,
  moves: List(Move),
  depth: Int,
  best_score: Float,
  best_move: Result(Move, Nil),
) -> Result(Move, Nil) {
  case moves {
    [] -> best_move
    [m, ..rest] -> {
      let new_board = move.apply_move(board, m)
      let score =
        float.negate(alphabeta(
          new_board,
          player.opponent(player),
          depth - 1,
          float.negate(pos_infinity),
          float.negate(best_score),
        ))
      case score >. best_score {
        True -> find_best_move(board, player, rest, depth, score, Ok(m))
        False ->
          find_best_move(board, player, rest, depth, best_score, best_move)
      }
    }
  }
}

/// Alpha-beta pruning minimax
fn alphabeta(
  board: Board,
  player: Player,
  depth: Int,
  alpha: Float,
  beta: Float,
) -> Float {
  case depth <= 0 {
    True -> game.evaluate_for(board, player)
    False -> {
      let moves = move.generate_all_moves(board, player)
      case moves {
        [] ->
          // The side to move cannot move: it has lost, unless the other
          // side cannot move either, which is a draw
          case game.result_when_stuck(board, player) {
            Ok(_) -> neg_infinity +. 1.0
            Error(_) -> 0.0
          }
        _ -> alphabeta_loop(board, player, moves, depth, alpha, beta)
      }
    }
  }
}

fn alphabeta_loop(
  board: Board,
  player: Player,
  moves: List(Move),
  depth: Int,
  alpha: Float,
  beta: Float,
) -> Float {
  case moves {
    [] -> alpha
    [m, ..rest] -> {
      let new_board = move.apply_move(board, m)
      let score =
        float.negate(alphabeta(
          new_board,
          player.opponent(player),
          depth - 1,
          float.negate(beta),
          float.negate(alpha),
        ))
      let new_alpha = float.max(alpha, score)
      case new_alpha >=. beta {
        True -> new_alpha
        False -> alphabeta_loop(board, player, rest, depth, new_alpha, beta)
      }
    }
  }
}
