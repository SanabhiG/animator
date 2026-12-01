//// ASCII lidar maze: depth-colored vertical scan lines (accumulate on rescan).

import gleam/dict
import gleam/float
import gleam/int
import gleam/list
import gleam/order
import gleam/option.{type Option, None, Some}
import gleam/result
import gleam/string
import shape.{type Path, type Point, Circle, ColorCircle, ColorLine, Line, Path, Point}
import sprites

/// A 10 x 10 cell maze (21 x 21 map cells): `#` (or `|`/`_`) walls, space or `.`
/// floor, `E` exit door
/// on the outer edge (locked until you find the key), `K` the blue key, `A` the
/// weeping angel (both optional).
pub const default_ascii = "#####################
# #     #       #   #
# # ### # ##### # # #
# #   # #   #   # # #
# ### # ### ##### # #
#     # #   #     # #
# ### # # # # # ### #
# #   #   #   #   # #
# ############### # #
# #  K A#     # # # #
# # ##### ### # # # #
# # #     # # #   # #
# # # ##### # # # # #
#   #   #   #   # # #
# ##### # ####### ###
# #   # #       #   #
### # # # # ####### #
#   #   # #   #   # #
# # ######### # # # #
# #         #   #   #
###########E#########"

/// The previous 12 x 12 default (angel and key swapped), so a saved copy upgrades.
const previous_twelve = "#########################
#     #       #A#       #
# ### # ##### # # ### # #
#   #   #     #K  #   # #
### ##### ######### ### #
#     #   #       # #   #
##### ##### ##### # # ###
#   #     # #   # # #   #
# # ### ### ### # # # ###
# #     #   #   # # #   #
# ### ### ### # # ##### #
#   #       # #         #
### ####### ##### ##### #
#   #     # #   #     # #
# ### ### # # # ####### #
# #   #   # # #       # #
### # ##### # ####### # #
#   # #   # #       # # #
# ##### # # ####### # # #
#   #   #   #       # # #
# # # ### ### ####### # #
# #   # #       #   # # #
# ##### # ####### # # # #
#       #   #     #   # #
#############E###########"

/// The previous 20 x 20 default, kept so a saved copy of it can be upgraded.
const previous_ascii = "#########################################
#   #       #     #         #       #   #
# # ##### # # # # # ####### # # ### # ###
# #   #   # # # #     #   # # #   # #   #
##### # ##### ####### # ### # ### ##### #
#     # #     #     # #   # #   #     # #
# ##### # ##### ### # ### # ####### # # #
#     #   #     #       #   #       #   #
# ### ##### ########### ##### ######### #
#   # #   #   # #     #     #     #     #
### ### # ### # # ### ### # ##### ##### #
#   #   #   # #     # #   #     # #     #
# # # ##### # ##### # # # ##### # # #####
# # # #   # #   #   #   # #   # # # #   #
# # # ### # ### # ####### # # ### # # # #
# #   #   #   # # #     # # #     #   #K#
# ##### # # # ### # ### ### ### #######A#
# #   # # # # #   #   #     # #     # # #
# ### # ### # # # ### ####### ##### # # #
#     #     # # #   #   #   #       #   #
############# # # ### ### # ########### #
#           # # #         # #           #
# ########### # # ######### ##### ### ###
# #         # # # #       #     #   # # #
# ### ##### # # # # ##### ##### ### # # #
# #     #   #   #   #   #   #   #   #   #
# # ##### ### ####### # ##### ### #######
#   #   #     #     # #   #   #   #     #
# ##### ####### ### ##### # ##### # ### #
# #   #           #   #   # #   # # # # #
# # # ######### ##### # ### # # # # # # #
#   #   #     #   # #     # # #     #   #
####### # ### ### # ##### # ##### #######
#   #     # # #   # #     #   #   #     #
# # # ##### # # ### # ####### ### # ### #
# # # #     #   # #   #     # #   # #   #
# # # # ######### ### # ### # # ##### # #
# # # #       #       # #   # # #     # #
# ### ####### # ####### # ### # # ##### #
#             #     #   #     #   #     #
#####################E###################"

/// The earlier small default map (with and without its `K`/`A` markers), so a
/// saved copy of it can be upgraded to the current default.
pub fn is_old_default(text: String) -> Bool {
  let small = "___________________
|....AK...........|
|._____._____.___.|
|.....|.......|...|
|.___...__.__..._.|
|...|.......|.....|
|._...___._...___.|
|...|.....|.......|
|._____._...___.__|
|.................E
|_________________|
"
  let plain = string.replace(small, "AK", "..")
  let trimmed = string.trim_end(text)
  let barred =
    previous_ascii |> string.replace("#", "|") |> string.replace(" ", ".")
  trimmed == string.trim_end(previous_ascii)
  || trimmed == string.trim_end(previous_twelve)
  || trimmed == string.trim_end(small)
  || trimmed == string.trim_end(plain)
  || trimmed == string.trim_end(barred)
}

/// Rays per frame while the scan button is held.
pub const stream_rays = 28
/// Rays in one burst from the Scan button.
pub const burst_rays = 240
/// Rays per frame, and seconds per top-to-bottom pass, for the standing sweep.
pub const sweep_rays = 70

/// High-detail rays per frame for the right-click flashlight beam.
pub const flashlight_rays = 140

const flashlight_range = 4.5
const flashlight_half_yaw = 0.2
const flashlight_sigma = 0.085
pub const sweep_seconds = 1.6
const max_ray_dist = 24.0
/// The whole visible frame in radians (~92°): 2 * atan(500 / focal), since the
/// canvas is 1000 wide and `focal` is the projection distance. Scans cover it all.
const fov = 1.6116069881679729
const tau = 6.283185307179586
/// Walking speed (cells per second), sprint multiplier, and keyboard turn speed.
pub const move_speed = 2.2
pub const sprint_multiplier = 1.8
pub const turn_speed = 2.4
const mouse_sens = 0.0025
const wall_height = 1.0
const focal = 480.0
const eye_height = 0.5
const max_memory_points = 750_000
/// Trim in batches so `list.take` does not copy the whole cloud every frame.
const trim_slack = 20_000
const max_angel_points = 12_000

@external(javascript, "./render_ffi.mjs", "cos")
fn cos(x: Float) -> Float

@external(javascript, "./render_ffi.mjs", "sin")
fn sin(x: Float) -> Float

@external(javascript, "./render_ffi.mjs", "atan2")
fn atan2(y: Float, x: Float) -> Float

pub type Cell {
  Open
  Wall
  Exit
}

pub type Maze {
  Maze(cells: List(List(Cell)), cols: Int, rows: Int)
}

pub type Player {
  Player(x: Float, y: Float, angle: Float)
}

/// What a lidar point bounced off; it decides the dot's color.
pub type Kind {
  Plain
  ExitDoor
  KeyItem
  AngelBody
}

pub type ScanPoint {
  /// Surface hit in world space (z = height 0..wall_height); rendered as a dot.
  ScanPoint(x: Float, y: Float, z: Float, depth: Float, kind: Kind)
}

