pub type Player {
  Light
  Dark
}

pub fn opponent(player: Player) -> Player {
  case player {
    Light -> Dark
    Dark -> Light
  }
}

/// Forward direction: Light moves toward row 0 (up), Dark moves toward row 4 (down)
pub fn forward_direction(player: Player) -> Int {
  case player {
    Light -> -1
    Dark -> 1
  }
}
