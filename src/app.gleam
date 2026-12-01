//// Animator -- an application for program-generated drawings.

import ascii_ray.{type Cloud, type Maze, type Player, type Props, Player, Props}
import builtins
import data.{Library}
import drawing
import editor
import errors
import gleam/float
import gleam/int
import gleam/list
import gleam/option.{None, Some}
import gleam/result
import gleam/string
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import render
import shape.{type Path}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://sanabhig.github.io/animator/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = False

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url = ""

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = False

const ascii_storage_key = "animator-ascii-map"
const lidar_memory_key = "animator-lidar-memory"

// ── Model ──────────────────────────────────────────────────────────────────────

pub type Model {
  Model(
    source: String,
    code_open: Bool,
    error: String,
    shape_slider: Int,
    speed: Float,
    drawings: List(#(String, String)),
    current: String,
    ascii_mode: Bool,
    ascii_text: String,
    maze: Maze,
    player: Player,
    scan_points: Cloud,
    pulse: Bool,
    /// Lidar spray density 0..100 (maps to ray count).
    scan_density: Int,
    /// True once the player has reached the exit.
    won: Bool,
    /// Wall-clock ms when this run began (0 = not started), and the finish time.
    started_ms: Int,
    run_ms: Int,
    /// Progress 0..1 of the standing top-to-bottom sweep scan.
    sweep: Float,
    /// The hidden key and the weeping angel (both invisible except via scans).
    props: Props,
    /// The blue key has been picked up, which unlocks the exit door.
    has_key: Bool,
    /// The angel has noticed you and hunts whenever you aren't looking at it.
    angel_awake: Bool,
    /// Awake-angel threat: distance in cells, pan (-1 left .. 1 right), and
    /// whether it is behind you. Drives the red edge glow.
    threat: #(Float, Float, Bool),
    /// The angel caught you.
    lost: Bool,
    /// Handheld 3D Dark Deception-style local radar phone (`M` to toggle).
    tablet_open: Bool,
    /// Total purple shards scattered on the current map.
    total_shards: Int,
    /// Cached output of evaluating the left code editor's `draw(shape_slider)`
    /// via the Gleam interpreter; rendered in 3D at every collectible shard.
    shard_glyph: List(Path),
    /// Output of the user's `key` function (empty = default key dots).
    key_glyph: List(Path),
  )
}

pub type Msg {
  SetCode(String)
  ToggleCode
  SetShapeSlider(Int)
  SetSpeed(Float)
  SetScanDensity(Int)
  SelectDrawing(String)
  ResetAnim
  PauseAnim
  PlayAnim
  ToggleAscii
  SetLidar(Bool)
  SetAscii(String)
  Key(String)
  /// Once per frame from the browser while input is active: mouse-look delta,
  /// whether scan is held, walk axis (W/S), strafe axis (A/D, right is
  /// positive), turn axis (arrows or Q/E; -1..1 each), and seconds
  /// since the previous frame, and whether Space (vs. only the mouse) is held.
  InputFrame(
    look_dx: Float,
    scanning: Bool,
    walk: Float,
    strafe: Float,
    turn: Float,
    dt: Float,
    space: Bool,
    sprint: Bool,
  )
  Scan
  ClearPulse
  /// All scan input was released: the next Space press may sweep again.
  StreamEnd
  /// A moment after being caught, start over (only if still caught).
  AutoRestart
}

@external(javascript, "./app_keys_ffi.mjs", "attachKeys")
fn attach_keys(on_key: fn(String) -> Nil) -> Nil

@external(javascript, "./app_keys_ffi.mjs", "attachMouseLook")
fn attach_mouse_look(
  on_frame: fn(Float, Bool, Float, Float, Float, Float, Bool, Bool) -> Nil,
  on_stream_end: fn() -> Nil,
) -> Nil

@external(javascript, "./app_keys_ffi.mjs", "nowMs")
fn now_ms() -> Int

/// Victory jingle; also releases the mouse so the buttons can be clicked.
@external(javascript, "./app_keys_ffi.mjs", "playWin")
fn play_win() -> Nil

/// Low sting when the angel catches you; also releases the mouse.
@external(javascript, "./app_keys_ffi.mjs", "playLose")
fn play_lose() -> Nil

@external(javascript, "./app_keys_ffi.mjs", "setTimeout")
fn set_timeout(callback: fn() -> Nil, ms: Int) -> Nil

/// Distance (cells) to the awake angel, or a large number when there is no
/// threat to hear. Drives the heartbeat that quickens as it closes in.
@external(javascript, "./app_keys_ffi.mjs", "setAngelDistance")
fn set_angel_distance(distance: Float, pan: Float, behind: Bool) -> Nil

/// Background audio mode: "eerie" until the key is picked up, "shepard" once
/// you have the key, and "off" outside active play.
@external(javascript, "./app_keys_ffi.mjs", "setMusicMode")
fn set_music_mode(mode: String) -> Nil

/// Short crystalline chime when picking up a purple shard.
@external(javascript, "./app_keys_ffi.mjs", "playShard")
fn play_shard() -> Nil

@external(javascript, "./app_keys_ffi.mjs", "attachActions")
fn attach_actions(set_lidar: fn(Bool) -> Nil, on_scan: fn() -> Nil) -> Nil

// ── Init ───────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let lib = data.load_library()
  let source = data.current_source(lib)
  let ascii_text = load_ascii_map()
  let maze = ascii_ray.parse_maze(ascii_text)
  let player = ascii_ray.spawn_player(maze)
  // Dots last only for the session: a refresh starts with none. Drop anything
  // an earlier version saved.
  data.storage_set(lidar_memory_key, "")
  let scan_points = ascii_ray.empty_cloud()
  let props = ascii_ray.place_props(ascii_text, maze, player)
  let maze_error = case ascii_ray.validate_maze(maze) {
    Ok(_) -> ""
    Error(msg) -> msg
  }
  let #(shard_glyph, key_glyph) = eval_props(50, source)
  let model =
    Model(
      source:,
      code_open: True,
      error: maze_error,
      shape_slider: 50,
      speed: 1.0,
      drawings: lib.drawings,
      current: lib.current,
      ascii_mode: False,
      ascii_text:,
      maze:,
      player:,
      scan_points:,
      pulse: False,
      scan_density: 55,
      won: False,
      started_ms: 0,
      run_ms: 0,
      sweep: 0.0,
      props:,
      has_key: props.key == None,
      angel_awake: False,
      threat: #(999.0, 0.0, False),
      lost: False,
      tablet_open: False,
      total_shards: list.length(props.shards),
      shard_glyph:,
      key_glyph:,
    )
  #(
    model,
    effect.batch([
      editor.mount(source, SetCode),
      effect.from(fn(dispatch) { dispatch(SetCode(source)) }),
      effect.from(fn(_) { render.set_speed(1.0) }),
      effect.from(fn(dispatch) { attach_keys(fn(k) { dispatch(Key(k)) }) }),
      effect.from(fn(dispatch) {
        attach_mouse_look(
          fn(dx, scanning, walk, strafe, turn, dt, space, sprint) {
            dispatch(InputFrame(dx, scanning, walk, strafe, turn, dt, space, sprint))
          },
          fn() { dispatch(StreamEnd) },
        )
      }),
      effect.from(fn(dispatch) {
        attach_actions(
          fn(on) { dispatch(SetLidar(on)) },
          fn() { dispatch(Scan) },
        )
      }),
    ]),
  )
}

fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      |> result.map_error(errors.error_message)
  }
}

fn persist(model: Model) -> Nil {
  data.save_library(Library(model.drawings, model.current))
}

fn persist_ascii(text: String) -> Nil {
  data.storage_set(ascii_storage_key, text)
}

fn load_ascii_map() -> String {
  case data.storage_get(ascii_storage_key) {
    Ok(text) if text != "" -> {
      // Drop known-broken defaults; require E on the outer edge.
      let candidate = case
        string.contains(text, "|_|_|_|_|_|_|_|_|_|")
        || ascii_ray.is_old_default(text)
      {
        True -> ascii_ray.default_ascii
        False -> text
      }
      let maze = ascii_ray.parse_maze(candidate)
      case ascii_ray.validate_maze(maze) {
        Ok(_) -> candidate
        Error(_) -> {
          persist_ascii(ascii_ray.default_ascii)
          ascii_ray.default_ascii
        }
      }
    }
    _ -> ascii_ray.default_ascii
  }
}

fn animate(paths: List(Path), reset: Bool) -> Effect(Msg) {
  effect.from(fn(_) {
    case reset {
      True -> render.reset_clock()
      False -> Nil
    }
    render.set_drawing(render.render_paths(paths))
  })
}

fn clear_drawing() -> Effect(Msg) {
  effect.from(fn(_) {
    render.reset_clock()
    render.set_drawing([])
  })
}

fn door_unlocked(model: Model) -> Bool {
  model.has_key && model.props.shards == []
}

fn maze_frame(model: Model, reset: Bool) -> #(Model, Effect(Msg)) {
  let paths =
    ascii_ray.render_frame(
      model.maze,
      model.player,
      model.scan_points,
      scan_props(model),
      model.shard_glyph,
      model.key_glyph,
      model.total_shards,
      model.tablet_open && !model.won && !model.lost,
      model.won,
      door_unlocked(model),
    )
  #(model, animate(paths, reset))
}

/// The shapes the player's Gleam code designates for the maze props. `shard`
/// shapes the purple shards (falling back to `draw`), `key` shapes the key.
fn eval_props(
  shape_slider: Int,
  source: String,
) -> #(List(Path), List(Path)) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(_) -> #([], [])
    Ok(program) -> {
      let named = fn(name) {
        drawing.try_draw_named(name, shape_slider, program)
        |> result.map_error(errors.error_message)
      }
      let shard = case named("shard") {
        Ok(paths) -> paths
        Error(_) ->
          case named("draw") {
            Ok(paths) -> paths
            Error(_) -> []
          }
      }
      let key = case named("key") {
        Ok(paths) -> paths
        Error(_) -> []
      }
      #(shard, key)
    }
  }
}

fn eval_glyph(shape_slider: Int, source: String) -> #(List(Path), String) {
  case run_source(shape_slider, source) {
    Ok(paths) -> #(paths, "")
    Error(msg) -> #([], msg)
  }
}

