import lustre/effect.{type Effect}

@external(javascript, "../qirkat_ffi.mjs", "set_timeout")
fn do_set_timeout(delay_ms: Int, callback: fn() -> Nil) -> Nil

pub fn after(delay_ms: Int, msg: msg) -> Effect(msg) {
  effect.from(fn(dispatch) {
    do_set_timeout(delay_ms, fn() { dispatch(msg) })
  })
}