/// Accumulated scan points: world dots (newest-first, capped at
/// `max_memory_points`) with their count, the angel's dots kept separately, and
/// the set of wall/exit grid cells that have actually been hit by lidar dots
/// (so maps only reveal walls you have scanned).
pub type Cloud {
  Cloud(
    points: List(ScanPoint),
    count: Int,
    angel_points: List(ScanPoint),
    scanned_cells: dict.Dict(#(Int, Int), Nil),
    /// Purple shards and the key that a scan has actually landed on: only
    /// these are drawn (as the user's Gleam shapes) and shown on the radar.
    seen_shards: List(#(Float, Float)),
    seen_key: Bool,
  )
}

pub fn empty_cloud() -> Cloud {
  Cloud(
    points: [],
    count: 0,
    angel_points: [],
    scanned_cells: dict.new(),
    seen_shards: [],
    seen_key: False,
  )
}

pub fn cloud_size(cloud: Cloud) -> Int {
  cloud.count + list.length(cloud.angel_points)
}

/// Things standing in the maze besides walls. Key and angel are invisible until
/// scanned; purple shards are scattered Pac-Man style across the corridors and
/// glow in the dark as you collect them.
pub type Props {
  Props(
    key: Option(#(Float, Float)),
    angel: Option(#(Float, Float)),
    shards: List(#(Float, Float)),
    /// Whether scans paint the key as lidar dots (off when the user's own
    /// `key` drawing shapes it instead).
    key_dots: Bool,
  )
}

/// Smoothed world-space direction angles (radians) for the 3D radar phone's
/// corridor-guided rim arcs so they glide smoothly around corners instead of
/// snapping 90 degrees at cell boundaries.
pub type NavArcs {
  NavArcs(shard: Option(Float), key: Option(Float), exit: Option(Float))
}

pub fn empty_nav() -> NavArcs {
  NavArcs(shard: None, key: None, exit: None)
}

/// Advance the smoothed world-space navigation angles toward the next BFS
/// corridor waypoint for the closest shard, the key, and (when unlocked) the
/// exit door.
pub fn update_nav(
  nav: NavArcs,
  maze: Maze,
  player: Player,
  props: Props,
  unlocked: Bool,
  dt: Float,
) -> NavArcs {
  let me = player_cell(player)
  let nav_dist = distances(maze, me.0, me.1)
  let alpha = float.min(1.0, dt *. 7.5)
  let world_angle = fn(wx: Float, wy: Float) -> Float {
    atan2(wy -. player.y, wx -. player.x)
  }
  let target_shard = case nearest_by_path(nav_dist, player, props.shards) {
    Some(spot) -> {
      let #(wx, wy) = path_next_step(nav_dist, me, spot)
      Some(world_angle(wx, wy))
    }
    None -> None
  }
  let target_key = case props.key {
    Some(spot) -> {
      let #(wx, wy) = path_next_step(nav_dist, me, spot)
      Some(world_angle(wx, wy))
    }
    None -> None
  }
  let target_exit = case unlocked && props.key == None && props.shards == [] {
    True ->
      case exit_waypoint(maze, nav_dist, me) {
        Some(#(wx, wy)) -> Some(world_angle(wx, wy))
        None -> None
      }
    False -> None
  }
  NavArcs(
    shard: ease_angle(nav.shard, target_shard, alpha),
    key: ease_angle(nav.key, target_key, alpha),
    exit: ease_angle(nav.exit, target_exit, alpha),
  )
}

fn ease_angle(
  cur: Option(Float),
  target: Option(Float),
  alpha: Float,
) -> Option(Float) {
  case cur, target {
    _, None -> None
    None, Some(t) -> Some(t)
    Some(c), Some(t) -> {
      let diff = atan2(sin(t -. c), cos(t -. c))
      Some(c +. diff *. alpha)
    }
  }
}

type Maybe(a) {
  Just(a)
  Nothing
}

type Hit {
  Hit(distance: Float, wx: Float, wy: Float, cx: Int, cy: Int, is_exit: Bool)
}

// ── Maze ──────────────────────────────────────────────────────────────────────

pub fn parse_maze(text: String) -> Maze {
  // A trailing newline must not add a phantom row below the bottom wall.
  let rows =
    string.split(string.trim_end(text), "\n")
    |> list.map(fn(line) {
      string.to_graphemes(line) |> list.map(parse_cell)
    })
  let width = list.fold(rows, 0, fn(w, row) { int.max(w, list.length(row)) })
  let cells = case width {
    0 -> [[Wall]]
    _ -> list.map(rows, fn(row) { pad_row(row, width) })
  }
  let rows_n = list.length(cells)
  let cols_n = case cells {
    [r, ..] -> list.length(r)
    [] -> 1
  }
  Maze(cells:, cols: cols_n, rows: rows_n)
}

fn parse_cell(ch: String) -> Cell {
  case ch {
    "|" | "_" | "#" -> Wall
    "E" | "e" -> Exit
    _ -> Open
  }
}

fn pad_row(row: List(Cell), width: Int) -> List(Cell) {
  let missing = width - list.length(row)
  case missing <= 0 {
    True -> list.take(row, width)
    False -> list.append(row, list.repeat(Open, missing))
  }
}

pub fn maze_dims(maze: Maze) -> #(Int, Int) {
  #(maze.rows, maze.cols)
}

/// `E` must exist and every exit must lie on the outer border.
pub fn validate_maze(maze: Maze) -> Result(Nil, String) {
  let exits = list_exits(maze)
  case exits {
    [] -> Error("Add an E exit on the outer edge of the map.")
    _ ->
      case list.all(exits, fn(p) { is_edge_cell(maze, p) }) {
        True -> Ok(Nil)
        False ->
          Error(
            "E must be on the map edge (first/last row or first/last column).",
          )
      }
  }
}

fn list_exits(maze: Maze) -> List(#(Int, Int)) {
  list_exits_rows(maze.cells, 0, [])
}

fn list_exits_rows(
  rows: List(List(Cell)),
  y: Int,
  acc: List(#(Int, Int)),
) -> List(#(Int, Int)) {
  case rows {
    [] -> list.reverse(acc)
    [row, ..rest] ->
      list_exits_rows(rest, y + 1, list_exits_cols(row, 0, y, acc))
  }
}

fn list_exits_cols(
  cols: List(Cell),
  x: Int,
  y: Int,
  acc: List(#(Int, Int)),
) -> List(#(Int, Int)) {
  case cols {
    [] -> acc
    [cell, ..rest] ->
      case cell {
        Exit -> list_exits_cols(rest, x + 1, y, [#(x, y), ..acc])
        _ -> list_exits_cols(rest, x + 1, y, acc)
      }
  }
}

fn is_edge_cell(maze: Maze, cell: #(Int, Int)) -> Bool {
  let #(col, row) = cell
  row == 0
  || row == maze.rows - 1
  || col == 0
  || col == maze.cols - 1
}

/// Grid indices for the cell the player is standing in (col, row).
pub fn player_cell(player: Player) -> #(Int, Int) {
  #(float.truncate(player.x), float.truncate(player.y))
}

/// Character currently under the player in the maze source (`.` `|` `_` `E` …).
pub fn cell_char(maze: Maze, col: Int, row: Int) -> String {
  case cell_at(maze, col, row) {
    Open -> "."
    Wall ->
      case row == 0 || row == maze.rows - 1 {
        True -> "_"
        False -> "|"
      }
    Exit -> "E"
  }
}

/// Compact facing arrow from player angle (0 = +x / east).
pub fn facing_arrow(angle: Float) -> String {
  let a = wrap_angle(angle)
  case a <. 0.3927 {
    True -> "→"
    False ->
      case a <. 1.1781 {
        True -> "↘"
        False ->
          case a <. 1.9635 {
            True -> "↓"
            False ->
              case a <. 2.7489 {
                True -> "↙"
                False ->
                  case a <. 3.5343 {
                    True -> "←"
                    False ->
                      case a <. 4.3197 {
                        True -> "↖"
                        False ->
                          case a <. 5.1051 {
                            True -> "↑"
                            False ->
                              case a <. 5.8905 {
                                True -> "↗"
                                False -> "→"
                              }
                          }
                      }
                  }
              }
          }
      }
  }
}

/// Copy of the ASCII maze with `@` stamped on the player's cell.
pub fn map_with_player(text: String, player: Player) -> String {
  map_with_actors(text, player, None, None, empty_cloud())
}

/// The live ASCII map: always shows the full maze walls as written, with `@` on
/// the player's cell, `A` on the weeping angel's current cell, and `K` on the
/// key while it is still lying there.
pub fn map_with_actors(
  text: String,
  player: Player,
  angel: Option(#(Float, Float)),
  key: Option(#(Float, Float)),
  _cloud: Cloud,
) -> String {
  let hidden =
    text
    |> string.replace("K", " ")
    |> string.replace("k", " ")
    |> string.replace("A", " ")
    |> string.replace("a", " ")
  let lines = string.split(hidden, "\n")
  let with_key = case key {
    Some(spot) -> {
      let #(kc, kr) = cell_of(spot)
      stamp_cell(lines, kc, kr, "K")
    }
    None -> lines
  }
  let with_angel = case angel {
    Some(spot) -> {
      let #(ac, ar) = cell_of(spot)
      stamp_cell(with_key, ac, ar, "A")
    }
    None -> with_key
  }
  let #(col, row) = player_cell(player)
  stamp_cell(with_angel, col, row, "@")
  |> string.join("\n")
}

fn stamp_cell(
  lines: List(String),
  col: Int,
  row: Int,
  ch: String,
) -> List(String) {
  list.index_map(lines, fn(line, y) {
    case y == row {
      False -> line
      True -> stamp_col(line, col, ch)
    }
  })
}

fn stamp_col(line: String, col: Int, ch: String) -> String {
  let chars = string.to_graphemes(line)
  case col < 0 || col >= list.length(chars) {
    True -> line
    False ->
      list.index_map(chars, fn(c, i) {
        case i == col {
          True -> ch
          False -> c
        }
      })
      |> string.concat
  }
}

/// You start in map cell (11, 7) (column 11, row 7) when it is open; on a map
/// where that cell is a wall or off the map, the open cell nearest the center.
pub fn spawn_player(maze: Maze) -> Player {
  let #(sx, sy) = #(11, 7)
  case !is_solid(maze, sx, sy) {
    True -> Player(int.to_float(sx) +. 0.5, int.to_float(sy) +. 0.5, 0.0)
    False -> {
      let cx = int.to_float(maze.cols) /. 2.0
      let cy = int.to_float(maze.rows) /. 2.0
      case find_open(maze, float.truncate(cx), float.truncate(cy), 0) {
        Just(#(x, y)) ->
          Player(int.to_float(x) +. 0.5, int.to_float(y) +. 0.5, 0.0)
        Nothing -> Player(1.5, 1.5, 0.0)
      }
    }
  }
}

fn find_open(maze: Maze, x: Int, y: Int, radius: Int) -> Maybe(#(Int, Int)) {
  case radius > int.max(maze.cols, maze.rows) {
    True -> Nothing
    False ->
      case scan_ring(maze, x, y, radius) {
        Just(p) -> Just(p)
        Nothing -> find_open(maze, x, y, radius + 1)
      }
  }
}

fn scan_ring(maze: Maze, cx: Int, cy: Int, radius: Int) -> Maybe(#(Int, Int)) {
  case radius {
    0 ->
      case is_solid(maze, cx, cy) {
        False -> Just(#(cx, cy))
        True -> Nothing
      }
    _ ->
      list.find_map(ring_coords(cx, cy, radius), fn(p) {
        let #(x, y) = p
        case is_solid(maze, x, y) {
          False -> Ok(#(x, y))
          True -> Error(Nil)
        }
      })
      |> result_to_maybe
  }
}

fn result_to_maybe(r: Result(a, Nil)) -> Maybe(a) {
  case r {
    Ok(v) -> Just(v)
    Error(_) -> Nothing
  }
}

fn ring_coords(cx: Int, cy: Int, r: Int) -> List(#(Int, Int)) {
  list.flatten([
    range_map(0 - r, r, fn(dx) { #(cx + dx, cy - r) }),
    range_map(0 - r, r, fn(dx) { #(cx + dx, cy + r) }),
    range_map(0 - r + 1, r - 1, fn(dy) { #(cx - r, cy + dy) }),
    range_map(0 - r + 1, r - 1, fn(dy) { #(cx + r, cy + dy) }),
  ])
}

fn range_map(from: Int, to: Int, f: fn(Int) -> a) -> List(a) {
  range_map_loop(from, to, f, [])
}

/// Tail-recursive so large ray counts can't overflow the stack.
fn range_map_loop(from: Int, to: Int, f: fn(Int) -> a, acc: List(a)) -> List(a) {
  case from > to {
    True -> list.reverse(acc)
    False -> range_map_loop(from + 1, to, f, [f(from), ..acc])
  }
}

fn cell_at(maze: Maze, gx: Int, gy: Int) -> Cell {
  case gx < 0 || gy < 0 || gx >= maze.cols || gy >= maze.rows {
    True -> Wall
    False ->
      case list.drop(maze.cells, gy) {
        [row, ..] ->
          case list.drop(row, gx) {
            [c, ..] -> c
            [] -> Wall
          }
        [] -> Wall
      }
  }
}

/// Walls (and exits) stop lidar rays so `E` still paints green.
pub fn is_solid(maze: Maze, gx: Int, gy: Int) -> Bool {
  case cell_at(maze, gx, gy) {
    Open -> False
    Wall | Exit -> True
  }
}

/// Cell type at (`gx`, `gy`) for the local radar HUD: 0 = open, 1 = wall,
/// 2 = exit door.
pub fn cell_kind(maze: Maze, gx: Int, gy: Int) -> Int {
  case cell_at(maze, gx, gy) {
    Open -> 0
    Wall -> 1
    Exit -> 2
  }
}

/// Walls block walking, and so does the exit door while it is locked.
fn blocks_move(maze: Maze, locked: Bool, gx: Int, gy: Int) -> Bool {
  case cell_at(maze, gx, gy) {
    Wall -> True
    Exit -> locked
    Open -> False
  }
}

fn is_exit_cell(maze: Maze, gx: Int, gy: Int) -> Bool {
  case cell_at(maze, gx, gy) {
    Exit -> True
    _ -> False
  }
}

/// True when the player is standing on the exit cell.
pub fn at_exit(maze: Maze, player: Player) -> Bool {
  let #(col, row) = player_cell(player)
  is_exit_cell(maze, col, row)
}

// ── Movement ──────────────────────────────────────────────────────────────────

pub fn turn_by(player: Player, radians: Float) -> Player {
  Player(..player, angle: wrap_angle(player.angle +. radians))
}

pub fn look_mouse(player: Player, dx: Float) -> Player {
  Player(..player, angle: wrap_angle(player.angle +. dx *. mouse_sens))
}

/// Free movement relative to where you look: `forward` (W/S, -1..1) goes along
/// the view direction and `strafe` (A/D, right positive) sideways, at `distance`
/// per full-speed axis. Diagonals are normalized so they are not faster. Slides
/// along walls instead of stopping dead.
pub fn move(
  player: Player,
  maze: Maze,
  locked: Bool,
  forward: Float,
  strafe: Float,
  distance: Float,
) -> Player {
  let mag =
    float.square_root(forward *. forward +. strafe *. strafe)
    |> result.unwrap(0.0)
  let scale = case mag >. 1.0 {
    True -> 1.0 /. mag
    False -> 1.0
  }
  let f = forward *. scale *. distance
  let s = strafe *. scale *. distance
  walk(
    player,
    maze,
    locked,
    cos(player.angle) *. f -. sin(player.angle) *. s,
    sin(player.angle) *. f +. cos(player.angle) *. s,
  )
}

/// Move by the world-space offset (`dx`, `dy`), sliding along walls.
fn walk(
  player: Player,
  maze: Maze,
  locked: Bool,
  dx: Float,
  dy: Float,
) -> Player {
  let nx = player.x +. dx
  let ny = player.y +. dy
  case blocked(maze, locked, nx, ny) {
    False -> Player(..player, x: nx, y: ny)
    True ->
      case blocked(maze, locked, nx, player.y) {
        False -> Player(..player, x: nx)
        True ->
          case blocked(maze, locked, player.x, ny) {
            False -> Player(..player, y: ny)
            True -> player
          }
      }
  }
}

fn blocked(maze: Maze, locked: Bool, x: Float, y: Float) -> Bool {
  let pad = 0.18
  blocks_move(maze, locked, float.truncate(x -. pad), float.truncate(y))
  || blocks_move(maze, locked, float.truncate(x +. pad), float.truncate(y))
  || blocks_move(maze, locked, float.truncate(x), float.truncate(y -. pad))
  || blocks_move(maze, locked, float.truncate(x), float.truncate(y +. pad))
}

fn wrap_angle(a: Float) -> Float {
  let a = case float.modulo(a, tau) {
    Ok(v) -> v
    Error(_) -> a
  }
  case a <. 0.0 {
    True -> a +. tau
    False -> a
  }
}

fn perp_dist(euclid: Float, ray_angle: Float, view_angle: Float) -> Float {
  float.max(euclid *. cos(ray_angle -. view_angle), 0.08)
}

// ── Raycast ───────────────────────────────────────────────────────────────────

/// Exact grid-DDA raycast; distance is Euclidean and the hit lies on the wall face.
fn cast_ray(maze: Maze, ox: Float, oy: Float, angle: Float) -> Maybe(Hit) {
  let dx = cos(angle)
  let dy = sin(angle)
  case dda_hit(maze, ox, oy, dx, dy) {
    Nothing -> Nothing
    Just(#(t, cx, cy)) ->
      Just(Hit(t, ox +. dx *. t, oy +. dy *. t, cx, cy, is_exit_cell(maze, cx, cy)))
  }
}

// ── Scan → surface points ─────────────────────────────────────────────────────

/// Standard normal sample (Box-Muller).
fn random_normal() -> Float {
  let u1 = 1.0 -. float.random()
  let u2 = float.random()
  let radius = case float.logarithm(u1) {
    Ok(l) ->
      case float.square_root(-2.0 *. l) {
        Ok(r) -> r
        Error(_) -> 0.0
      }
    Error(_) -> 0.0
  }
  radius *. cos(tau *. u2)
}

/// Spray spread (σ, radians) for a density 0..100: low density is a wide spray,
/// high density a tight beam.
fn spray_sigma(density: Int) -> Float {
  let t = int.to_float(int.clamp(density, 0, 100)) /. 100.0
  let wide = fov /. 3.0
  let tight = 0.015
  wide +. { tight -. wide } *. t
}

/// Fire `rays` rays around the crosshair. Yaw (left-right) offsets are normally
/// distributed with a spread set by `density`, so the spray is bell-shaped
/// sideways. Pitch (up-down) offsets are uniform over the whole field of view,
/// so the roof and floor are hit as often as the walls. Rays outside the field
/// of view are dropped rather than clamped so the edges don't pile up.
pub fn scan(
  maze: Maze,
  props: Props,
  player: Player,
  existing: Cloud,
  density: Int,
  rays: Int,
) -> Cloud {
  let sigma = spray_sigma(density)
  let half_fov = fov /. 2.0
  let half_pitch = half_fov
  let fresh =
    range_map(1, rays, fn(_) {
      let yaw = random_normal() *. sigma
      let pitch = { float.random() *. 2.0 -. 1.0 } *. half_pitch
      case float.absolute_value(yaw) >. half_fov {
        True -> []
        False -> {
          shoot(maze, props, player, player.angle +. yaw, pitch, player.angle)
        }
      }
    })
    |> list.flatten
  merge_cloud(existing, fresh, props)
  |> reveal(maze, props, player, scan_cone(density))
}

/// Right-click flashlight beam: high detail at a shorter range (`flashlight_range`),
/// tighter horizontal spread (`flashlight_half_yaw`), full vertical pitch (covers
/// floor, walls, and ceiling), and full depth shading.
pub fn flashlight(
  maze: Maze,
  props: Props,
  player: Player,
  existing: Cloud,
  rays: Int,
) -> Cloud {
  let half_pitch = fov /. 2.0
  let fresh =
    range_map(1, rays, fn(_) {
      let yaw = random_normal() *. flashlight_sigma
      let pitch = { float.random() *. 2.0 -. 1.0 } *. half_pitch
      case float.absolute_value(yaw) >. flashlight_half_yaw {
        True -> []
        False ->
          shoot(maze, props, player, player.angle +. yaw, pitch, player.angle)
          |> list.filter(fn(entry) { { entry.0 }.depth <=. flashlight_range })
      }
    })
    |> list.flatten
  merge_cloud(existing, fresh, props)
  |> reveal_range(maze, props, player, flashlight_half_yaw, flashlight_range)
}

/// Where a ray with the given pitch lands: on the wall (recording its grid cell
/// so maps reveal that wall), or on the floor/ceiling if it would leave the
/// wall's height range before reaching it.
fn scan_point(
  player: Player,
  ang: Float,
  pitch: Float,
  hit: Hit,
  view: Float,
) -> #(ScanPoint, Option(#(Int, Int))) {
  let t = sin(pitch) /. cos(pitch)
  let z = eye_height +. t *. hit.distance
  case z >. wall_height || z <. 0.0 {
    False -> #(
      ScanPoint(
        hit.wx,
        hit.wy,
        z,
        perp_dist(hit.distance, ang, view),
        case hit.is_exit {
          True -> ExitDoor
          False -> Plain
        },
      ),
      Some(#(hit.cx, hit.cy)),
    )
    True -> {
      let plane = case z >. wall_height {
        True -> wall_height
        False -> 0.0
      }
      let d = float.absolute_value({ plane -. eye_height } /. t)
      #(
        ScanPoint(
          player.x +. d *. cos(ang),
          player.y +. d *. sin(ang),
          plane,
          perp_dist(d, ang, view),
          Plain,
        ),
        None,
      )
    }
  }
}

/// Standing-still scan: a horizontal line of rays spanning the whole field of
/// view at one pitch, with `progress` 0..1 moving it from the top edge of the
/// view to the bottom edge.
pub fn sweep(
  maze: Maze,
  props: Props,
  player: Player,
  existing: Cloud,
  progress: Float,
  rays: Int,
) -> Cloud {
  let half_yaw = 1.08
  let top = fov /. 2.0
  let center = top -. 2.0 *. top *. progress
  let band = 0.02
  let fresh =
    range_map(1, rays, fn(_) {
      let yaw = { float.random() *. 2.0 -. 1.0 } *. half_yaw
      let pitch = center +. { float.random() -. 0.5 } *. band
      shoot(maze, props, player, player.angle +. yaw, pitch, player.angle)
    })
    |> list.flatten
  merge_cloud(existing, fresh, props)
  |> reveal(maze, props, player, sweep_cone)
}

/// The win reveal: a full 360° sweep (uniform in yaw and pitch) that maps the
/// whole area around the player. Depths are true distances from the player.
pub fn victory_burst(
  maze: Maze,
  props: Props,
  player: Player,
  existing: Cloud,
) -> Cloud {
  let fresh =
    range_map(1, 3600, fn(_) {
      let ang = float.random() *. tau
      let pitch = { float.random() *. 2.0 -. 1.0 } *. 0.75
      shoot(maze, props, player, ang, pitch, ang)
    })
    |> list.flatten
  merge_cloud(existing, fresh, props)
}

/// Half-angle (radians) around the crosshair that a spray scan at this density
/// actually covers: a wide spray lights up a lot of the view, a tight beam only
/// what you aim at.
pub fn scan_cone(density: Int) -> Float {
  float.min(fov /. 2.0, 1.5 *. spray_sigma(density))
}

/// The standing sweep covers the whole width of the view.
pub const sweep_cone = 1.08

/// Mark every shard (and the key) that a scan covering `cone` radians either
/// side of where the player faces has landed on with nothing in the way. Only
/// marked ones are drawn.
pub fn reveal(
  cloud: Cloud,
  maze: Maze,
  props: Props,
  player: Player,
  cone: Float,
) -> Cloud {
  reveal_range(cloud, maze, props, player, cone, max_ray_dist)
}

fn reveal_range(
  cloud: Cloud,
  maze: Maze,
  props: Props,
  player: Player,
  cone: Float,
  max_dist: Float,
) -> Cloud {
  let sighted = fn(spot: #(Float, Float)) -> Bool {
    let dx = spot.0 -. player.x
    let dy = spot.1 -. player.y
    let dist = float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(0.0)
    case dist <. 0.15 || dist >. max_dist {
      True -> False
      False -> {
        let off = atan2(dy, dx) -. player.angle
        let off = atan2(sin(off), cos(off))
        let half = atan2(0.3, dist)
        case float.absolute_value(off) <=. cone +. half {
          False -> False
          True ->
            case dda_hit(maze, player.x, player.y, dx /. dist, dy /. dist) {
              Just(#(t, _, _)) -> t >=. dist -. 0.05
              Nothing -> True
            }
        }
      }
    }
  }
  let new_shards =
    list.filter(props.shards, fn(spot) {
      !list.contains(cloud.seen_shards, spot) && sighted(spot)
    })
  let key_seen = case props.key {
    Some(spot) -> cloud.seen_key || sighted(spot)
    None -> cloud.seen_key
  }
  Cloud(
    ..cloud,
    seen_shards: list.append(new_shards, cloud.seen_shards),
    seen_key: key_seen,
  )
}

/// Memory is newest-first; past the cap the oldest points fall off the end.
///
/// Scanning the angel again replaces its old trace: once a scan lands on it,
/// angel points left at spots it has since moved away from are dropped. Until
/// then the stale red stays put, exactly where it was last seen.
fn merge_cloud(
  existing: Cloud,
  fresh: List(#(ScanPoint, Option(#(Int, Int)))),
  props: Props,
) -> Cloud {
  let #(fresh_world, fresh_world_n, fresh_angel, scanned_cells) =
    list.fold(fresh, #([], 0, [], existing.scanned_cells), fn(acc, entry) {
      let #(w, wn, a, cells) = acc
      let #(p, wall_cell) = entry
      let cells = case wall_cell {
        Some(cell) -> dict.insert(cells, cell, Nil)
        None -> cells
      }
      case p.kind {
        AngelBody -> #(w, wn, [p, ..a], cells)
        _ -> #([p, ..w], wn + 1, a, cells)
      }
    })
  let total = existing.count + fresh_world_n
  let combined = list.append(fresh_world, existing.points)
  let #(points, count) = case total > max_memory_points + trim_slack {
    True -> #(list.take(combined, max_memory_points), max_memory_points)
    False -> #(combined, total)
  }
  let angel_points = case fresh_angel {
    [] -> existing.angel_points
    _ -> {
      let kept = case props.angel {
        Some(#(ax, ay)) ->
          list.filter(existing.angel_points, fn(p) {
            within(p.x -. ax, p.y -. ay, 0.45)
          })
        None -> existing.angel_points
      }
      list.append(fresh_angel, kept)
      |> list.take(max_angel_points)
    }
  }
  Cloud(..existing, points:, count:, angel_points:, scanned_cells:)
}

fn within(dx: Float, dy: Float, radius: Float) -> Bool {
  dx *. dx +. dy *. dy <=. radius *. radius
}

/// One lidar ray: the angel or key if the ray lands on their silhouette before
/// reaching a wall, otherwise whatever surface it hits.
fn shoot(
  maze: Maze,
  props: Props,
  player: Player,
  ang: Float,
  pitch: Float,
  view: Float,
) -> List(#(ScanPoint, Option(#(Int, Int)))) {
  case cast_ray(maze, player.x, player.y, ang) {
    Nothing -> []
    Just(hit) -> {
      let tan_pitch = sin(pitch) /. cos(pitch)
      case sprite_point(props, player, ang, tan_pitch, hit.distance, view) {
        Just(p) -> [#(p, None)]
        Nothing -> [scan_point(player, ang, pitch, hit, view)]
      }
    }
  }
}

fn sprite_point(
  props: Props,
  player: Player,
  ang: Float,
  tan_pitch: Float,
  wall_dist: Float,
  view: Float,
) -> Maybe(ScanPoint) {
  let try = fn(spot: Option(#(Float, Float)), sprite: sprites.Sprite, kind: Kind) {
    case spot {
      Some(#(cx, cy)) ->
        sprites.hit(sprite, cx, cy, player.x, player.y, ang, tan_pitch, eye_height)
        |> result.map(fn(h) { #(h, kind) })
      None -> Error(Nil)
    }
  }
  let best = case
    try(props.angel, sprites.angel(), AngelBody),
    try(
      case props.key_dots {
        True -> props.key
        False -> None
      },
      sprites.key(),
      KeyItem,
    )
  {
    Ok(a), Ok(k) ->
      case { a.0 }.t <=. { k.0 }.t {
        True -> Ok(a)
        False -> Ok(k)
      }
    Ok(a), Error(_) -> Ok(a)
    Error(_), Ok(k) -> Ok(k)
    Error(_), Error(_) -> Error(Nil)
  }
  case best {
    Ok(#(h, kind)) if h.t <. wall_dist ->
      Just(ScanPoint(h.x, h.y, h.z, perp_dist(h.t, ang, view), kind))
    _ -> Nothing
  }
}

// ── Render: depth-colored dots (+ crosshair) ──────────────────────────────────

/// Screen columns in the occlusion depth buffer (one cheap DDA ray each).
const depth_columns = 360
/// Horizontal half-width in canvas units (covers up to widescreen 16:9 when
/// the code pane is collapsed and the lidar canvas fills the viewport).
const screen_half_w = 960.0

/// Slack past the nearest wall so dots stored on that wall's face still draw.
const occlusion_margin = 0.06

/// Dot colors are bucketed so the canvas can batch same-color strokes: two tints
/// (white, cream) × depth levels, then rare "static" accents, then the exit.
const depth_levels = 8
/// Distance (cells) at which dots reach their darkest, coolest, smallest look.
const depth_range = 6.0
const accent_count = 5
const accent_chance = 0.03
const color_slots = 25
/// Draw layers: walls first, then the angel and key on top (nothing is hidden).
const layer_span = 100

/// With `celebrate` on, dots use the victory palette and appear as a shockwave
/// spreading outward from the player over about a second and a half.
pub fn render_frame(
  maze: Maze,
  player: Player,
  cloud: Cloud,
  props: Props,
  shard_glyph: List(Path),
  key_glyph: List(Path),
  total_shards: Int,
  nav: NavArcs,
  phone_open: Bool,
  celebrate: Bool,
  unlocked: Bool,
) -> List(Path) {
  let depths = column_depths(maze, player)
  let dots = project_dots(player, cloud, depths, celebrate, unlocked)
  let seen_shards =
    list.filter(props.shards, fn(spot) { list.contains(cloud.seen_shards, spot) })
  let seen_key = case props.key, cloud.seen_key {
    Some(spot), True -> [spot]
    _, _ -> []
  }
  let shard_shapes = case celebrate {
    True -> []
    False ->
      list.append(
        project_shards(
          player,
          seen_shards,
          shard_glyph,
          depths,
          #(195, 88, 255),
          True,
        ),
        case key_glyph {
          [] -> []
          _ ->
            project_shards(
              player,
              seen_key,
              key_glyph,
              depths,
              #(90, 200, 255),
              False,
            )
        },
      )
  }
  let phone = case phone_open && !celebrate {
    True ->
      project_phone_hud(
        maze,
        player,
        Props(..props, shards: seen_shards, key: case key_glyph {
          [] -> props.key
          _ ->
            case seen_key {
              [spot] -> Some(spot)
              _ -> None
            }
        }),
        cloud.scanned_cells,
        props.shards,
        total_shards,
        nav,
        unlocked,
      )
    False -> []
  }
  list.flatten([dots, shard_shapes, crosshair(), phone])
}

/// Glowing purple soul-shard crystals floating in the corridors (Pac-Man /
/// Dark Deception style). When `shard_glyph` (the `List(Path)` evaluated from
/// the user's Gleam `draw` function in the left code editor) is non-empty, each
/// shard renders that live Gleam drawing scaled in 3D perspective and occluded
/// by nearer walls; otherwise it falls back to a sharp wireframe diamond.
fn project_shards(
  player: Player,
  shards: List(#(Float, Float)),
  shard_glyph: List(Path),
  depths: dict.Dict(Int, Float),
  tint: #(Int, Int, Int),
  fallback: Bool,
) -> List(Path) {
  let glyph = list.take(shard_glyph, 48)
  let #(gx, gy, g_rad) = glyph_bounds(glyph)
  let c = cos(player.angle)
  let s = sin(player.angle)
  list.fold(shards, [], fn(acc, spot) {
    let dx = spot.0 -. player.x
    let dy = spot.1 -. player.y
    let forward = dx *. c +. dy *. s
    case forward <. 0.2 || forward >. max_ray_dist {
      True -> acc
      False -> {
        let sx = { dy *. c -. dx *. s } /. forward *. focal
        let sy = { eye_height -. 0.45 } /. forward *. focal
        case
          float.absolute_value(sx) >. screen_half_w
          || float.absolute_value(sy) >. 520.0
          || forward >. column_depth(depths, sx) +. occlusion_margin
        {
          True -> acc
          False -> {
            let h = float.min(float.max(6.0, 56.0 /. forward), 58.0)
            let stroke = float.min(float.max(0.9, 2.6 /. forward), 2.4)
            let dim = 1.0 -. 0.65 *. float.min(forward /. 12.0, 1.0)
            case glyph {
              [] if !fallback -> acc
              [] -> {
                let w = h *. 0.52
                let er = float.truncate(195.0 *. dim)
                let eg = float.truncate(88.0 *. dim)
                let eb = float.truncate(255.0 *. dim)
                let ir = float.truncate(125.0 *. dim)
                let ig = float.truncate(42.0 *. dim)
                let ib = float.truncate(195.0 *. dim)
                let cr = float.truncate(235.0 *. dim)
                let cg = float.truncate(190.0 *. dim)
                let cb = float.truncate(255.0 *. dim)
                let top = Point(sx, sy -. h)
                let bot = Point(sx, sy +. h)
                let left = Point(sx -. w, sy)
                let right = Point(sx +. w, sy)
                let mid = Point(sx, sy)
                let edge = fn(a, b, r, g, bl, th) {
                  Path(ColorLine(a, b, r, g, bl), 0.0, 0.0, th)
                }
                [
                  edge(top, right, er, eg, eb, stroke),
                  edge(right, bot, er, eg, eb, stroke),
                  edge(bot, left, er, eg, eb, stroke),
                  edge(left, top, er, eg, eb, stroke),
                  edge(top, bot, ir, ig, ib, stroke *. 0.6),
                  edge(left, right, ir, ig, ib, stroke *. 0.6),
                  edge(mid, Point(sx +. 0.01, sy), cr, cg, cb, stroke *. 1.4),
                  ..acc
                ]
              }
              _ -> {
                let scale = h /. g_rad
                let map_pt = fn(p: Point) {
                  Point(sx +. { p.x -. gx } *. scale, sy +. { p.y -. gy } *. scale)
                }
                let pr = float.truncate(int.to_float(tint.0) *. dim)
                let pg = float.truncate(int.to_float(tint.1) *. dim)
                let pb = float.truncate(int.to_float(tint.2) *. dim)
                list.fold(glyph, acc, fn(inner, path) {
                  let projected = case path.shape {
                    Line(a, b) -> ColorLine(map_pt(a), map_pt(b), pr, pg, pb)
                    ColorLine(a, b, r, g, bl) ->
                      ColorLine(
                        map_pt(a),
                        map_pt(b),
                        float.truncate(int.to_float(r) *. dim),
                        float.truncate(int.to_float(g) *. dim),
                        float.truncate(int.to_float(bl) *. dim),
                      )
                    Circle(center, rad) ->
                      ColorCircle(map_pt(center), rad *. scale, pr, pg, pb)
                    ColorCircle(center, rad, r, g, bl) ->
                      ColorCircle(
                        map_pt(center),
                        rad *. scale,
                        float.truncate(int.to_float(r) *. dim),
                        float.truncate(int.to_float(g) *. dim),
                        float.truncate(int.to_float(bl) *. dim),
                      )
                  }
                  [Path(projected, 0.0, 0.0, stroke), ..inner]
                })
              }
            }
          }
        }
      }
    }
  })
}

/// Center `(cx, cy)` and half-extent `radius` of a user's `List(Path)` glyph so
/// any Gleam drawing scales cleanly into a 3D shard crystal.
fn glyph_bounds(paths: List(Path)) -> #(Float, Float, Float) {
  let #(min_x, max_x, min_y, max_y, any) =
    list.fold(paths, #(1.0e9, -1.0e9, 1.0e9, -1.0e9, False), fn(acc, path) {
      let #(x0, x1, y0, y1, _) = acc
      case path.shape {
        Line(a, b) | ColorLine(a, b, _, _, _) -> #(
          float.min(x0, float.min(a.x, b.x)),
          float.max(x1, float.max(a.x, b.x)),
          float.min(y0, float.min(a.y, b.y)),
          float.max(y1, float.max(a.y, b.y)),
          True,
        )
        Circle(c, r) | ColorCircle(c, r, _, _, _) -> #(
          float.min(x0, c.x -. r),
          float.max(x1, c.x +. r),
          float.min(y0, c.y -. r),
          float.max(y1, c.y +. r),
          True,
        )
      }
    })
  case any {
    False -> #(0.0, 0.0, 1.0)
    True -> {
      let cx = { min_x +. max_x } /. 2.0
      let cy = { min_y +. max_y } /. 2.0
      let rad = float.max(
        float.max({ max_x -. min_x } /. 2.0, { max_y -. min_y } /. 2.0),
        1.0,
      )
      #(cx, cy, rad)
    }
  }
}

/// 3D handheld Dark Deception-style local radar phone drawn purely with canvas
/// `ColorLine` and `ColorCircle` paths. Tilted in 3D perspective in the lower
/// right of the view; displays only a small ~4-cell local radius around the
/// player, rotated so "up" on the phone screen is the direction you face.
fn project_phone_hud(
  maze: Maze,
  player: Player,
  props: Props,
  scanned_cells: dict.Dict(#(Int, Int), Nil),
  all_shards: List(#(Float, Float)),
  total_shards: Int,
  nav: NavArcs,
  unlocked: Bool,
) -> List(Path) {
  let remaining_shards = list.length(all_shards)
  let pt = fn(u: Float, v: Float, w: Float) -> Point {
    phone_project(u, v, w)
  }
  let seg = fn(u1, v1, w1, u2, v2, w2, r, g, b, th) -> Path {
    Path(ColorLine(pt(u1, v1, w1), pt(u2, v2, w2), r, g, b), 0.0, 0.0, th)
  }

  // 1. Extruded 3D chassis back + side thickness (w = 0 front, w = 0.16 back)
  let chassis_back =
    range_map(0, 26, fn(i) {
      let v = -1.32 +. int.to_float(i) *. { 2.64 /. 26.0 }
      seg(-0.98, v, 0.16, 0.98, v, 0.16, 16, 12, 28, 12.0)
    })
  let chassis_edges = [
    // Back outline
    seg(-0.98, -1.32, 0.16, 0.98, -1.32, 0.16, 54, 42, 86, 2.5),
    seg(0.98, -1.32, 0.16, 0.98, 1.32, 0.16, 54, 42, 86, 2.5),
    seg(0.98, 1.32, 0.16, -0.98, 1.32, 0.16, 54, 42, 86, 2.5),
    seg(-0.98, 1.32, 0.16, -0.98, -1.32, 0.16, 54, 42, 86, 2.5),
    // Depth struts connecting front corners to back corners
    seg(-0.98, -1.32, 0.0, -0.98, -1.32, 0.16, 78, 58, 122, 2.5),
    seg(0.98, -1.32, 0.0, 0.98, -1.32, 0.16, 78, 58, 122, 2.5),
    seg(0.98, 1.32, 0.0, 0.98, 1.32, 0.16, 78, 58, 122, 2.5),
    seg(-0.98, 1.32, 0.0, -0.98, 1.32, 0.16, 78, 58, 122, 2.5),
  ]

  // 2. Front opaque phone body & dark purple radar screen backing
  let screen_fill =
    range_map(0, 30, fn(i) {
      let v = -1.3 +. int.to_float(i) *. { 2.6 /. 30.0 }
      seg(-0.96, v, 0.0, 0.96, v, 0.0, 14, 7, 26, 11.5)
    })
  let bezel = [
    // Outer metallic phone frame
    seg(-0.98, -1.32, 0.0, 0.98, -1.32, 0.0, 122, 92, 185, 3.2),
    seg(0.98, -1.32, 0.0, 0.98, 1.32, 0.0, 122, 92, 185, 3.2),
    seg(0.98, 1.32, 0.0, -0.98, 1.32, 0.0, 122, 92, 185, 3.2),
    seg(-0.98, 1.32, 0.0, -0.98, -1.32, 0.0, 122, 92, 185, 3.2),
    // Inner glowing screen border
    seg(-0.86, -1.06, 0.0, 0.86, -1.06, 0.0, 172, 76, 255, 1.8),
    seg(0.86, -1.06, 0.0, 0.86, 1.04, 0.0, 172, 76, 255, 1.8),
    seg(0.86, 1.04, 0.0, -0.86, 1.04, 0.0, 172, 76, 255, 1.8),
    seg(-0.86, 1.04, 0.0, -0.86, -1.06, 0.0, 172, 76, 255, 1.8),
    // Top speaker bar & bottom home indicator
    seg(-0.22, -1.2, 0.0, 0.22, -1.2, 0.0, 70, 56, 102, 3.0),
    seg(-0.28, 1.19, 0.0, 0.28, 1.19, 0.0, 110, 86, 160, 2.6),
    // Front camera lens
    Path(ColorCircle(pt(0.36, -1.2, 0.0), 3.0, 95, 70, 155), 0.0, 0.0, 2.0),
  ]

  // 3. Local-area radar (radius = 4.0 cells), rotated so up (-v) = player facing
  let radar_v0 = -0.1
  let radar_r = 0.74
  let world_r = 4.0
  let scale = radar_r /. world_r
  let c = cos(player.angle)
  let s = sin(player.angle)
  let to_uv = fn(wx: Float, wy: Float) -> #(Float, Float) {
    let dx = wx -. player.x
    let dy = wy -. player.y
    let forward = dx *. c +. dy *. s
    let side = dy *. c -. dx *. s
    #(side *. scale, radar_v0 -. forward *. scale)
  }
  let in_radar = fn(wx: Float, wy: Float) -> Bool {
    let dx = wx -. player.x
    let dy = wy -. player.y
    dx *. dx +. dy *. dy <=. { world_r -. 0.15 } *. { world_r -. 0.15 }
  }

  // Concentric circular radar range rings projected onto the 3D screen
  let rings =
    list.append(
      phone_ring(0.0, radar_v0, radar_r, 28, 175, 82, 255, 1.8),
      phone_ring(0.0, radar_v0, radar_r *. 0.5, 22, 115, 52, 175, 1.1),
    )

  // Dark Deception-style directional arcs on the outer radar rim:
  // smoothed world-space angles from BFS corridor pathing, converted live to
  // the phone's facing-relative rim angle so camera turns stay instant while
  // corridor direction changes glide smoothly.
  let to_rim = fn(world_ang: Float) -> Float {
    let rel = world_ang -. player.angle
    atan2(0.0 -. cos(rel), sin(rel))
  }
  let shard_arc = case nav.shard {
    Some(ang) -> {
      let a = to_rim(ang)
      list.append(
        phone_arc(0.0, radar_v0, radar_r +. 0.032, a, 0.34, 10, 232, 95, 255, 4.2),
        phone_arc(0.0, radar_v0, radar_r +. 0.058, a, 0.24, 6, 170, 55, 230, 2.0),
      )
    }
    None -> []
  }
  let key_arc = case nav.key {
    Some(ang) -> {
      let a = to_rim(ang)
      list.append(
        phone_arc(0.0, radar_v0, radar_r +. 0.068, a, 0.28, 10, 75, 215, 255, 4.2),
        phone_arc(0.0, radar_v0, radar_r +. 0.092, a, 0.18, 6, 40, 145, 225, 2.0),
      )
    }
    None -> []
  }
  let exit_arc = case nav.exit {
    Some(ang) -> {
      let a = to_rim(ang)
      list.append(
        phone_arc(0.0, radar_v0, radar_r +. 0.036, a, 0.36, 10, 60, 255, 130, 4.4),
        phone_arc(0.0, radar_v0, radar_r +. 0.064, a, 0.24, 6, 30, 185, 85, 2.0),
      )
    }
    None -> []
  }

  // Scanned exit door within [-4, 4] cells of player (no walls)
  let pcx = float.truncate(player.x)
  let pcy = float.truncate(player.y)
  let offs = [-4, -3, -2, -1, 0, 1, 2, 3, 4]
  let walls =
    list.flat_map(offs, fn(dy) {
      let row = pcy + dy
      list.flat_map(offs, fn(dx) {
        let col = pcx + dx
        let kind = cell_kind(maze, col, row)
        // Walls never show on the phone; only the (scanned) exit door does.
        case kind == 2 && dict.has_key(scanned_cells, #(col, row)) {
          False -> []
          True -> {
            let x0 = int.to_float(col)
            let y0 = int.to_float(row)
            case in_radar(x0 +. 0.5, y0 +. 0.5) {
              False -> []
              True -> {
                let #(u0, v0) = to_uv(x0 +. 0.08, y0 +. 0.08)
                let #(u1, v1) = to_uv(x0 +. 0.92, y0 +. 0.08)
                let #(u2, v2) = to_uv(x0 +. 0.92, y0 +. 0.92)
                let #(u3, v3) = to_uv(x0 +. 0.08, y0 +. 0.92)
                let #(r, g, b) = case kind, unlocked {
                  2, True -> #(45, 255, 125)
                  2, False -> #(195, 72, 255)
                  _, _ -> #(145, 58, 225)
                }
                [
                  seg(u0, v0, 0.0, u1, v1, 0.0, r, g, b, 2.0),
                  seg(u1, v1, 0.0, u2, v2, 0.0, r, g, b, 2.0),
                  seg(u2, v2, 0.0, u3, v3, 0.0, r, g, b, 2.0),
                  seg(u3, v3, 0.0, u0, v0, 0.0, r, g, b, 2.0),
                  seg(u0, v0, 0.0, u2, v2, 0.0, r / 2, g / 2, b / 2, 1.6),
                ]
              }
            }
          }
        }
      })
    })

  // Uncollected purple shards inside the local radar
  let radar_shards =
    list.flat_map(props.shards, fn(spot) {
      case in_radar(spot.0, spot.1) {
        False -> []
        True -> {
          let #(u, v) = to_uv(spot.0, spot.1)
          let d = 0.042
          [
            seg(u, v -. d, 0.0, u +. d *. 0.75, v, 0.0, 232, 130, 255, 2.0),
            seg(u +. d *. 0.75, v, 0.0, u, v +. d, 0.0, 232, 130, 255, 2.0),
            seg(u, v +. d, 0.0, u -. d *. 0.75, v, 0.0, 232, 130, 255, 2.0),
            seg(u -. d *. 0.75, v, 0.0, u, v -. d, 0.0, 232, 130, 255, 2.0),
          ]
        }
      }
    })

  // Blue key blip (if uncollected and within local radar)
  let radar_key = case unlocked, props.key {
    False, Some(#(kx, ky)) ->
      case in_radar(kx, ky) {
        True -> {
          let #(u, v) = to_uv(kx, ky)
          [
            Path(ColorCircle(pt(u, v, 0.0), 4.5, 90, 200, 255), 0.0, 0.0, 2.6),
          ]
        }
        False -> []
      }
    _, _ -> []
  }

  // Player directional chevron fixed at the radar center, pointing UP
  let player_arrow = [
    seg(0.0, radar_v0 -. 0.085, 0.0, 0.06, radar_v0 +. 0.06, 0.0, 255, 232, 102, 2.4),
    seg(0.0, radar_v0 -. 0.085, 0.0, -0.06, radar_v0 +. 0.06, 0.0, 255, 232, 102, 2.4),
    seg(-0.06, radar_v0 +. 0.06, 0.0, 0.0, radar_v0 +. 0.025, 0.0, 255, 232, 102, 1.8),
    seg(0.06, radar_v0 +. 0.06, 0.0, 0.0, radar_v0 +. 0.025, 0.0, 255, 232, 102, 1.8),
  ]

  // Shard progress bar along the bottom of the phone screen
  let collected = int.max(0, total_shards - remaining_shards)
  let frac = case total_shards > 0 {
    True -> float.min(1.0, int.to_float(collected) /. int.to_float(total_shards))
    False -> 0.0
  }
  let bar_end = -0.72 +. 1.44 *. frac
  let progress_bar = case collected > 0 {
    True -> [
      seg(-0.72, 0.86, 0.0, 0.72, 0.86, 0.0, 48, 24, 72, 4.0),
      seg(-0.72, 0.86, 0.0, bar_end, 0.86, 0.0, 195, 88, 255, 4.0),
    ]
    False -> [seg(-0.72, 0.86, 0.0, 0.72, 0.86, 0.0, 48, 24, 72, 4.0)]
  }

  list.flatten([
    chassis_back,
    chassis_edges,
    screen_fill,
    bezel,
    rings,
    shard_arc,
    key_arc,
    exit_arc,
    walls,
    radar_shards,
    radar_key,
    player_arrow,
    progress_bar,
  ])
}

/// Project a point `(u, v, w)` on the handheld 3D phone into canvas coordinates.
/// Tilted so the screen faces UP toward the player (top farther, bottom closer)
/// and slightly inward from the lower-right foreground.
fn phone_project(u: Float, v: Float, w: Float) -> Point {
  // Yaw around Y (~18 deg inward toward player)
  let cy = 0.9511
  let sy = 0.309
  let x1 = u *. cy +. w *. sy
  let z1 = 0.0 -. u *. sy +. w *. cy
  // Pitch around X (~-26 deg: top tilts away, bottom closer -> screen faces UP)
  let cx = 0.8988
  let sx = -0.4384
  let y2 = v *. cx -. z1 *. sx
  let z2 = v *. sx +. z1 *. cx
  // Slight natural hand roll (~-3 deg)
  let cr = 0.9986
  let sr = -0.0523
  let x3 = x1 *. cr -. y2 *. sr
  let y3 = x1 *. sr +. y2 *. cr
  // Place toward the lower-right edge and perspective-project
  let cam_x = x3 *. 0.42 +. 0.96
  let cam_y = y3 *. 0.42 +. 0.44
  let cam_z = z2 *. 0.42 +. 1.82
  Point(cam_x /. cam_z *. focal, cam_y /. cam_z *. focal)
}

fn phone_ring(
  cu: Float,
  cv: Float,
  radius: Float,
  steps: Int,
  r: Int,
  g: Int,
  b: Int,
  thickness: Float,
) -> List(Path) {
  range_map(0, steps - 1, fn(i) {
    let a0 = int.to_float(i) /. int.to_float(steps) *. tau
    let a1 = int.to_float(i + 1) /. int.to_float(steps) *. tau
    let p0 = phone_project(cu +. cos(a0) *. radius, cv +. sin(a0) *. radius, 0.0)
    let p1 = phone_project(cu +. cos(a1) *. radius, cv +. sin(a1) *. radius, 0.0)
    Path(ColorLine(p0, p1, r, g, b), 0.0, 0.0, thickness)
  })
}

/// Directional arc along the radar rim centered at `center_angle` spanning
/// `+-half_span` radians, plus a small outward tip at the center (Dark
/// Deception style).
fn phone_arc(
  cu: Float,
  cv: Float,
  radius: Float,
  center_angle: Float,
  half_span: Float,
  steps: Int,
  r: Int,
  g: Int,
  b: Int,
  thickness: Float,
) -> List(Path) {
  let start = center_angle -. half_span
  let step = { 2.0 *. half_span } /. int.to_float(steps)
  let segs =
    range_map(0, steps - 1, fn(i) {
      let a0 = start +. int.to_float(i) *. step
      let a1 = start +. int.to_float(i + 1) *. step
      let p0 = phone_project(cu +. cos(a0) *. radius, cv +. sin(a0) *. radius, 0.0)
      let p1 = phone_project(cu +. cos(a1) *. radius, cv +. sin(a1) *. radius, 0.0)
      Path(ColorLine(p0, p1, r, g, b), 0.0, 0.0, thickness)
    })
  let tip_base =
    phone_project(
      cu +. cos(center_angle) *. radius,
      cv +. sin(center_angle) *. radius,
      0.0,
    )
  let tip_out =
    phone_project(
      cu +. cos(center_angle) *. { radius +. 0.045 },
      cv +. sin(center_angle) *. { radius +. 0.045 },
      0.0,
    )
  [Path(ColorLine(tip_base, tip_out, r, g, b), 0.0, 0.0, thickness), ..segs]
}

/// Closest point by walking distance (BFS steps), breaking ties by Euclidean
/// distance.
fn nearest_by_path(
  dist: dict.Dict(#(Int, Int), Int),
  player: Player,
  points: List(#(Float, Float)),
) -> Option(#(Float, Float)) {
  list.fold(points, #(None, 999_999, 1.0e18), fn(acc, pt) {
    let #(_, best_steps, best_d2) = acc
    let steps = dict.get(dist, cell_of(pt)) |> result.unwrap(999_999)
    let dx = pt.0 -. player.x
    let dy = pt.1 -. player.y
    let d2 = dx *. dx +. dy *. dy
    case steps < best_steps || { steps == best_steps && d2 <. best_d2 } {
      True -> #(Some(pt), steps, d2)
      False -> acc
    }
  }).0
}

/// First corridor waypoint along the shortest walkable path from `me` to
/// `target`, using BFS distances rooted at `me`.
fn path_next_step(
  dist: dict.Dict(#(Int, Int), Int),
  me: #(Int, Int),
  target: #(Float, Float),
) -> #(Float, Float) {
  let goal = cell_of(target)
  case goal == me {
    True -> target
    False ->
      case dict.get(dist, goal) {
        Ok(steps) if steps > 0 -> center(backtrack_step(dist, goal, steps))
        _ -> target
      }
  }
}

fn backtrack_step(
  dist: dict.Dict(#(Int, Int), Int),
  cur: #(Int, Int),
  steps: Int,
) -> #(Int, Int) {
  case steps <= 1 {
    True -> cur
    False ->
      case lowest_neighbor(dist, cur, steps) {
        Ok(prev) -> backtrack_step(dist, prev, steps - 1)
        Error(_) -> cur
      }
  }
}

/// Next corridor waypoint leading to the nearest exit door cell (`E`).
/// Because `E` is solid in `distances`, we route to its closest reachable
/// walkable neighbor, then straight into `E` once standing next to it.
fn exit_waypoint(
  maze: Maze,
  dist: dict.Dict(#(Int, Int), Int),
  me: #(Int, Int),
) -> Option(#(Float, Float)) {
  let best =
    range_map(0, maze.rows - 1, fn(row) {
      range_map(0, maze.cols - 1, fn(col) { #(col, row) })
    })
    |> list.flatten
    |> list.fold(#(None, 999_999), fn(acc, cell) {
      case is_exit_cell(maze, cell.0, cell.1) {
        False -> acc
        True ->
          list.fold(neighbors(cell), acc, fn(inner, nb) {
            let #(_, best_steps) = inner
            case dict.get(dist, nb) {
              Ok(steps) if steps < best_steps -> #(Some(#(cell, nb)), steps)
              _ -> inner
            }
          })
      }
    })
  case best.0 {
    None -> None
    Some(#(exit_cell, adj_cell)) ->
      case adj_cell == me {
        True -> Some(center(exit_cell))
        False -> Some(path_next_step(dist, me, center(adj_cell)))
      }
  }
}

/// Visible dots only (in front, on screen, not hidden behind a nearer wall),
/// sorted far → near and grouped by color and size. A plain fold keeps culled
/// dots allocation-free, which matters with hundreds of thousands of points.
fn project_dots(
  player: Player,
  cloud: Cloud,
  depths: dict.Dict(Int, Float),
  celebrate: Bool,
  unlocked: Bool,
) -> List(Path) {
  let c = cos(player.angle)
  let s = sin(player.angle)
  let cleared = angel_surround(player, cloud.angel_points, depths)
  let nothing_cleared = dict.is_empty(cleared)
  let add = fn(acc, p: ScanPoint) {
    let dx = p.x -. player.x
    let dy = p.y -. player.y
    let forward = dx *. c +. dy *. s
    case forward <. 0.12 || forward >. max_ray_dist {
      True -> acc
      False -> {
        let sx = { dy *. c -. dx *. s } /. forward *. focal
        let sy = { eye_height -. p.z } /. forward *. focal
        case
          float.absolute_value(sx) >. screen_half_w
          || float.absolute_value(sy) >. 520.0
          || forward >. column_depth(depths, sx) +. occlusion_margin
          || {
            !nothing_cleared
            && p.kind != AngelBody
            && p.kind != KeyItem
            && in_angel_surround(cleared, p, sx, sy, forward)
          }
        {
          True -> acc
          False -> {
            let actor = !celebrate && p.kind != Plain && p.kind != ExitDoor
            let size_level = case actor {
              // The angel and key are drawn bigger so they stand out.
              True ->
                float.round(
                  float.min(float.max(1.8, 12.0 /. forward), 12.0) *. 2.0,
                )
              False ->
                float.round(
                  float.min(float.max(0.8, 8.0 /. forward), 9.0) *. 2.0,
                )
            }
            let slot = case celebrate {
              True -> win_slot(p)
              False -> color_slot(p, unlocked, forward)
            }
            let start = case celebrate {
              True -> shock_start(dx, dy)
              False -> 0.0
            }
            // The sort key packs layer, size and color; start rides along per dot.
            let dot = #(
              { case actor {
                  True -> 2 * layer_span
                  False -> 0
                } + size_level }
                * color_slots
                + slot,
              sx,
              sy,
              start,
            )
            [dot, ..acc]
          }
        }
      }
    }
  }
  list.fold(cloud.points, [], add)
  |> list.fold(cloud.angel_points, _, add)
  |> list.sort(fn(a, b) { int.compare(a.0, b.0) })
  |> list.map(fn(entry) {
    let #(key, sx, sy, start) = entry
    // Half-size dots (quarter-pixel steps instead of half-pixel steps).
    let size = int.to_float({ key / color_slots } % layer_span) /. 4.0
    let #(r, g, b) = case celebrate {
      True -> win_color(key % color_slots)
      False -> slot_color(key % color_slots)
    }
    // A near-zero-length line with round caps draws as a dot.
    Path(
      ColorLine(Point(sx, sy), Point(sx +. 0.01, sy), r, g, b),
      start,
      start,
      size,
    )
  })
}

/// A diminishing aura around the angel. The screen is cut into `surround_cell`
/// px cells; cells holding angel dots are the core (strength 1), and the aura
/// spreads `aura_rings` cells outward, weakening each ring. Each cell keeps the
/// nearest depth of the angel there and the aura strength.
fn angel_surround(
  player: Player,
  points: List(ScanPoint),
  depths: dict.Dict(Int, Float),
) -> dict.Dict(Int, #(Float, Float)) {
  let c = cos(player.angle)
  let s = sin(player.angle)
  let core =
    list.fold(points, dict.new(), fn(acc, p) {
      case p.kind {
        AngelBody -> {
          let dx = p.x -. player.x
          let dy = p.y -. player.y
          let forward = dx *. c +. dy *. s
          case forward <. 0.12 || forward >. max_ray_dist {
            True -> acc
            False -> {
              let sx = { dy *. c -. dx *. s } /. forward *. focal
              let sy = { eye_height -. p.z } /. forward *. focal
              case
                float.absolute_value(sx) >. screen_half_w
                || float.absolute_value(sy) >. 520.0
                || forward >. column_depth(depths, sx) +. occlusion_margin
              {
                True -> acc
                False -> {
                  let cx = float.floor(sx /. surround_cell) |> float.truncate
                  let cy = float.floor(sy /. surround_cell) |> float.truncate
                  let key = surround_key(cx, cy)
                  case dict.get(acc, key) {
                    Ok(#(known, _)) if known <=. forward -> acc
                    _ -> dict.insert(acc, key, #(forward, 1.0))
                  }
                }
              }
            }
          }
        }
        _ -> acc
      }
    })
  let frontier =
    list.map(dict.to_list(core), fn(entry) {
      let #(key, #(forward, _)) = entry
      #(key / 1000 - 200, key % 1000 - 200, forward)
    })
  spread_aura(core, frontier, 1)
}

/// Ring `ring` of the aura: every empty neighbor of the previous ring.
fn spread_aura(
  cells: dict.Dict(Int, #(Float, Float)),
  frontier: List(#(Int, Int, Float)),
  ring: Int,
) -> dict.Dict(Int, #(Float, Float)) {
  case ring > aura_rings || frontier == [] {
    True -> cells
    False -> {
      let strength =
        float.power(
          1.0 -. int.to_float(ring) /. int.to_float(aura_rings + 1),
          1.6,
        )
        |> result.unwrap(0.0)
      let #(next_cells, next_frontier) =
        list.fold(frontier, #(cells, []), fn(acc, cell) {
          let #(known, queue) = acc
          let #(cx, cy, forward) = cell
          list.fold(aura_offsets, #(known, queue), fn(inner, offset) {
            let #(k, q) = inner
            let nx = cx + offset.0
            let ny = cy + offset.1
            let key = surround_key(nx, ny)
            case dict.has_key(k, key) {
              True -> inner
              False -> #(dict.insert(k, key, #(forward, strength)), [
                #(nx, ny, forward),
                ..q
              ])
            }
          })
        })
      spread_aura(next_cells, next_frontier, ring + 1)
    }
  }
}

const aura_offsets = [
  #(-1, -1),
  #(0, -1),
  #(1, -1),
  #(-1, 0),
  #(1, 0),
  #(-1, 1),
  #(0, 1),
  #(1, 1),
]

/// Cell size (px) and how many cells the aura reaches: 5 x 14 = 70 px, about
/// four times the earlier hard halo.
const surround_cell = 14.0
const aura_rings = 5

fn surround_key(cx: Int, cy: Int) -> Int {
  { cx + 200 } * 1000 + { cy + 200 }
}

/// Wall dots behind or level with the angel are thinned out by the aura: at the
/// core all of them go, and the farther from the angel, the fewer are removed,
/// so the dots fade back in gradually instead of stopping at a hard edge.
fn in_angel_surround(
  cleared: dict.Dict(Int, #(Float, Float)),
  p: ScanPoint,
  sx: Float,
  sy: Float,
  forward: Float,
) -> Bool {
  let cx = float.floor(sx /. surround_cell) |> float.truncate
  let cy = float.floor(sy /. surround_cell) |> float.truncate
  case dict.get(cleared, surround_key(cx, cy)) {
    Ok(#(angel_forward, strength)) ->
      forward >=. angel_forward -. 0.3 && grain(p, 3.7) <. strength
    Error(_) -> False
  }
}

fn column_of(sx: Float) -> Int {
  int.clamp(
    float.truncate(
      { sx +. screen_half_w }
      *. int.to_float(depth_columns)
      /. { 2.0 *. screen_half_w },
    ),
    0,
    depth_columns - 1,
  )
}

fn column_depth(depths: dict.Dict(Int, Float), sx: Float) -> Float {
  case dict.get(depths, column_of(sx)) {
    Ok(d) -> d
    Error(_) -> max_ray_dist
  }
}

/// Forward distance to the nearest wall in each screen column. Each column keeps
/// the farthest of itself and its neighbours so dots near a wall's silhouette
/// edge aren't hidden by column rounding.
fn column_depths(maze: Maze, player: Player) -> dict.Dict(Int, Float) {
  let fx = cos(player.angle)
  let fy = sin(player.angle)
  let raw =
    range_map(0, depth_columns - 1, fn(i) {
      let sx =
        { int.to_float(i) +. 0.5 }
        *. { 2.0 *. screen_half_w }
        /. int.to_float(depth_columns)
        -. screen_half_w
      let k = sx /. focal
      #(i, wall_depth(maze, player.x, player.y, fx -. fy *. k, fy +. fx *. k))
    })
    |> dict.from_list
  dict.map_values(raw, fn(i, d) {
    let left = result_or(dict.get(raw, i - 1), d)
    let right = result_or(dict.get(raw, i + 1), d)
    float.max(d, float.max(left, right))
  })
}

fn result_or(r: Result(Float, Nil), fallback: Float) -> Float {
  case r {
    Ok(v) -> v
    Error(_) -> fallback
  }
}

/// Forward depth of the nearest wall along (dx, dy). The direction's forward
/// component is 1, so the ray parameter at the hit is the forward distance.
fn wall_depth(maze: Maze, px: Float, py: Float, dx: Float, dy: Float) -> Float {
  case dda_hit(maze, px, py, dx, dy) {
    Just(#(t, _, _)) -> t
    Nothing -> max_ray_dist
  }
}

/// Grid DDA: ray parameter and cell of the first solid cell along (dx, dy).
fn dda_hit(
  maze: Maze,
  px: Float,
  py: Float,
  dx: Float,
  dy: Float,
) -> Maybe(#(Float, Int, Int)) {
  let mx = float.truncate(px)
  let my = float.truncate(py)
  let #(step_x, side_x, delta_x) = dda_axis(px, mx, dx)
  let #(step_y, side_y, delta_y) = dda_axis(py, my, dy)
  dda_loop(maze, mx, my, step_x, step_y, side_x, side_y, delta_x, delta_y)
}

fn dda_axis(p: Float, m: Int, d: Float) -> #(Int, Float, Float) {
  case d <. 0.0, d >. 0.0 {
    True, _ -> {
      let delta = -1.0 /. d
      #(-1, { p -. int.to_float(m) } *. delta, delta)
    }
    _, True -> {
      let delta = 1.0 /. d
      #(1, { int.to_float(m) +. 1.0 -. p } *. delta, delta)
    }
    _, _ -> #(0, 1.0e30, 1.0e30)
  }
}

fn dda_loop(
  maze: Maze,
  mx: Int,
  my: Int,
  step_x: Int,
  step_y: Int,
  side_x: Float,
  side_y: Float,
  delta_x: Float,
  delta_y: Float,
) -> Maybe(#(Float, Int, Int)) {
  let #(t, nx, ny, nside_x, nside_y) = case side_x <. side_y {
    True -> #(side_x, mx + step_x, my, side_x +. delta_x, side_y)
    False -> #(side_y, mx, my + step_y, side_x, side_y +. delta_y)
  }
  case t >. max_ray_dist {
    True -> Nothing
    False ->
      case is_solid(maze, nx, ny) {
        True -> Just(#(t, nx, ny))
        False ->
          dda_loop(maze, nx, ny, step_x, step_y, nside_x, nside_y, delta_x, delta_y)
      }
  }
}

/// Stable per-point noise in [0, 1), so each dot keeps its grain color.
fn grain(p: ScanPoint, salt: Float) -> Float {
  let v =
    sin(p.x *. 12.9898 +. p.y *. 78.233 +. p.z *. 37.719 +. salt) *. 43_758.5453
  v -. float.floor(v)
}

/// Slots 21-24: locked door (blue), open door (green), key (light blue), angel (red).
fn color_slot(p: ScanPoint, unlocked: Bool, dist: Float) -> Int {
  case p.kind {
    ExitDoor ->
      case unlocked {
        True -> 22
        False -> 21
      }
    KeyItem -> 23
    AngelBody -> 24
    Plain -> {
      let h = grain(p, 0.0)
      case h <. accent_chance {
        True ->
          2 * depth_levels
          + int.min(float.truncate(h /. accent_chance *. 5.0), accent_count - 1)
        False -> {
          let tint = case grain(p, 1.7) <. 0.5 {
            True -> 0
            False -> 1
          }
          let level =
            float.round(
              float.min(dist /. depth_range, 1.0) *. int.to_float(depth_levels - 1),
            )
          tint * depth_levels + level
        }
      }
    }
  }
}

/// White and cream dots dimming with depth, a few VHS-style accents, green exit.
fn slot_color(slot: Int) -> #(Int, Int, Int) {
  case slot {
    21 -> #(175, 58, 255)
    22 -> #(40, 255, 110)
    23 -> #(120, 200, 255)
    24 -> #(255, 30, 30)
    _ -> body_color(slot)
  }
}

fn body_color(slot: Int) -> #(Int, Int, Int) {
  case slot >= 2 * depth_levels {
    True ->
      case slot - 2 * depth_levels {
        0 -> #(255, 60, 70)
        1 -> #(60, 235, 255)
        2 -> #(240, 70, 230)
        3 -> #(80, 110, 255)
        4 -> #(255, 215, 70)
        _ -> #(40, 255, 110)
      }
    False -> {
      let #(r, g, b) = case slot < depth_levels {
        True -> #(255.0, 252.0, 244.0)
        False -> #(255.0, 234.0, 196.0)
      }
      let t =
        int.to_float(slot % depth_levels) /. int.to_float(depth_levels - 1)
      // Far dots fade hard and shift cool (blue holds on longest).
      let dim = 1.0 -. 0.97 *. t
      let cool = 1.0 -. 0.85 *. t
      #(
        float.truncate(r *. dim),
        float.truncate(g *. dim),
        float.truncate(b *. cool),
      )
    }
  }
}

/// Reveal time (tenths of a second) for a dot `dx`, `dy` from the player: an
/// outward shockwave. Octagonal distance estimate avoids a square root per dot.
fn shock_start(dx: Float, dy: Float) -> Float {
  let ax = float.absolute_value(dx)
  let ay = float.absolute_value(dy)
  let dist = float.max(ax, ay) +. 0.41 *. float.min(ax, ay)
  dist *. 0.8
}

/// Victory palette slots: 0-5 greens (near → far), 6 gold, 7 white, 8 mint.
fn win_slot(p: ScanPoint) -> Int {
  case p.kind {
    ExitDoor -> 6
    _ -> {
      let h = grain(p, 0.0)
      case h <. 0.06 {
        True -> 6
        False ->
          case h <. 0.12 {
            True -> 7
            False ->
              case h <. 0.2 {
                True -> 8
                False -> float.round(float.min(p.depth /. 14.0, 1.0) *. 5.0)
              }
          }
      }
    }
  }
}

fn win_color(slot: Int) -> #(Int, Int, Int) {
  case slot {
    6 -> #(255, 220, 90)
    7 -> #(255, 255, 255)
    8 -> #(190, 255, 215)
    n -> {
      let t = int.to_float(n) /. 5.0
      #(
        float.truncate(120.0 *. { 1.0 -. t } +. 25.0 *. t),
        float.truncate(255.0 *. { 1.0 -. t } +. 150.0 *. t),
        float.truncate(165.0 *. { 1.0 -. t } +. 85.0 *. t),
      )
    }
  }
}

fn crosshair() -> List(Path) {
  [
    Path(ColorLine(Point(-8.0, 0.0), Point(8.0, 0.0), 90, 90, 100), 0.0, 0.0, 1.2),
    Path(ColorLine(Point(0.0, -8.0), Point(0.0, 8.0), 90, 90, 100), 0.0, 0.0, 1.2),
  ]
}

// ── World: key, angel, door ───────────────────────────────────────────────────

/// Angel speed in cells per second (85% of 4.0; the player walks at 2.2).
const angel_speed = 3.4

/// The angel strikes from this far away (in cells), as long as nothing blocks
/// the way and you aren't looking at it.
const angel_catch_radius = 4.0

/// Steps from (`sx`, `sy`) to every walkable cell (breadth-first). The exit is
/// not walkable here, so nothing but the player ever stands on it.
fn distances(maze: Maze, sx: Int, sy: Int) -> dict.Dict(#(Int, Int), Int) {
  bfs_loop(maze, [#(sx, sy)], dict.from_list([#(#(sx, sy), 0)]))
}

fn bfs_loop(
  maze: Maze,
  frontier: List(#(Int, Int)),
  seen: dict.Dict(#(Int, Int), Int),
) -> dict.Dict(#(Int, Int), Int) {
  case frontier {
    [] -> seen
    _ -> {
      let #(next, seen_next) =
        list.fold(frontier, #([], seen), fn(acc, cell) {
          let #(queue, known) = acc
          let steps = dict.get(known, cell) |> result.unwrap(0)
          list.fold(neighbors(cell), #(queue, known), fn(inner, nb) {
            let #(q, k) = inner
            case is_solid(maze, nb.0, nb.1) || dict.has_key(k, nb) {
              True -> inner
              False -> #([nb, ..q], dict.insert(k, nb, steps + 1))
            }
          })
        })
      bfs_loop(maze, next, seen_next)
    }
  }
}

fn neighbors(cell: #(Int, Int)) -> List(#(Int, Int)) {
  let #(x, y) = cell
  [#(x + 1, y), #(x - 1, y), #(x, y + 1), #(x, y - 1)]
}

fn center(cell: #(Int, Int)) -> #(Float, Float) {
  #(int.to_float(cell.0) +. 0.5, int.to_float(cell.1) +. 0.5)
}

fn cell_of(spot: #(Float, Float)) -> #(Int, Int) {
  #(float.truncate(spot.0), float.truncate(spot.1))
}

/// Where the key and the weeping angel stand. The map text decides: `K` marks
/// the key and `A` the angel. With only one marker, the other goes in a
/// neighboring cell; with neither, the key is hidden about 60% of the way along
/// the longest walk from the spawn, in a corridor that continues past it, and
/// the angel stands in the next cell: the key sits right in front of the angel,
/// which faces you as you come. Tiny maps with no such spot get neither (and an
/// unlocked door).
pub fn place_props(text: String, maze: Maze, player: Player) -> Props {
  let key = find_marker(text, ["K", "k"])
  let angel = find_marker(text, ["A", "a"])
  let start = player_cell(player)
  let dist = distances(maze, start.0, start.1)
  let #(key, angel) = case key, angel {
    Some(_), Some(_) -> #(key, angel)
    Some(k), None -> #(Some(k), open_neighbor(dist, cell_of(k), True))
    None, Some(a) -> #(open_neighbor(dist, cell_of(a), False), Some(a))
    None, None -> auto_props(dist)
  }
  let shards = scatter_shards(dist, start, key, angel)
  Props(key:, angel:, shards:, key_dots: True)
}

/// Scatter purple shards Pac-Man style across reachable corridor cells: one per
/// odd/odd maze cell (with a checkerboard fallback for custom maps), skipping
/// the player's spawn, the key, and the angel.
fn scatter_shards(
  dist: dict.Dict(#(Int, Int), Int),
  start: #(Int, Int),
  key: Option(#(Float, Float)),
  angel: Option(#(Float, Float)),
) -> List(#(Float, Float)) {
  let skip = fn(cell) {
    cell == start
    || case key {
      Some(k) -> cell_of(k) == cell
      None -> False
    }
    || case angel {
      Some(a) -> cell_of(a) == cell
      None -> False
    }
  }
  let cells = dict.keys(dist) |> list.filter(fn(c) { !skip(c) })
  let odd = list.filter(cells, fn(c) { c.0 % 2 == 1 && c.1 % 2 == 1 })
  let chosen = case odd {
    [] -> list.filter(cells, fn(c) { { c.0 + c.1 } % 2 == 0 })
    _ -> odd
  }
  list.map(chosen, center)
}

/// Remove any purple shards within pickup reach of the player. Returns the
/// remaining shards and how many were picked up this frame.
pub fn collect_shards(
  player: Player,
  shards: List(#(Float, Float)),
) -> #(List(#(Float, Float)), Int) {
  list.fold(shards, #([], 0), fn(acc, spot) {
    let #(rest, count) = acc
    case near(player, spot, 0.48) {
      True -> #(rest, count + 1)
      False -> #([spot, ..rest], count)
    }
  })
}

/// First `K`/`A`-style marker in the map text, as the center of its cell.
fn find_marker(text: String, markers: List(String)) -> Option(#(Float, Float)) {
  string.split(text, "\n")
  |> list.index_map(fn(line, row) {
    string.to_graphemes(line)
    |> list.index_map(fn(ch, col) { #(ch, col, row) })
  })
  |> list.flatten
  |> list.find(fn(entry) { list.contains(markers, entry.0) })
  |> result.map(fn(entry) { center(#(entry.1, entry.2)) })
  |> option.from_result
}

/// A walkable cell next to `cell`, preferring one farther from (or closer to)
/// the spawn.
fn open_neighbor(
  dist: dict.Dict(#(Int, Int), Int),
  cell: #(Int, Int),
  farther: Bool,
) -> Option(#(Float, Float)) {
  neighbors(cell)
  |> list.filter(fn(nb) { dict.has_key(dist, nb) })
  |> list.sort(fn(a, b) {
    let da = dict.get(dist, a) |> result.unwrap(0)
    let db = dict.get(dist, b) |> result.unwrap(0)
    case farther {
      True -> int.compare(db, da)
      False -> int.compare(da, db)
    }
  })
  |> list.first
  |> result.map(center)
  |> option.from_result
}

fn auto_props(
  dist: dict.Dict(#(Int, Int), Int),
) -> #(Option(#(Float, Float)), Option(#(Float, Float))) {
  let farthest = dict.fold(dist, 0, fn(m, _, d) { int.max(m, d) })
  let goal = farthest * 3 / 5
  let ranked =
    dict.to_list(dist)
    |> list.filter(fn(entry) { entry.1 >= 3 })
    |> list.sort(fn(a, b) {
      let da = int.absolute_value(a.1 - goal)
      let db = int.absolute_value(b.1 - goal)
      case int.compare(da, db) {
        order.Eq ->
          case int.compare({ a.0 }.1, { b.0 }.1) {
            order.Eq -> int.compare({ a.0 }.0, { b.0 }.0)
            other -> other
          }
        other -> other
      }
    })
  let found =
    list.find_map(ranked, fn(entry) {
      let #(cell, d) = entry
      list.find(neighbors(cell), fn(nb) { dict.get(dist, nb) == Ok(d + 1) })
      |> result.map(fn(nb) { #(cell, nb) })
    })
  case found {
    Ok(#(key_cell, angel_cell)) ->
      #(Some(center(key_cell)), Some(center(angel_cell)))
    Error(_) -> #(None, None)
  }
}

/// Where `spot` is relative to where you look: `pan` from -1 (hard left) to 1
/// (hard right), and whether it is behind you.
pub fn bearing(player: Player, spot: #(Float, Float)) -> #(Float, Bool) {
  let dx = spot.0 -. player.x
  let dy = spot.1 -. player.y
  let c = cos(player.angle)
  let s = sin(player.angle)
  let forward = dx *. c +. dy *. s
  // Same sign convention as the screen: positive is to the right.
  let side = dy *. c -. dx *. s
  let dist = float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(1.0)
  let pan = case dist <. 0.01 {
    True -> 0.0
    False -> side /. dist
  }
  #(pan, forward <. 0.0)
}

/// Distance in cells from the player to `spot`.
pub fn distance_to(player: Player, spot: #(Float, Float)) -> Float {
  let dx = spot.0 -. player.x
  let dy = spot.1 -. player.y
  float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(999.0)
}

/// True when `spot` is within `radius` of the player.
pub fn near(player: Player, spot: #(Float, Float), radius: Float) -> Bool {
  within(spot.0 -. player.x, spot.1 -. player.y, radius)
}

/// The angel is observed when it is inside your view (its body counts, not just
/// its center) with nothing in the way. An observed angel is frozen stone.
pub fn angel_observed(maze: Maze, player: Player, angel: #(Float, Float)) -> Bool {
  let dx = angel.0 -. player.x
  let dy = angel.1 -. player.y
  let forward = dx *. cos(player.angle) +. dy *. sin(player.angle)
  let side = dy *. cos(player.angle) -. dx *. sin(player.angle)
  let dist = float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(0.0)
  case dist <. 0.01 {
    True -> True
    False ->
      case
        forward >. 0.0
        && float.absolute_value(side) -. 0.3 <=. { focal_slope() *. forward }
      {
        False -> False
        True ->
          case dda_hit(maze, player.x, player.y, dx /. dist, dy /. dist) {
            Just(#(t, _, _)) -> t >. dist
            Nothing -> True
          }
      }
  }
}

/// Tangent of half the field of view (the canvas is 1000 wide at `focal`).
fn focal_slope() -> Float {
  500.0 /. focal
}

/// The angel caught you: it is within striking distance, with a clear line to
/// you, and you are not looking at it.
pub fn angel_caught(maze: Maze, player: Player, angel: #(Float, Float)) -> Bool {
  near(player, angel, angel_catch_radius)
  && clear_line(maze, player, angel)
  && !angel_observed(maze, player, angel)
}

/// True when no wall lies between the player and `spot`.
fn clear_line(maze: Maze, player: Player, spot: #(Float, Float)) -> Bool {
  let dx = spot.0 -. player.x
  let dy = spot.1 -. player.y
  let dist = float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(0.0)
  case dist <. 0.01 {
    True -> True
    False ->
      case dda_hit(maze, player.x, player.y, dx /. dist, dy /. dist) {
        Just(#(t, _, _)) -> t >. dist
        Nothing -> True
      }
  }
}

/// One frame of angel behavior. While observed it does not move at all.
/// Otherwise, once awake (the caller wakes it when you take the key), it walks
/// the shortest path toward the player. So after you grab the key it stays
/// frozen until you look away. Returns whether it is awake, and its new position.
pub fn angel_update(
  maze: Maze,
  player: Player,
  angel: #(Float, Float),
  awake: Bool,
  dt: Float,
) -> #(Bool, #(Float, Float)) {
  case angel_observed(maze, player, angel) {
    True -> #(awake, angel)
    False -> {
      let me = player_cell(player)
      let dist = distances(maze, me.0, me.1)
      let here = cell_of(angel)
      let steps = dict.get(dist, here) |> result.unwrap(999)
      case awake {
        False -> #(False, angel)
        True -> {
          let target = case here == me {
            True -> #(player.x, player.y)
            False ->
              case lowest_neighbor(dist, here, steps) {
                Ok(cell) -> center(cell)
                Error(_) -> angel
              }
          }
          #(True, move_toward(angel, target, angel_speed *. dt))
        }
      }
    }
  }
}

/// The neighboring cell closest to the player, if it is closer than `steps`.
fn lowest_neighbor(
  dist: dict.Dict(#(Int, Int), Int),
  cell: #(Int, Int),
  steps: Int,
) -> Result(#(Int, Int), Nil) {
  list.fold(neighbors(cell), Error(Nil), fn(best, nb) {
    case dict.get(dist, nb) {
      Ok(d) if d < steps ->
        case best {
          Ok(b) ->
            case dict.get(dist, b) {
              Ok(bd) if bd <= d -> best
              _ -> Ok(nb)
            }
          Error(_) -> Ok(nb)
        }
      _ -> best
    }
  })
}

fn move_toward(
  from: #(Float, Float),
  to: #(Float, Float),
  step: Float,
) -> #(Float, Float) {
  let dx = to.0 -. from.0
  let dy = to.1 -. from.1
  let len = float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(0.0)
  case len <=. step || len <. 0.0001 {
    True -> to
    False -> #(from.0 +. dx /. len *. step, from.1 +. dy /. len *. step)
  }
}

/// Forget the key's scan points once it has been picked up.
pub fn drop_key_points(cloud: Cloud) -> Cloud {
  let kept = list.filter(cloud.points, fn(p) { p.kind != KeyItem })
  Cloud(..cloud, points: kept, count: list.length(kept))
}

/// The caught scene: turn the player to face the angel, set it in front of them
/// (as close as a wall allows, about 0.6 cells) and return its whole silhouette
/// as red points, so the screen fills with a dotted angel. Returns the new
/// player, the angel's new spot, and the points.
pub fn caught_view(
  maze: Maze,
  player: Player,
  angel: #(Float, Float),
) -> #(Player, #(Float, Float), Cloud) {
  let dx = angel.0 -. player.x
  let dy = angel.1 -. player.y
  let facing = atan2(dy, dx)
  let ux = cos(facing)
  let uy = sin(facing)
  let room = case dda_hit(maze, player.x, player.y, ux, uy) {
    Just(#(t, _, _)) -> t -. 0.12
    Nothing -> 0.6
  }
  let dist = float.max(float.min(0.6, room), 0.3)
  let spot = #(player.x +. ux *. dist, player.y +. uy *. dist)
  // Sideways axis of the billboard, as in `sprites.hit`.
  let wx = 0.0 -. uy
  let wy = ux
  let points =
    sprites.solid_points(sprites.angel(), 2)
    |> list.map(fn(uz) {
      let #(u, z) = uz
      ScanPoint(spot.0 +. u *. wx, spot.1 +. u *. wy, z, dist, AngelBody)
    })
  #(
    Player(..player, angle: facing),
    spot,
    Cloud(..empty_cloud(), angel_points: points),
  )
}
