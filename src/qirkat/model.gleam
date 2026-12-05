import gleam/list
import lustre/effect.{type Effect}
import qirkat/ai
import qirkat/board
import qirkat/ffi
import qirkat/game.{
  type GameState, ChooseSide, GameOver, GameState, MidJump, Playing, Setup,
}
import qirkat/move
import qirkat/player.{type Player, Dark, Light}
import qirkat/position.{type Position}

pub type PlayerMode {
  Human
  Computer
}

pub type Model {
  Model(
    game: GameState,
    selected: Result(Position, Nil),
    num_players: Int,
    light_mode: PlayerMode,
    dark_mode: PlayerMode,
    ai_strength: Int,
    show_moves: Bool,
    allow_takebacks: Bool,
    light_wins: Int,
    dark_wins: Int,
    draws: Int,
    /// Counts the changes to `game`. A scheduled computer move carries the
    /// revision it was scheduled at, and is dropped if the game has changed since.
    revision: Int,
  )
}

pub type Msg {
  SetPlayers(Int)
  PickSide(Player)
  BoardClick(Position)
  Undo
  Redo
  Resign
  Quit
  AiMove(Int)
  SetAiStrength(Int)
  ToggleShowMoves
  ToggleTakebacks
}

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  #(
    Model(
      game: GameState(
        board: board.initial_board(),
        current_player: Light,
        phase: Setup,
        history: [],
        redo_stack: [],
      ),
      selected: Error(Nil),
      num_players: 1,
      light_mode: Human,
      dark_mode: Computer,
      ai_strength: 3,
      show_moves: True,
      allow_takebacks: True,
      light_wins: 0,
      dark_wins: 0,
      draws: 0,
      revision: 0,
    ),
    effect.none(),
  )
}

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    SetPlayers(n) -> handle_set_players(model, n)
    PickSide(player) -> handle_pick_side(model, player)
    BoardClick(pos) -> handle_board_click(model, pos)
    Undo -> handle_undo(model)
    Redo -> handle_redo(model)
    Resign -> handle_resign(model)
    Quit -> handle_quit(model)
    AiMove(scheduled_at) -> handle_ai_move(model, scheduled_at)
    SetAiStrength(n) -> #(Model(..model, ai_strength: n), effect.none())
    ToggleShowMoves -> #(
      Model(..model, show_moves: !model.show_moves),
      effect.none(),
    )
    ToggleTakebacks -> #(
      Model(..model, allow_takebacks: !model.allow_takebacks),
      effect.none(),
    )
  }
}

fn handle_set_players(model: Model, n: Int) -> #(Model, Effect(Msg)) {
  case n {
    1 -> {
      // Go to ChooseSide phase
      let new_model =
        Model(
          ..set_game(model, GameState(..model.game, phase: ChooseSide)),
          num_players: 1,
        )
      #(new_model, effect.none())
    }
    _ -> {
      let #(light_mode, dark_mode) = case n {
        0 -> #(Computer, Computer)
        _ -> #(Human, Human)
      }
      let new_game = game.new_game()
      let new_model =
        Model(
          ..set_game(model, new_game),
          num_players: n,
          light_mode: light_mode,
          dark_mode: dark_mode,
        )
      let eff = maybe_schedule_ai(new_model)
      #(new_model, eff)
    }
  }
}

fn handle_pick_side(model: Model, player: Player) -> #(Model, Effect(Msg)) {
  let #(light_mode, dark_mode) = case player {
    Light -> #(Human, Computer)
    Dark -> #(Computer, Human)
  }
  let new_game = game.new_game()
  let new_model =
    Model(
      ..set_game(model, new_game),
      num_players: 1,
      light_mode: light_mode,
      dark_mode: dark_mode,
    )
  let eff = maybe_schedule_ai(new_model)
  #(new_model, eff)
}

fn handle_board_click(model: Model, pos: Position) -> #(Model, Effect(Msg)) {
  case model.game.phase {
    Playing -> handle_playing_click(model, pos)
    MidJump(jump_pos) -> handle_midjump_click(model, jump_pos, pos)
    _ -> #(model, effect.none())
  }
}

fn handle_playing_click(model: Model, pos: Position) -> #(Model, Effect(Msg)) {
  case is_human_turn(model) {
    False -> #(model, effect.none())
    True -> {
      let current = model.game.current_player
      case board.is_occupied_by(model.game.board, pos, current) {
        True -> #(Model(..model, selected: Ok(pos)), effect.none())
        False -> {
          case model.selected {
            Error(_) -> #(model, effect.none())
            Ok(sel_pos) -> try_move(model, sel_pos, pos)
          }
        }
      }
    }
  }
}