fn refresh(model: Model, reset: Bool) -> #(Model, Effect(Msg)) {
  case model.ascii_mode {
    True -> maze_frame(model, reset)
    False ->
      case run_source(model.shape_slider, model.source) {
        Ok(paths) -> {
          let #(shard_glyph, key_glyph) =
            eval_props(model.shape_slider, model.source)
          #(
            Model(..model, error: "", shard_glyph:, key_glyph:),
            animate(paths, reset),
          )
        }
        Error(msg) -> #(
          Model(..model, error: msg, shard_glyph: [], key_glyph: []),
          clear_drawing(),
        )
      }
  }
}

fn apply_source(model: Model, text: String, reset: Bool) -> #(Model, Effect(Msg)) {
  let drawings = data.update_drawing(model.drawings, model.current, text)
  let #(shard_glyph, key_glyph) = eval_props(model.shape_slider, text)
  let #(_, err) = eval_glyph(model.shape_slider, text)
  let next =
    Model(..model, source: text, drawings:, shard_glyph:, key_glyph:, error: err)
  persist(next)
  refresh(next, reset)
}

fn do_scan(model: Model) -> #(Model, Effect(Msg)) {
  let points =
    ascii_ray.scan(
      model.maze,
      scan_props(model),
      model.player,
      model.scan_points,
      model.scan_density,
      ascii_ray.burst_rays,
    )
  let next = Model(..model, scan_points: points, pulse: False, speed: 1.0)
  let #(m, fx) = maze_frame(next, False)
  #(
    m,
    effect.batch([fx, effect.from(fn(_) { render.set_speed(1.0) })]),
  )
}

/// Advance the top-to-bottom sweep. It stops at 1.0 (one pass per Space press);
/// releasing Space resets it to 0.0.
fn next_sweep(progress: Float, dt: Float) -> Float {
  float.min(progress +. dt /. ascii_ray.sweep_seconds, 1.0)
}

/// Start a run over: no dots, door locked, key and angel back in place.
fn fresh_run(model: Model, text: String, maze: Maze, player: Player) -> Model {
  let props = ascii_ray.place_props(text, maze, player)
  Model(
    ..model,
    maze:,
    player:,
    scan_points: ascii_ray.empty_cloud(),
    shape_slider: angle_to_slider(player.angle),
    pulse: False,
    won: False,
    lost: False,
    started_ms: now_ms(),
    run_ms: 0,
    sweep: 0.0,
    props:,
    has_key: props.key == None,
    angel_awake: False,
    threat: #(999.0, 0.0, False),
    tablet_open: False,
    total_shards: list.length(props.shards),
  )
}

/// The angel caught you: the view snaps to face it and the whole screen fills
/// with a red-dot version of the angel (no text), a sting plays, and a few
/// seconds later the run restarts.
fn music_mode(model: Model) -> String {
  case model.ascii_mode && !model.won && !model.lost {
    False -> "off"
    True ->
      case model.has_key {
        False -> "eerie"
        True -> "shepard"
      }
  }
}

fn sync_music(model: Model) -> Effect(Msg) {
  let mode = music_mode(model)
  effect.from(fn(_) { set_music_mode(mode) })
}

fn lose(model: Model) -> #(Model, Effect(Msg)) {
  let #(player, points, props) = case model.props.angel {
    Some(spot) -> {
      let #(facing, moved, silhouette) =
        ascii_ray.caught_view(model.maze, model.player, spot)
      #(facing, silhouette, Props(..model.props, angel: Some(moved)))
    }
    None -> #(model.player, model.scan_points, model.props)
  }
  let next =
    Model(
      ..model,
      lost: True,
      player:,
      scan_points: points,
      props:,
      shape_slider: angle_to_slider(player.angle),
      sweep: 0.0,
      speed: 1.0,
    )
  let #(m, fx) = maze_frame(next, False)
  #(
    m,
    effect.batch([
      fx,
      effect.from(fn(_) { render.set_speed(1.0) }),
      effect.from(fn(_) { play_lose() }),
      sync_music(m),
      effect.from(fn(dispatch) {
        set_timeout(fn() { dispatch(AutoRestart) }, 3200)
      }),
    ]),
  )
}

/// The player reached the exit: map the whole area with a 360° reveal that
/// spreads out as a green shockwave, play a jingle, and show the win overlay.
fn win(model: Model) -> #(Model, Effect(Msg)) {
  let points =
    ascii_ray.victory_burst(
      model.maze,
      scan_props(model),
      model.player,
      model.scan_points,
    )
  let next =
    Model(
      ..model,
      won: True,
      run_ms: now_ms() - model.started_ms,
      scan_points: points,
      sweep: 0.0,
      speed: 1.0,
    )
  let #(m, fx) = maze_frame(next, True)
  #(
    m,
    effect.batch([
      fx,
      effect.from(fn(_) { render.set_speed(1.0) }),
      effect.from(fn(_) { play_win() }),
      sync_music(m),
    ]),
  )
}

