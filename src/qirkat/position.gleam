import gleam/list

pub type Position {
  Position(row: Int, col: Int)
}

pub fn is_valid(pos: Position) -> Bool {
  pos.row >= 0 && pos.row <= 4 && pos.col >= 0 && pos.col <= 4
}

/// Whether diagonal lines meet at this point. On the alquerque board they do
/// at every other point: the corners, the centre and the rest where row +
/// column is even. The other points have straight lines only.
pub fn has_diagonals(pos: Position) -> Bool {
  { pos.row + pos.col } % 2 == 0
}

/// The points joined to this one by a line of the board: those beside, above
/// and below it, and the diagonal ones too where diagonals meet (see
/// `has_diagonals`).
pub fn neighbors(pos: Position) -> List(Position) {
  let straight = [#(-1, 0), #(0, -1), #(0, 1), #(1, 0)]
  let diagonal = [#(-1, -1), #(-1, 1), #(1, -1), #(1, 1)]
  let deltas = case has_diagonals(pos) {
    True -> list.append(straight, diagonal)
    False -> straight
  }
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
