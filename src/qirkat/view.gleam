import gleam/list
import lustre/attribute.{attribute}
import lustre/element.{type Element}
import lustre/element/html
import qirkat/board
import qirkat/game.{ChooseSide, GameOver, MidJump, Playing, Setup}
import qirkat/model.{
  type Model, type Msg, BoardClick, PickSide, Quit, Redo, Resign,
  SetAiStrength, SetPlayers, ToggleShowMoves, ToggleTakebacks, Undo,
}
import qirkat/move
import qirkat/player.{Dark, Light}
import qirkat/position.{type Position}
import qirkat/view/board_view
import qirkat/view/controls_view.{Scores}

pub fn view(model: Model) -> Element(Msg) {
  html.div(
    [
      attribute(
        "style",
        "background: #000; min-height: 100vh; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; padding: 16px 0;",
      ),
    ],
    [
      html.style([], "html, body { margin: 0; padding: 0; background: #000; }"),
      controls_view.render_score_bar(Scores(
        model.light_wins,
        model.dark_wins,
        model.draws,
      )),
      render_phase(model),
    ],
  )
}

fn render_phase(model: Model) -> Element(Msg) {
  case model.game.phase {
    Setup ->
      html.div([], [
        board_view.render_board(board.empty(), Error(Nil), [], BoardClick),
        controls_view.render_setup_controls(
          SetPlayers(0),
          SetPlayers(1),
          SetPlayers(2),
          Quit,
        ),
        controls_view.render_settings(
          model.ai_strength,
          model.show_moves,
          model.allow_takebacks,
          SetAiStrength,
          ToggleShowMoves,
          ToggleTakebacks,
        ),
      ])

    ChooseSide ->
      html.div([], [
        board_view.render_board(board.empty(), Error(Nil), [], BoardClick),
        controls_view.render_choose_side(PickSide(Light), PickSide(Dark)),
      ])

    Playing -> render_playing(model)

    MidJump(pos) -> {
      let jumps =
        move.immediate_jumps(model.game.board, pos, model.game.current_player)
      let destinations = list.map(jumps, fn(j) { j.to })
      html.div([], [
        render_board_with_midjump(model, pos, destinations),
        controls_view.render_playing_controls(
          Undo,
          Resign,
          Quit,
          Redo,
          can_undo(model),
          can_redo(model),
          model.allow_takebacks,
        ),
        controls_view.render_turn_indicator(model.game.current_player),
      ])
    }

    GameOver(winner) ->
      html.div([], [
        board_view.render_board(
          model.game.board,
          Error(Nil),
          [],
          BoardClick,
        ),
        controls_view.render_setup_controls(
          SetPlayers(0),
          SetPlayers(1),
          SetPlayers(2),
          Quit,
        ),
        controls_view.render_game_over_message(winner),
      ])
  }
}

fn render_playing(model: Model) -> Element(Msg) {
  let valid_moves = case model.show_moves {
    True ->
      move.generate_all_moves(model.game.board, model.game.current_player)
    False -> []
  }

  html.div([], [
    board_view.render_board(
      model.game.board,
      model.selected,
      valid_moves,
      BoardClick,
    ),
    controls_view.render_playing_controls(
      Undo,
      Resign,
      Quit,
      Redo,
      can_undo(model),
      can_redo(model),
      model.allow_takebacks,
    ),
    controls_view.render_turn_indicator(model.game.current_player),
  ])
}

fn render_board_with_midjump(
  model: Model,
  pos: Position,
  destinations: List(Position),
) -> Element(Msg) {
  let midjump_moves =
    list.map(destinations, fn(d) { move.Step(pos, d) })
  board_view.render_board(
    model.game.board,
    Ok(pos),
    midjump_moves,
    BoardClick,
  )
}

fn can_undo(model: Model) -> Bool {
  case model.game.history {
    [] -> False
    _ -> True
  }
}

fn can_redo(model: Model) -> Bool {
  case model.game.redo_stack {
    [] -> False
    _ -> True
  }
}