fn apply_lidar(model: Model, on: Bool) -> #(Model, Effect(Msg)) {
  case on == model.ascii_mode {
    True -> #(model, effect.none())
    False -> {
      let next =
        Model(
          ..model,
          ascii_mode: on,
          shape_slider: case on {
            True -> angle_to_slider(model.player.angle)
            False -> model.shape_slider
          },
          error: "",
          pulse: False,
          started_ms: case on && model.started_ms == 0 {
            True -> now_ms()
            False -> model.started_ms
          },
          speed: case on {
            True -> 1.0
            False -> model.speed
          },
        )
      case on {
        True -> {
          let paths =
            ascii_ray.render_frame(
              next.maze,
              next.player,
              next.scan_points,
              scan_props(next),
              next.shard_glyph,
              next.key_glyph,
              next.total_shards,
              next.tablet_open && !next.won && !next.lost,
              next.won,
              door_unlocked(next),
            )
          #(
            next,
            effect.batch([
              animate(paths, True),
              effect.from(fn(_) { render.set_speed(1.0) }),
              sync_music(next),
            ]),
          )
        }
        False -> {
          let #(m, fx) = refresh(next, True)
          #(
            m,
            effect.batch([
              fx,
              sync_music(m),
              effect.from(fn(_) { set_angel_distance(999.0, 0.0, False) }),
            ]),
          )
        }
      }
    }
  }
}

