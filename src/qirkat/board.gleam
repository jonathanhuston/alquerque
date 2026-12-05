import gleam/dict.{type Dict}
import gleam/list
import qirkat/player.{type Player, Dark, Light}
import qirkat/position.{type Position, Position}

pub type Piece {
  Piece(owner: Player)
}

pub type Board =
  Dict(Position, Piece)

pub fn empty() -> Board {
  dict.new()
}

pub fn initial_board() -> Board {
  let dark_positions =
    list.flat_map([0, 1], fn(r) {
      list.map([0, 1, 2, 3, 4], fn(c) { Position(r, c) })
    })
    |> list.append([Position(2, 0), Position(2, 1)])

  let light_positions =
    [Position(2, 3), Position(2, 4)]
    |> list.append(
      list.flat_map([3, 4], fn(r) {
        list.map([0, 1, 2, 3, 4], fn(c) { Position(r, c) })
      }),
    )

  let board =
    list.fold(dark_positions, empty(), fn(b, pos) {
      dict.insert(b, pos, Piece(Dark))
    })

  list.fold(light_positions, board, fn(b, pos) {
    dict.insert(b, pos, Piece(Light))
  })
}

pub fn get(board: Board, pos: Position) -> Result(Piece, Nil) {
  dict.get(board, pos)
}

pub fn is_empty(board: Board, pos: Position) -> Bool {
  case dict.get(board, pos) {
    Ok(_) -> False
    Error(_) -> True
  }
}

pub fn is_occupied_by(board: Board, pos: Position, player: Player) -> Bool {
  case dict.get(board, pos) {
    Ok(Piece(owner)) -> owner == player
    Error(_) -> False
  }
}

pub fn set(board: Board, pos: Position, piece: Piece) -> Board {
  dict.insert(board, pos, piece)
}

pub fn remove(board: Board, pos: Position) -> Board {
  dict.delete(board, pos)
}

pub fn move_piece(board: Board, from: Position, to: Position) -> Board {
  case dict.get(board, from) {
    Ok(piece) -> board |> remove(from) |> set(to, piece)
    Error(_) -> board
  }
}

pub fn count_pieces(board: Board, player: Player) -> Int {
  dict.fold(board, 0, fn(acc, _pos, piece) {
    case piece.owner == player {
      True -> acc + 1
      False -> acc
    }
  })
}

pub fn player_positions(board: Board, player: Player) -> List(Position) {
  dict.fold(board, [], fn(acc, pos, piece) {
    case piece.owner == player {
      True -> [pos, ..acc]
      False -> acc
    }
  })
}