fn try_move(
  model: Model,
  from: Position,
  to: Position,
) -> #(Model, Effect(Msg)) {
  let all_moves =
    move.generate_all_moves(model.game.board, model.game.current_player)
  let moves_from = list.filter(all_moves, fn(m) { move.move_from(m) == from })

  let matching =
    list.find(moves_from, fn(m) {
      case m {
        move.Step(_, dest) -> dest == to
        move.Jump(segments) ->
          case segments {
            [first, ..] -> first.to == to
            [] -> False
          }
      }
    })

  case matching {
    Error(_) -> #(Model(..model, selected: Error(Nil)), effect.none())
    Ok(m) -> {
      case m {
        move.Step(_, _) -> {
          let new_game = game.apply_move(model.game, m)
          let new_model = set_game(model, new_game)
          let new_model2 = check_game_over_scores(new_model)
          let eff = maybe_schedule_ai(new_model2)
          #(new_model2, eff)
        }
        move.Jump(segments) -> {
          case segments {
            [first_seg] -> {
              let new_game = game.begin_jump(model.game, first_seg)
              let new_model = set_game(model, new_game)
              let new_model2 = check_game_over_scores(new_model)
              let eff = maybe_schedule_ai(new_model2)
              #(new_model2, eff)
            }
            [first_seg, ..] -> {
              let new_game = game.begin_jump(model.game, first_seg)
              let new_model = set_game(model, new_game)
              #(new_model, effect.none())
            }
            [] -> #(model, effect.none())
          }
        }
      }
    }
  }
}

fn handle_midjump_click(
  model: Model,
  jump_pos: Position,
  click_pos: Position,
) -> #(Model, Effect(Msg)) {
  case is_human_turn(model) {
    False -> #(model, effect.none())
    True -> {
      let jumps =
        move.immediate_jumps(
          model.game.board,
          jump_pos,
          model.game.current_player,
        )
      let matching = list.find(jumps, fn(seg) { seg.to == click_pos })

      case matching {
        Error(_) -> #(model, effect.none())
        Ok(seg) -> {
          let new_game = game.apply_jump_segment(model.game, seg)
          let new_model = set_game(model, new_game)
          let new_model2 = check_game_over_scores(new_model)
          let eff = maybe_schedule_ai(new_model2)
          #(new_model2, eff)
        }
      }
    }
  }
}

/// The computer plays only on its own turn, and only if the game is still as
/// it was when the move was scheduled.
fn handle_ai_move(model: Model, scheduled_at: Int) -> #(Model, Effect(Msg)) {
  case scheduled_at == model.revision && is_computer_turn(model) {
    True -> play_ai_move(model)
    False -> #(model, effect.none())
  }
}

fn play_ai_move(model: Model) -> #(Model, Effect(Msg)) {
  case model.game.phase {
    Playing -> {
      case
        ai.choose_move(
          model.game.board,
          model.game.current_player,
          model.ai_strength,
        )
      {
        Ok(m) -> {
          let new_game = game.apply_move(model.game, m)
          let new_model = set_game(model, new_game)
          let new_model2 = check_game_over_scores(new_model)
          let eff = maybe_schedule_ai(new_model2)
          #(new_model2, eff)
        }
        Error(_) -> #(model, effect.none())
      }
    }
    MidJump(_pos) -> #(model, effect.none())
    _ -> #(model, effect.none())
  }
}

fn handle_undo(model: Model) -> #(Model, Effect(Msg)) {
  case model.allow_takebacks {
    False -> #(model, effect.none())
    True -> {
      let new_game = game.undo(model.game)
      #(set_game(model, new_game), effect.none())
    }
  }
}

fn handle_redo(model: Model) -> #(Model, Effect(Msg)) {
  case model.allow_takebacks {
    False -> #(model, effect.none())
    True -> {
      let new_game = game.redo(model.game)
      let new_model = set_game(model, new_game)
      let eff = maybe_schedule_ai(new_model)
      #(new_model, eff)
    }
  }
}

fn handle_resign(model: Model) -> #(Model, Effect(Msg)) {
  let new_game = game.resign(model.game)
  let new_model = set_game(model, new_game)
  let new_model2 = check_game_over_scores(new_model)
  #(new_model2, effect.none())
}

fn handle_quit(model: Model) -> #(Model, Effect(Msg)) {
  #(
    set_game(
      model,
      GameState(
        board: board.initial_board(),
        current_player: Light,
        phase: Setup,
        history: [],
        redo_stack: [],
      ),
    ),
    effect.none(),
  )
}

/// Put a new game state in the model. If it differs from the old one, a
/// computer move that is already scheduled becomes stale.
fn set_game(model: Model, new_game: GameState) -> Model {
  let revision = case new_game == model.game {
    True -> model.revision
    False -> model.revision + 1
  }
  Model(..model, game: new_game, selected: Error(Nil), revision: revision)
}

fn is_human_turn(model: Model) -> Bool {
  case model.game.current_player {
    Light -> model.light_mode == Human
    Dark -> model.dark_mode == Human
  }
}

fn is_computer_turn(model: Model) -> Bool {
  !is_human_turn(model)
}

fn maybe_schedule_ai(model: Model) -> Effect(Msg) {
  case model.game.phase {
    Playing | MidJump(_) ->
      case is_computer_turn(model) {
        True -> ffi.after(500, AiMove(model.revision))
        False -> effect.none()
      }
    _ -> effect.none()
  }
}

fn check_game_over_scores(model: Model) -> Model {
  case model.game.phase {
    GameOver(Ok(Light)) -> Model(..model, light_wins: model.light_wins + 1)
    GameOver(Ok(Dark)) -> Model(..model, dark_wins: model.dark_wins + 1)
    GameOver(Error(_)) -> Model(..model, draws: model.draws + 1)
    _ -> model
  }
}