// ── Update ─────────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleCode -> #(Model(..model, code_open: !model.code_open), effect.none())

    SetCode(text) ->
      case text == model.source {
        // CodeMirror can re-emit the same text after a Lustre patch; ignore it
        // or clicks never land (DOM thrash).
        True -> #(model, effect.none())
        False -> apply_source(model, text, True)
      }

    SetShapeSlider(value) ->
      case value == model.shape_slider {
        True -> #(model, effect.none())
        False -> {
          let next = Model(..model, shape_slider: value)
          case next.ascii_mode {
            True -> {
              let ang = int.to_float(value) /. 100.0 *. 6.283185307179586
              maze_frame(
                Model(..next, player: Player(..next.player, angle: ang)),
                False,
              )
            }
            False -> refresh(next, False)
          }
        }
      }

    SetSpeed(rate) ->
      case rate == model.speed {
        True -> #(model, effect.none())
        False -> #(
          Model(..model, speed: rate),
          effect.from(fn(_) { render.set_speed(rate) }),
        )
      }

    SetScanDensity(value) ->
      case value == model.scan_density {
        True -> #(model, effect.none())
        False -> #(Model(..model, scan_density: int.clamp(value, 0, 100)), effect.none())
      }

    ToggleAscii -> apply_lidar(model, !model.ascii_mode)

    SetLidar(on) -> apply_lidar(model, on)

    SetAscii(text) -> {
      persist_ascii(text)
      let maze = ascii_ray.parse_maze(text)
      let player = ascii_ray.spawn_player(maze)
      // New maze → wipe memory so stale walls don't linger.
      let maze_error = case ascii_ray.validate_maze(maze) {
        Ok(_) -> ""
        Error(msg) -> msg
      }
      let next =
        Model(
          ..fresh_run(model, text, maze, player),
          ascii_text: text,
          error: maze_error,
        )
      case next.ascii_mode {
        True -> maze_frame(next, True)
        False -> #(next, effect.none())
      }
    }

    Scan ->
      case model.ascii_mode && !model.won && !model.lost {
        False -> #(model, effect.none())
        True ->
          case ascii_ray.validate_maze(model.maze) {
            Error(msg) -> #(Model(..model, error: msg), effect.none())
            Ok(_) -> do_scan(model)
          }
      }

    // Releasing a scan redraws once, so the last frame (aura included) always
    // reflects everything scanned.
    StreamEnd -> {
      let next = Model(..model, sweep: 0.0)
      case next.ascii_mode {
        True -> maze_frame(next, False)
        False -> #(next, effect.none())
      }
    }

    AutoRestart ->
      case model.lost {
        True -> update(model, ResetAnim)
        False -> #(model, effect.none())
      }

    ClearPulse -> {
      let next = Model(..model, pulse: False)
      case next.ascii_mode {
        True -> maze_frame(next, False)
        False -> #(next, effect.none())
      }
    }

    Key(k) ->
      case k {
        // Mode toggle works even when lidar is off.
        "l" | "L" -> handle_key(model, k)
        _ ->
          case model.ascii_mode {
            False -> #(model, effect.none())
            True -> handle_key(model, k)
          }
      }

    InputFrame(dx, scanning, walk, strafe, turning, dt, space, sprint) ->
      case model.ascii_mode {
        False -> #(model, effect.none())
        True -> {
          // After winning or losing you can still look around, but not walk or
          // scan, and the angel stops.
          let playing = !model.won && !model.lost
          let strafe = case playing {
            True -> strafe
            False -> 0.0
          }
          let walk = case playing {
            True -> walk
            False -> 0.0
          }
          let turned = case model.lost {
            True -> model.player
            False ->
              model.player
              |> ascii_ray.look_mouse(dx)
              |> ascii_ray.turn_by(turning *. ascii_ray.turn_speed *. dt)
          }
          let speed_mult = case sprint {
            True -> ascii_ray.sprint_multiplier
            False -> 1.0
          }
          let player =
            ascii_ray.move(
              turned,
              model.maze,
              !door_unlocked(model),
              walk,
              strafe,
              ascii_ray.move_speed *. speed_mult *. dt,
            )
          let firing =
            scanning
            && playing
            && result.is_ok(ascii_ray.validate_maze(model.maze))
          // Only Space sweeps, and only when standing still; mouse = spray.
          let sweeping =
            space && walk == 0.0 && strafe == 0.0 && turning == 0.0 && dx == 0.0
          // One sweep per Space press: once finished (1.0) it stays finished
          // until Space is released, which resets it to 0.0.
          let kept = case space {
            True -> model.sweep
            False -> 0.0
          }
          let #(points, sweep) = case firing, sweeping {
            True, True ->
              case model.sweep >=. 1.0 {
                True -> #(model.scan_points, 1.0)
                False -> {
                  let progress = next_sweep(model.sweep, dt)
                  #(
                    ascii_ray.sweep(
                      model.maze,
                      scan_props(model),
                      player,
                      model.scan_points,
                      progress,
                      ascii_ray.sweep_rays,
                    ),
                    progress,
                  )
                }
              }
            True, False -> #(
              ascii_ray.scan(
                model.maze,
                scan_props(model),
                player,
                model.scan_points,
                model.scan_density,
                ascii_ray.stream_rays,
              ),
              kept,
            )
            False, _ -> #(model.scan_points, kept)
          }
          // Walking over the key picks it up and unlocks the door.
          let picked = case model.props.key {
            Some(spot) ->
              playing && !model.has_key && ascii_ray.near(player, spot, 0.42)
            None -> False
          }
          let has_key = model.has_key || picked
          let points = case picked {
            True -> ascii_ray.drop_key_points(points)
            False -> points
          }
          // Walking over purple shards collects them (Pac-Man style).
          let #(remaining_shards, picked_shards) = case playing {
            True -> ascii_ray.collect_shards(player, model.props.shards)
            False -> #(model.props.shards, 0)
          }
          // The angel only moves while you are not looking at it.
          let #(awake, props) = case playing, model.props.angel {
            True, Some(spot) -> {
              let #(awake, moved) =
                ascii_ray.angel_update(
                  model.maze,
                  player,
                  spot,
                  model.angel_awake || has_key,
                  dt,
                )
              #(
                awake,
                Props(
                  ..model.props,
                  angel: Some(moved),
                  shards: remaining_shards,
                ),
              )
            }
            _, _ -> #(
              model.angel_awake,
              Props(..model.props, shards: remaining_shards),
            )
          }
          // A sleeping angel (you don't have the key yet) can't hurt you.
          let caught = case playing && awake, props.angel {
            True, Some(spot) -> ascii_ray.angel_caught(model.maze, player, spot)
            _, _ -> False
          }
          let new_slider = angle_to_slider(player.angle)
          let #(shard_glyph, key_glyph) = case
            int.absolute_value(new_slider - model.shape_slider) >= 2
          {
            True -> eval_props(new_slider, model.source)
            False -> #(model.shard_glyph, model.key_glyph)
          }
          let next =
            Model(
              ..model,
              player:,
              shape_slider: new_slider,
              shard_glyph:,
              key_glyph:,
              scan_points: points,
              sweep:,
              pulse: False,
              props:,
              has_key:,
              angel_awake: awake,
            )
          let changed =
            dx != 0.0
            || walk != 0.0
            || strafe != 0.0
            || turning != 0.0
            || firing
          // The red edge glow and heartbeat only activate while the angel is
          // actually moving (awake and not frozen by your gaze).
          let #(threat, pan, behind) = case playing && awake, props.angel {
            True, Some(spot) ->
              case ascii_ray.angel_observed(model.maze, player, spot) {
                True -> #(999.0, 0.0, False)
                False -> {
                  let #(pan, behind) = ascii_ray.bearing(player, spot)
                  #(ascii_ray.distance_to(player, spot), pan, behind)
                }
              }
            _, _ -> #(999.0, 0.0, False)
          }
          let #(out, fx) = case playing && ascii_ray.at_exit(next.maze, next.player) {
            True -> win(next)
            False ->
              case caught {
                True -> lose(next)
                // Idle frames only advance the (invisible) angel.
                False ->
                  case changed || picked || picked_shards > 0 {
                    True -> maze_frame(next, False)
                    False -> #(next, effect.none())
                  }
              }
          }
          let out = Model(..out, threat: #(threat, pan, behind))
          let shard_fx = case picked_shards > 0 {
            True -> effect.from(fn(_) { play_shard() })
            False -> effect.none()
          }
          #(
            out,
            effect.batch([
              fx,
              shard_fx,
              sync_music(out),
              effect.from(fn(_) { set_angel_distance(threat, pan, behind) }),
            ]),
          )
        }
      }

    SelectDrawing("") -> {
      let name = data.prompt_drawing_name()
      case name == "" {
        True -> #(
          model,
          effect.from(fn(dispatch) { dispatch(SelectDrawing(model.current)) }),
        )
        False ->
          case list.key_find(model.drawings, name) {
            Ok(source) -> open_drawing(model, name, source)
            Error(_) -> {
              let source = data.default_new_source()
              let drawings = list.append(model.drawings, [#(name, source)])
              open_drawing(
                Model(..model, drawings:, current: name, source:, error: ""),
                name,
                source,
              )
            }
          }
      }
    }

    SelectDrawing(name) -> {
      case list.key_find(model.drawings, name) {
        Error(_) -> #(model, effect.none())
        Ok(source) -> open_drawing(model, name, source)
      }
    }

    ResetAnim ->
      case model.ascii_mode {
        False -> #(model, effect.from(fn(_) { render.reset_clock() }))
        True -> {
          let player = ascii_ray.spawn_player(model.maze)
          let #(m, fx) =
            maze_frame(
              fresh_run(model, model.ascii_text, model.maze, player),
              True,
            )
          #(
            m,
            effect.batch([
              fx,
              sync_music(m),
              effect.from(fn(_) { set_angel_distance(999.0, 0.0, False) }),
              effect.from(fn(_) { render.set_speed(1.0) }),
            ]),
          )
        }
      }

    PauseAnim -> #(
      Model(..model, speed: 0.0),
      effect.from(fn(_) { render.set_speed(0.0) }),
    )

    PlayAnim -> #(
      Model(..model, speed: 1.0),
      effect.from(fn(_) { render.set_speed(1.0) }),
    )
  }
}

