//// Tests for `qirkat/model`: when a scheduled computer move may be played.
////
//// The computer's move is scheduled half a second ahead as `AiMove(revision)`.
//// These tests stand in for the timer by sending that message themselves,
//// with the revision the model had when the move was scheduled.

import gleam/list
import qirkat/game
import qirkat/model.{
  type Model, type Msg, AiMove, BoardClick, PickSide, Quit, Redo, SetAiStrength,
  SetPlayers, Undo,
}
import qirkat/move
import qirkat/player.{Dark, Light}

fn play(from: Model, msgs: List(Msg)) -> Model {
  list.fold(msgs, from, fn(m, msg) { model.update(m, msg).0 })
}

/// A fresh app with the weakest search, so the tests run quickly.
fn start(msgs: List(Msg)) -> Model {
  let #(m, _) = model.init(Nil)
  play(m, [SetAiStrength(1), ..msgs])
}

/// The side to move makes its first legal move by clicking, as a person would.
fn human_move(m: Model) -> Model {
  let assert [first, ..] =
    move.generate_all_moves(m.game.board, m.game.current_player)
  let landings = case first {
    move.Step(_, to) -> [to]
    move.Jump(segments) -> list.map(segments, fn(seg) { seg.to })
  }
  play(m, [BoardClick(move.move_from(first)), ..list.map(landings, BoardClick)])
}

// --- The ordinary case still works ---

pub fn computer_replies_to_human_move_test() {
  let m = start([SetPlayers(1), PickSide(Light)])
  let moved = human_move(m)
  assert moved.game.current_player == Dark

  let replied = play(moved, [AiMove(moved.revision)])
  assert replied.game.current_player == Light
  assert replied.game.board != moved.game.board
  assert list.length(replied.game.history) == 2
}

pub fn computer_moves_first_when_human_is_dark_test() {
  let m = start([SetPlayers(1), PickSide(Dark)])
  assert m.game.current_player == Light

  let opened = play(m, [AiMove(m.revision)])
  assert opened.game.current_player == Dark
  assert list.length(opened.game.history) == 1
}

pub fn computer_plays_itself_test() {
  let m = start([SetPlayers(0)])
  let one = play(m, [AiMove(m.revision)])
  let two = play(one, [AiMove(one.revision)])
  assert list.length(two.game.history) == 2
  assert two.game.current_player == Light
}

// --- The computer never moves for a human ---

pub fn ai_move_on_human_turn_is_ignored_test() {
  let m = start([SetPlayers(1), PickSide(Light)])
  assert play(m, [AiMove(m.revision)]) == m
}

pub fn ai_move_in_two_player_game_is_ignored_test() {
  let m = start([SetPlayers(2)])
  assert play(m, [AiMove(m.revision)]) == m

  let moved = human_move(m)
  assert play(moved, [AiMove(moved.revision)]) == moved
  assert play(moved, [AiMove(m.revision)]) == moved
}

// --- A move scheduled before the game changed is dropped ---

pub fn undo_drops_the_scheduled_move_test() {
  let m = start([SetPlayers(1), PickSide(Light)])
  let moved = human_move(m)
  let undone = play(moved, [Undo])
  assert undone.game.board == m.game.board
  assert undone.game.current_player == Light

  assert play(undone, [AiMove(moved.revision)]) == undone
}

pub fn undo_to_computer_turn_drops_the_scheduled_move_test() {
  // Human, computer, human; then two quick undos land on the computer's turn
  // with the reply to the second human move still on its way.
  let m = start([SetPlayers(1), PickSide(Light)])
  let moved = human_move(m)
  let replied = play(moved, [AiMove(moved.revision)])
  let moved_again = human_move(replied)
  assert moved_again.game.current_player == Dark

  let undone = play(moved_again, [Undo, Undo])
  assert undone.game.board == moved.game.board
  assert undone.game.current_player == Dark

  assert play(undone, [AiMove(moved_again.revision)]) == undone
}

pub fn undo_then_redo_plays_only_the_new_move_test() {
  let m = start([SetPlayers(1), PickSide(Light)])
  let moved = human_move(m)
  let redone = play(moved, [Undo, Redo])
  assert redone.game.board == moved.game.board

  // The move scheduled before the undo is stale ...
  assert play(redone, [AiMove(moved.revision)]) == redone
  // ... and the one Redo scheduled is played.
  let replied = play(redone, [AiMove(redone.revision)])
  assert replied.game.current_player == Light
  assert replied.game.board != redone.game.board
}

pub fn quit_and_two_player_game_drops_the_scheduled_move_test() {
  let m = start([SetPlayers(1), PickSide(Dark)])
  let two_player = play(m, [Quit, SetPlayers(2)])
  assert two_player.game.phase == game.Playing

  assert play(two_player, [AiMove(m.revision)]) == two_player
}

pub fn quit_and_new_game_drops_the_scheduled_move_test() {
  // The new game is also the computer's to open, so only the revision can
  // tell the old move from the new one.
  let m = start([SetPlayers(1), PickSide(Dark)])
  let again = play(m, [Quit, SetPlayers(1), PickSide(Dark)])
  assert again.game == m.game

  assert play(again, [AiMove(m.revision)]) == again

  let opened = play(again, [AiMove(again.revision)])
  assert list.length(opened.game.history) == 1
}

pub fn a_scheduled_move_is_played_once_test() {
  let m = start([SetPlayers(0)])
  let one = play(m, [AiMove(m.revision)])
  assert play(one, [AiMove(m.revision)]) == one
}

// --- Nothing happened, so the scheduled move stands ---

pub fn undo_with_nothing_to_undo_keeps_the_scheduled_move_test() {
  let m = start([SetPlayers(1), PickSide(Dark)])
  let same = play(m, [Undo])
  assert same.game == m.game

  let opened = play(same, [AiMove(m.revision)])
  assert list.length(opened.game.history) == 1
}
