import gleam/list

pub type Position {
  Position(row: Int, col: Int)
}

pub fn is_valid(pos: Position) -> Bool {
  pos.row >= 0 && pos.row <= 4 && pos.col >= 0 && pos.col <= 4
}

/// All 8-way neighbors (king's move) that are within bounds
pub fn neighbors(pos: Position) -> List(Position) {
  let deltas = [
    #(-1, -1),
    #(-1, 0),
    #(-1, 1),
    #(0, -1),
    #(0, 1),
    #(1, -1),
    #(1, 0),
    #(1, 1),
  ]
  list.filter_map(deltas, fn(d) {
    let candidate = Position(pos.row + d.0, pos.col + d.1)
    case is_valid(candidate) {
      True -> Ok(candidate)
      False -> Error(Nil)
    }
  })
}

/// Given a position and a neighbor, compute the landing position for a jump
/// (two steps in the same direction). Returns Ok if in bounds, Error otherwise.
pub fn jump_landing(from: Position, over: Position) -> Result(Position, Nil) {
  let dr = over.row - from.row
  let dc = over.col - from.col
  let landing = Position(over.row + dr, over.col + dc)
  case is_valid(landing) {
    True -> Ok(landing)
    False -> Error(Nil)
  }
}

/// All 25 board positions
pub fn all_positions() -> List(Position) {
  list.flat_map([0, 1, 2, 3, 4], fn(r) {
    list.map([0, 1, 2, 3, 4], fn(c) { Position(r, c) })
  })
}