fn open_drawing(
  model: Model,
  name: String,
  source: String,
) -> #(Model, Effect(Msg)) {
  let #(shard_glyph, key_glyph) = eval_props(model.shape_slider, source)
  let #(_, err) = eval_glyph(model.shape_slider, source)
  let next =
    Model(..model, current: name, source:, shard_glyph:, key_glyph:, error: err)
  persist(next)
  let #(m, fx) = refresh(next, True)
  #(
    m,
    effect.batch([
      editor.mount(source, SetCode),
      fx,
    ]),
  )
}

fn handle_key(model: Model, k: String) -> #(Model, Effect(Msg)) {
  case k {
    "l" | "L" -> apply_lidar(model, !model.ascii_mode)
    "m" | "M" ->
      case model.ascii_mode {
        True -> {
          let next = Model(..model, tablet_open: !model.tablet_open)
          maze_frame(next, False)
        }
        False -> #(model, effect.none())
      }
    _ -> #(model, effect.none())
  }
}

fn angle_to_slider(angle: Float) -> Int {
  let t = angle /. 6.283185307179586 *. 100.0
  let n = float.truncate(t) % 100
  case n < 0 {
    True -> n + 100
    False -> n
  }
}

// ── View ──────────────────────────────────────────────────────────────────

pub fn view(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }
  html.div(
    [
      attr.class(app_class),
      attr.attribute(
        "data-lidar",
        case model.ascii_mode {
          True -> "on"
          False -> "off"
        },
      ),
    ],
    [
    html.div([attr.class("code-col")], [
      editor.view_panel(ToggleCode),
      view_ascii_panel(model),
    ]),
    view_anim(model),
  ])
}

fn view_ascii_panel(model: Model) -> Element(Msg) {
  let mode_label = case model.ascii_mode {
    True -> "Lidar maze: ON"
    False -> "Lidar maze: OFF"
  }
  let #(rows, cols) = ascii_ray.maze_dims(model.maze)
  let dim = int.to_string(rows) <> " × " <> int.to_string(cols) <> " maze"
  html.div([attr.class("ascii-panel")], [
    html.div([attr.class("ascii-header")], [
      html.button(
        [
          attr.class(case model.ascii_mode {
            True -> "icon-btn ascii-toggle on"
            False -> "icon-btn ascii-toggle"
          }),
          attr.attribute("title", "Toggle explorable lidar maze"),
          attr.attribute("data-action", "lidar-toggle"),
        ],
        [html.text(mode_label)],
      ),
      html.span([attr.class("ascii-dim")], [html.text(dim)]),
    ]),
    view_player_hud(model),
    html.p([attr.class("ascii-hint")], [
      html.text(
        "Walls are #, | or _; E (outer edge) is the door. Density = spray shape (low wide, high tight beam). @ is you, red A is the angel, blue K is the key until you pick it up (live map; press L to edit the map). L · W/S walk · A/D strafe · Shift sprint · M 3D radar phone · mouse (click canvas) or arrows/Q/E to look · hold click/Space to stream. K = blue key, A = weeping angel (it moves only when you are not looking toward it); the purple E door needs the key and all purple shards.",
      ),
    ]),
    html.div([attr.class("ascii-actions")], [
      html.button(
        [
          attr.class("icon-btn scan-btn"),
          attr.attribute("title", "Lidar scan"),
          attr.attribute("data-action", "lidar-scan"),
        ],
        [html.text("Scan")],
      ),
    ]),
    case model.ascii_mode {
      True ->
        html.pre([attr.class(map_class(model)), attr.attribute("aria-label", "Live maze with player")], [
          view_map_text(ascii_ray.map_with_actors(
            model.ascii_text,
            model.player,
            model.props.angel,
            // The key stays on the map until the player picks it up.
            case model.has_key {
              True -> None
              False -> model.props.key
            },
            model.scan_points,
          )),
        ])
      False -> element.none()
    },
    case model.ascii_mode {
      True -> element.none()
      False ->
    html.textarea(
      [
        attr.class(case big_map(model) {
          True -> "ascii-input big"
          False -> "ascii-input"
        }),
        attr.attribute("spellcheck", "false"),
        // A big map gets a box tall enough to show every row.
        attr.rows(case big_map(model) {
          True -> model.maze.rows + 1
          False -> 8
        }),
        event.on_input(SetAscii),
      ],
      model.ascii_text,
    )
    },
  ])
}

