//// Billboard sprites for the lidar maze: the weeping angel (ASCII-art silhouette traced
//// from the statue image) and the blue key. A sprite is a vertical flat mask
//// that always faces the player; a lidar ray hits it where the mask is filled.

import gleam/float
import gleam/int
import gleam/list
import gleam/result
import gleam/string

@external(javascript, "./render_ffi.mjs", "cos")
fn cos(x: Float) -> Float

@external(javascript, "./render_ffi.mjs", "sin")
fn sin(x: Float) -> Float

pub type Sprite {
  /// `rows` is the mask, top row first; `#` is solid. It spans `half_w` either
  /// side of the sprite's center and `z_bottom`..`z_top` in height.
  Sprite(rows: List(String), half_w: Float, z_bottom: Float, z_top: Float)
}

/// Where a ray met a sprite: distance along the ray, then x, y, z of the hit.
pub type SpriteHit {
  SpriteHit(t: Float, x: Float, y: Float, z: Float)
}

/// Silhouette of the weeping angel (wings, hands over face, robe, plinth),
/// traced from the reference photo.
const angel_rows = [
  ".............##.............",
  "............####............",
  "............####............",
  "...#####....#####...#####...",
  "..#######...#####...#####...",
  "..#######...#####..######...",
  ".#########..#####.########..",
  ".##########.####..########..",
  ".##########################.",
  ".##########################.",
  ".##########################.",
  "##################..########",
  "##################.#########",
  "############################",
  "############################",
  "############################",
  "############################",
  ".###########################",
  ".###########################",
  ".###########################",
  ".#######.##########.#######.",
  ".#######..#########..######.",
  ".#######..#########..######.",
  "..######.##########..######.",
  "..#####..##########..#####..",
  "..#####..##########..#####..",
  "...################..####...",
  "...################..####...",
  "....################..##....",
  ".....###############..#.....",
  "........############........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".........###########........",
  ".......################.....",
  ".....###################....",
  ".....#################......",
  ".....##################.....",
  ".....##################.....",
  ".....###################....",
  ".....##################.....",
  ".....##################.....",
  "......###############.......",
  ".........##########.........",
]

const key_rows = [
  "..######..",
  ".########.",
  ".###..###.",
  ".##....##.",
  ".###..###.",
  ".########.",
  "..######..",
  "...####...",
  "...###....",
  "...###....",
  "...####...",
  "...###....",
  "...####...",
  "...###....",
]

pub fn angel() -> Sprite {
  Sprite(rows: angel_rows, half_w: 0.23, z_bottom: 0.02, z_top: 0.92)
}

pub fn key() -> Sprite {
  Sprite(rows: key_rows, half_w: 0.13, z_bottom: 0.12, z_top: 0.52)
}

/// Intersect a ray with a sprite centered at (`cx`, `cy`) that faces the viewer
/// at (`px`, `py`). `ang` is the ray's yaw; `tan_pitch` its slope; `eye` the eye
/// height. Returns the hit only when the ray lands on a solid part of the mask.
pub fn hit(
  sprite: Sprite,
  cx: Float,
  cy: Float,
  px: Float,
  py: Float,
  ang: Float,
  tan_pitch: Float,
  eye: Float,
) -> Result(SpriteHit, Nil) {
  let dx = cx -. px
  let dy = cy -. py
  let dist = float.square_root(dx *. dx +. dy *. dy) |> result.unwrap(0.0)
  case dist <. 0.05 {
    True -> Error(Nil)
    False -> {
      let nx = dx /. dist
      let ny = dy /. dist
      let rx = cos(ang)
      let ry = sin(ang)
      let denom = rx *. nx +. ry *. ny
      case denom <. 0.05 {
        True -> Error(Nil)
        False -> {
          let t = dist /. denom
          // Sideways offset from the sprite's center along the sprite plane.
          let u = t *. { ry *. nx -. rx *. ny }
          let z = eye +. tan_pitch *. t
          case
            float.absolute_value(u) <=. sprite.half_w
            && z >=. sprite.z_bottom
            && z <=. sprite.z_top
          {
            False -> Error(Nil)
            True ->
              case solid_at(sprite, u, z) {
                True -> Ok(SpriteHit(t, px +. rx *. t, py +. ry *. t, z))
                False -> Error(Nil)
              }
          }
        }
      }
    }
  }
}

fn solid_at(sprite: Sprite, u: Float, z: Float) -> Bool {
  let height = list.length(sprite.rows)
  let width = case sprite.rows {
    [first, ..] -> string.length(first)
    [] -> 0
  }
  let col =
    float.truncate({ u +. sprite.half_w } /. { 2.0 *. sprite.half_w } *. int.to_float(width))
    |> int.clamp(0, width - 1)
  let row =
    float.truncate(
      { sprite.z_top -. z }
      /. { sprite.z_top -. sprite.z_bottom }
      *. int.to_float(height),
    )
    |> int.clamp(0, height - 1)
  case list.drop(sprite.rows, row) {
    [line, ..] -> string.slice(line, col, 1) == "#"
    [] -> False
  }
}

/// Every solid part of the mask as (sideways offset, height) pairs, with each
/// mask cell split into `n` x `n` samples so the silhouette fills in densely.
pub fn solid_points(sprite: Sprite, n: Int) -> List(#(Float, Float)) {
  let height = list.length(sprite.rows)
  let width = case sprite.rows {
    [first, ..] -> string.length(first)
    [] -> 0
  }
  let step = 1.0 /. int.to_float(n)
  let subs = list.index_map(list.repeat(0, n), fn(_, i) { i })
  list.index_map(sprite.rows, fn(line, row) {
    string.to_graphemes(line)
    |> list.index_map(fn(ch, col) { #(ch, col) })
    |> list.filter(fn(entry) { entry.0 == "#" })
    |> list.flat_map(fn(entry) {
      list.flat_map(subs, fn(sr) {
        list.map(subs, fn(sc) {
          let u =
            { int.to_float(entry.1) +. { int.to_float(sc) +. 0.5 } *. step }
            /. int.to_float(width)
          let v =
            { int.to_float(row) +. { int.to_float(sr) +. 0.5 } *. step }
            /. int.to_float(height)
          #(
            { u *. 2.0 -. 1.0 } *. sprite.half_w,
            sprite.z_top -. v *. { sprite.z_top -. sprite.z_bottom },
          )
        })
      })
    })
  })
  |> list.flatten
}