/// The live map as text. The player's `@`, the angel's `A` and the key's `K`
/// each get their own bright span so they stay easy to spot at any font size.
fn view_map_text(stamped: String) -> Element(Msg) {
  view_marked(stamped, "@", "ascii-player", fn(rest) {
    view_marked(rest, "A", "ascii-angel", fn(rest2) {
      view_marked(rest2, "K", "ascii-key", html.text)
    })
  })
}

/// Split `text` once at `mark`, wrap the mark in a span with `class`, and hand
/// the text on either side to `next` for the remaining markers.
fn view_marked(
  text: String,
  mark: String,
  class: String,
  next: fn(String) -> Element(Msg),
) -> Element(Msg) {
  case string.split_once(text, mark) {
    Ok(#(before, after)) ->
      element.fragment([
        next(before),
        html.span([attr.class(class)], [html.text(mark)]),
        next(after),
      ])
    Error(_) -> next(text)
  }
}

/// Big mazes get a compact font with square cells so they stay readable.
fn big_map(model: Model) -> Bool {
  model.maze.rows > 20
}

fn map_class(model: Model) -> String {
  case big_map(model) {
    True -> "ascii-map big"
    False -> "ascii-map"
  }
}

fn view_player_hud(model: Model) -> Element(Msg) {
  let #(col, row) = ascii_ray.player_cell(model.player)
  let ch = ascii_ray.cell_char(model.maze, col, row)
  let face = ascii_ray.facing_arrow(model.player.angle)
  let won = ascii_ray.at_exit(model.maze, model.player)
  let label = case won {
    True ->
      "ESCAPED · array["
      <> int.to_string(row)
      <> "]["
      <> int.to_string(col)
      <> "] = 'E'"
    False ->
      "array["
      <> int.to_string(row)
      <> "]["
      <> int.to_string(col)
      <> "] = '"
      <> ch
      <> "'  "
      <> face
      <> "  ("
      <> float_str(model.player.x)
      <> ", "
      <> float_str(model.player.y)
      <> ")"
  }
  html.div(
    [
      attr.class(case model.ascii_mode {
        True ->
          case won {
            True -> "ascii-hud on win"
            False -> "ascii-hud on"
          }
        False -> "ascii-hud"
      }),
      attr.attribute("title", "Your cell in maze[row][col]"),
    ],
    [html.text(label)],
  )
}

fn float_str(x: Float) -> String {
  let n = float.truncate(x *. 10.0)
  let whole = n / 10
  let frac = int.absolute_value(n % 10)
  int.to_string(whole) <> "." <> int.to_string(frac)
}

fn view_anim(model: Model) -> Element(Msg) {
  html.div(
    [
      attr.class(case model.ascii_mode, model.won, model.lost {
        True, True, _ -> "canvas-area won"
        True, _, True -> "canvas-area lost"
        _, _, _ -> "canvas-area"
      }),
    ],
    [
    view_reveal_code(model),
    html.canvas([attr.id("animation-canvas"), attr.class("canvas")]),
    view_threat(model),
    case model.ascii_mode && model.won {
      True -> view_win(model)
      False -> element.none()
    },
    view_error(model),
    view_controls(model),
    ],
  )
}

/// The victory overlay: title, run time, points mapped, and a replay button.
fn view_win(model: Model) -> Element(Msg) {
  html.div([attr.class("win-overlay")], [
    html.div([attr.class("win-title")], [html.text("ESCAPED")]),
    html.div([attr.class("win-sub")], [
      html.text("in " <> format_run_time(model.run_ms)),
    ]),
    html.div([attr.class("win-sub dim")], [
      html.text(int.to_string(ascii_ray.cloud_size(model.scan_points)) <> " points mapped"),
    ]),
    html.button(
      [attr.class("win-btn"), event.on_click(ResetAnim)],
      [html.text("Play again")],
    ),
  ])
}

/// What the lidar can hit: once the key is picked up it is gone, so scans no
/// longer paint it.
fn scan_props(model: Model) -> Props {
  let props = Props(..model.props, key_dots: model.key_glyph == [])
  case model.has_key {
    True -> Props(..props, key: None)
    False -> props
  }
}

/// Red glow at the screen edge on the side the awake angel is on (or all round
/// when it is behind you), brightening and pulsing faster as it closes in.
fn view_threat(model: Model) -> Element(Msg) {
  let #(dist, pan, behind) = model.threat
  case model.ascii_mode && !model.won && !model.lost && dist <. 9.0 {
    False -> element.none()
    True -> {
      let closeness = 1.0 -. dist /. 9.0
      let side = case behind, pan <. 0.0 {
        True, _ -> "behind"
        False, True -> "left"
        False, False -> "right"
      }
      let strength = 0.45 +. 0.55 *. closeness
      html.div(
        [
          attr.class("threat-glow " <> side),
          attr.style("opacity", float.to_string(strength)),
          attr.style(
            "animation-duration",
            float.to_string(1.0 -. 0.75 *. closeness) <> "s",
          ),
        ],
        [],
      )
    }
  }
}

/// Milliseconds as m:ss.t
fn format_run_time(ms: Int) -> String {
  let tenths = int.max(ms, 0) / 100
  let secs = tenths / 10
  let ss = secs % 60
  int.to_string(secs / 60)
  <> ":"
  <> case ss < 10 {
    True -> "0"
    False -> ""
  }
  <> int.to_string(ss)
  <> "."
  <> int.to_string(tenths % 10)
}

fn view_error(model: Model) -> Element(Msg) {
  case model.error {
    "" -> element.none()
    msg -> html.pre([attr.class("error-banner")], [html.text(msg)])
  }
}

fn view_controls(model: Model) -> Element(Msg) {
  let shape_label = case model.ascii_mode {
    True -> "Look"
    False -> "Shape"
  }
  html.div([attr.class("controls")], [
    view_drawing_select(model),
    view_slider(
      shape_label,
      "shape-slider",
      int.to_string(model.shape_slider),
      "0",
      "100",
      "1",
      fn(v) {
        SetShapeSlider(result.unwrap(int.parse(v), model.shape_slider))
      },
    ),
    case model.ascii_mode {
      True ->
        view_slider(
          "Density",
          "density-slider",
          int.to_string(model.scan_density),
          "0",
          "100",
          "1",
          fn(v) {
            SetScanDensity(result.unwrap(int.parse(v), model.scan_density))
          },
        )
      False -> element.none()
    },
    view_slider(
      "Speed",
      "speed-slider",
      float.to_string(model.speed),
      "-2",
      "3",
      "0.1",
      fn(v) { SetSpeed(parse_speed(v, model.speed)) },
    ),
    html.div([attr.class("playback")], [
      html.button(
        [
          attr.class("icon-btn scan-btn"),
          attr.attribute("title", "Lidar scan"),
          attr.attribute("data-action", "lidar-scan"),
          attr.attribute(
            "style",
            case model.ascii_mode {
              True -> ""
              False -> "opacity:0.4"
            },
          ),
        ],
        [html.text("Scan")],
      ),
      html.button(
        [
          attr.class("icon-btn"),
          attr.attribute("title", "Play"),
          event.on_click(PlayAnim),
        ],
        [html.text("▶")],
      ),
      html.button(
        [
          attr.class("icon-btn"),
          attr.attribute("title", "Pause"),
          event.on_click(PauseAnim),
        ],
        [html.text("❚❚")],
      ),
      html.button(
        [
          attr.class("icon-btn"),
          attr.attribute("title", "Reset"),
          event.on_click(ResetAnim),
        ],
        [html.text("↺")],
      ),
    ]),
  ])
}

/// Browser range inputs often emit "-2" / "3" without a decimal; Gleam's
/// `float.parse` rejects those, so fall back through `int.parse`.
fn parse_speed(raw: String, fallback: Float) -> Float {
  case float.parse(raw) {
    Ok(n) -> n
    Error(_) ->
      case int.parse(raw) {
        Ok(n) -> int.to_float(n)
        Error(_) -> fallback
      }
  }
}

fn view_slider(
  label: String,
  test_id: String,
  value: String,
  min: String,
  max: String,
  step: String,
  on_input: fn(String) -> Msg,
) -> Element(Msg) {
  html.label([attr.class("control")], [
    html.span([attr.class("control-label")], [html.text(label)]),
    html.input([
      attr.type_("range"),
      attr.min(min),
      attr.max(max),
      attr.attribute("step", step),
      attr.value(value),
      attr.attribute("data-test-id", test_id),
      event.on_input(on_input),
    ]),
  ])
}

fn view_drawing_select(model: Model) -> Element(Msg) {
  let options =
    list.map(model.drawings, fn(pair) {
      let #(name, _) = pair
      html.option(
        [attr.value(name), attr.selected(name == model.current)],
        name,
      )
    })
  let new_option = html.option([attr.value("")], "＋ New drawing…")
  html.label([attr.class("control drawing-select")], [
    html.span([attr.class("control-label")], [html.text("Drawing")]),
    html.select(
      [
        attr.attribute("data-test-id", "drawing-select"),
        event.on_change(SelectDrawing),
      ],
      list.append(options, [new_option]),
    ),
  ])
}

fn view_reveal_code(model: Model) -> Element(Msg) {
  case model.code_open {
    True -> element.none()
    False ->
      html.button(
        [
          attr.class("icon-btn reveal-code"),
          attr.attribute("title", "Show code"),
          event.on_click(ToggleCode),
        ],
        [html.text("⟩")],
      )
  }
}

// ── Main ───────────────────────────────────────────────────────────────────────

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}
