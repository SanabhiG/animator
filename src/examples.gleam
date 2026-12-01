//// The drawings that a browser with no saved library starts with: each one's
//// name and source. Every preset includes comments explaining the app and
//// defines both `shard` and `key` functions for the Lidar Maze game.

pub const all = [
  #(
    "pac_man",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't see code or don't want to write any — click Play (▶)
// below the canvas (or press L) to jump straight into the maze!
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click or Space
// to scan, M toggles your 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
// Your Gleam interpreter runs these functions to shape the 3D objects in the maze:
//   - draw(shape_slider)  -> preview shown before you hit Play
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key you need to unlock the exit (appears when scanned)
//
// PRESET: Pac-Man shards + Arcade Cherry key.
fn draw(shape_slider: Int) -> List(Path) {
  shard(shape_slider)
}

// shard: a chomping yellow Pac-Man whose mouth opens and closes as you turn.
fn shard(shape_slider: Int) -> List(Path) {
  let mouth = 40 + { shape_slider % 20 } * 6
  [
    Path(ColorCircle(Point(0, 0), 220, 255, 220, 40), 0, 10, 4),
    Path(ColorLine(Point(0, 0), Point(210, 0 - mouth), 255, 220, 40), 4, 14, 4),
    Path(ColorLine(Point(0, 0), Point(210, mouth), 255, 220, 40), 4, 14, 4),
    Path(ColorCircle(Point(30, -105), 24, 255, 255, 180), 8, 18, 3),
    Path(ColorCircle(Point(270, 0), 22, 255, 240, 160), 10, 20, 3),
  ]
}

// key: classic red arcade cherries joined by a green stem.
fn key(shape_slider: Int) -> List(Path) {
  let sway = { shape_slider % 10 } * 4 - 20
  [
    Path(ColorCircle(Point(-110, 120), 95, 255, 55, 85), 0, 10, 4),
    Path(ColorCircle(Point(110, 140), 95, 255, 55, 85), 4, 14, 4),
    Path(ColorLine(Point(-100, 25), Point(sway, -190), 80, 235, 110), 8, 18, 3),
    Path(ColorLine(Point(100, 45), Point(sway, -190), 80, 235, 110), 10, 20, 3),
    Path(ColorLine(Point(sway, -190), Point(sway + 95, -240), 110, 255, 130), 14, 24, 3),
  ]
}
",
  ),
  #(
    "maze_props",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (only appears when scanned)
//   - key(shape_slider)   -> shape of the key (only appears when scanned)
//
// PRESET: Faceted purple crystal shards + Blue skeleton key.
fn draw(shape_slider: Int) -> List(Path) {
  shard(shape_slider)
}

// shard: a faceted purple diamond crystal; its width shifts as you look around.
fn shard(shape_slider: Int) -> List(Path) {
  let w = 130 + shape_slider / 2
  let top = Point(0, -260)
  let bot = Point(0, 260)
  let left = Point(0 - w, 0)
  let right = Point(w, 0)
  [
    Path(ColorLine(top, right, 200, 95, 255), 0, 8, 3),
    Path(ColorLine(right, bot, 200, 95, 255), 4, 12, 3),
    Path(ColorLine(bot, left, 200, 95, 255), 8, 16, 3),
    Path(ColorLine(left, top, 200, 95, 255), 12, 20, 3),
    Path(ColorLine(top, bot, 130, 48, 210), 14, 24, 2),
    Path(ColorLine(left, right, 130, 48, 210), 14, 24, 2),
  ]
}

// key: a classic blue skeleton key (ring head, shaft, and two teeth).
fn key(shape_slider: Int) -> List(Path) {
  [
    Path(ColorCircle(Point(0, -150), 90, 90, 200, 255), 0, 10, 3),
    Path(ColorLine(Point(0, -60), Point(0, 260), 90, 200, 255), 6, 16, 3),
    Path(ColorLine(Point(0, 180), Point(110, 180), 90, 200, 255), 12, 20, 3),
    Path(ColorLine(Point(0, 250), Point(80, 250), 90, 200, 255), 16, 24, 3),
  ]
}
",
  ),
  #(
    "glitch_eye",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key (appears when scanned)
//
// PRESET (weird combo): All-Seeing Eye shards + Wireframe Skull key.
fn draw(shape_slider: Int) -> List(Path) {
  shard(shape_slider)
}

// shard: a watching eye whose slit pupil dilates as you turn.
fn shard(shape_slider: Int) -> List(Path) {
  let pupil = 18 + { shape_slider % 25 } * 2
  [
    Path(ColorLine(Point(-260, 0), Point(-110, -135), 220, 80, 255), 0, 8, 3),
    Path(ColorLine(Point(-110, -135), Point(110, -135), 220, 80, 255), 3, 11, 3),
    Path(ColorLine(Point(110, -135), Point(260, 0), 220, 80, 255), 6, 14, 3),
    Path(ColorLine(Point(260, 0), Point(110, 135), 220, 80, 255), 9, 17, 3),
    Path(ColorLine(Point(110, 135), Point(-110, 135), 220, 80, 255), 12, 20, 3),
    Path(ColorLine(Point(-110, 135), Point(-260, 0), 220, 80, 255), 15, 23, 3),
    Path(ColorCircle(Point(0, 0), 95, 255, 70, 175), 16, 26, 3),
    Path(ColorCircle(Point(0, 0), pupil, 255, 230, 255), 18, 28, 3),
    Path(ColorLine(Point(0, -75), Point(0, 75), 255, 230, 255), 20, 30, 2),
  ]
}

// key: a neon-cyan wireframe skull floating in the dark.
fn key(shape_slider: Int) -> List(Path) {
  [
    Path(ColorCircle(Point(0, -60), 170, 90, 225, 255), 0, 10, 3),
    Path(ColorCircle(Point(-65, -70), 38, 255, 90, 140), 4, 14, 3),
    Path(ColorCircle(Point(65, -70), 38, 255, 90, 140), 4, 14, 3),
    Path(ColorLine(Point(0, -20), Point(-22, 25), 90, 225, 255), 8, 16, 2),
    Path(ColorLine(Point(0, -20), Point(22, 25), 90, 225, 255), 8, 16, 2),
    Path(ColorLine(Point(-105, 85), Point(-85, 210), 90, 225, 255), 10, 20, 3),
    Path(ColorLine(Point(105, 85), Point(85, 210), 90, 225, 255), 10, 20, 3),
    Path(ColorLine(Point(-85, 210), Point(85, 210), 90, 225, 255), 12, 22, 3),
    Path(ColorLine(Point(-40, 155), Point(-40, 210), 90, 225, 255), 14, 24, 2),
    Path(ColorLine(Point(0, 155), Point(0, 210), 90, 225, 255), 14, 24, 2),
    Path(ColorLine(Point(40, 155), Point(40, 210), 90, 225, 255), 14, 24, 2),
  ]
}
",
  ),
  #(
    "string_art",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key (appears when scanned)
//
// PRESET (weird combo): 4-quadrant String Art shards + Starburst Compass key.
fn draw(shape_slider: Int) -> List(Path) {
  let n = 8 + shape_slider / 10
  list.flatten([
    quadrant(1, 1, n, 0),
    quadrant(-1, 1, n, n + 1),
    quadrant(-1, -1, n, { n + 1 } * 2),
    quadrant(1, -1, n, { n + 1 } * 3),
  ])
}

// shard: woven string-art star suspended in the corridor.
fn shard(shape_slider: Int) -> List(Path) {
  let n = 8
  list.flatten([
    quadrant(1, 1, n, 0),
    quadrant(-1, 1, n, n + 1),
    quadrant(-1, -1, n, { n + 1 } * 2),
    quadrant(1, -1, n, { n + 1 } * 3),
  ])
}

// key: a glowing cyan starburst compass whose inner ring pulses as you turn.
fn key(shape_slider: Int) -> List(Path) {
  let r = 65 + { shape_slider % 25 } * 3
  [
    Path(ColorCircle(Point(0, 0), 210, 70, 210, 255), 0, 10, 3),
    Path(ColorCircle(Point(0, 0), r, 170, 245, 255), 4, 14, 3),
    Path(ColorLine(Point(0, -270), Point(0, 270), 90, 225, 255), 6, 16, 3),
    Path(ColorLine(Point(-270, 0), Point(270, 0), 90, 225, 255), 6, 16, 3),
    Path(ColorLine(Point(-180, -180), Point(180, 180), 255, 220, 110), 10, 20, 2),
    Path(ColorLine(Point(-180, 180), Point(180, -180), 255, 220, 110), 10, 20, 2),
  ]
}

fn quadrant(sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {
  strings(0, sx, sy, n, base)
}

fn strings(i: Int, sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {
  case i > n {
    True -> []
    False -> {
      let a = Point(sx * 420 * i / n, 0)
      let b = Point(0, sy * 420 * { n - i } / n)
      let t = { base + i } * 2
      [Path(Line(a, b), t, t + 8, 2), ..strings(i + 1, sx, sy, n, base)]
    }
  }
}
",
  ),
  #(
    "fan",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key (appears when scanned)
//
// PRESET (weird combo): Hand-Fan shards + Royal Crown key.
fn draw(shape_slider: Int) -> List(Path) {
  fan(30, Point(-200, -200))
}

// shard: 24 fanning lines radiating from one corner.
fn shard(shape_slider: Int) -> List(Path) {
  fan(24, Point(-200, -200))
}

// key: a geometric gold-and-cyan crown with three floating jewels.
fn key(shape_slider: Int) -> List(Path) {
  [
    Path(ColorLine(Point(-220, 140), Point(220, 140), 255, 210, 75), 0, 8, 4),
    Path(ColorLine(Point(-220, 140), Point(-240, -110), 255, 210, 75), 4, 12, 3),
    Path(ColorLine(Point(-240, -110), Point(-95, 10), 255, 210, 75), 6, 14, 3),
    Path(ColorLine(Point(-95, 10), Point(0, -180), 255, 210, 75), 8, 16, 3),
    Path(ColorLine(Point(0, -180), Point(95, 10), 255, 210, 75), 10, 18, 3),
    Path(ColorLine(Point(95, 10), Point(240, -110), 255, 210, 75), 12, 20, 3),
    Path(ColorLine(Point(240, -110), Point(220, 140), 255, 210, 75), 14, 22, 3),
    Path(ColorCircle(Point(0, -210), 26, 90, 220, 255), 16, 24, 3),
    Path(ColorCircle(Point(-240, -140), 22, 90, 220, 255), 16, 24, 3),
    Path(ColorCircle(Point(240, -140), 22, 90, 220, 255), 16, 24, 3),
  ]
}

// fan builds n lines from one point to n endpoints, recursing until n == 0.
fn fan(n: Int, start: Point) -> List(Path) {
  case n > 0 {
    True -> [Path(Line(start, Point(n * 10, 200)), 0, 30, 3), ..fan(n - 1, start)]
    False -> []
  }
}
",
  ),
  #(
    "square_spiral",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key (appears when scanned)
//
// PRESET (weird combo): Square Spiral shards + Neon Hourglass key.
fn draw(shape_slider: Int) -> List(Path) {
  let turns = 20 + shape_slider / 4
  spiral(Point(0, 0), Point(1, 0), 0, turns)
}

// shard: a recursive square labyrinth spiral.
fn shard(shape_slider: Int) -> List(Path) {
  let turns = 18 + shape_slider / 8
  spiral(Point(0, 0), Point(1, 0), 0, turns)
}

// key: a glowing blue hourglass with falling sand.
fn key(shape_slider: Int) -> List(Path) {
  let grain = -90 + { shape_slider % 20 } * 9
  [
    Path(ColorLine(Point(-180, -230), Point(180, -230), 90, 210, 255), 0, 8, 4),
    Path(ColorLine(Point(-180, 230), Point(180, 230), 90, 210, 255), 0, 8, 4),
    Path(ColorLine(Point(-160, -230), Point(160, 230), 120, 225, 255), 4, 14, 3),
    Path(ColorLine(Point(160, -230), Point(-160, 230), 120, 225, 255), 4, 14, 3),
    Path(ColorCircle(Point(0, grain), 22, 255, 220, 95), 10, 20, 3),
    Path(ColorLine(Point(-90, 170), Point(90, 170), 255, 220, 95), 12, 22, 3),
  ]
}

fn spiral(p: Point, d: Point, i: Int, n: Int) -> List(Path) {
  case i == n {
    True -> []
    False -> {
      let len = { i / 2 + 1 } * 24
      let q = Point(p.x + d.x * len, p.y + d.y * len)
      [
        Path(Line(p, q), i * 3, i * 3 + 3, 3),
        ..spiral(q, Point(0 - d.y, d.x), i + 1, n)
      ]
    }
  }
}
",
  ),
  #(
    "tree",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key (appears when scanned)
//
// PRESET (weird combo): Fractal Tree shards + Solar Eclipse key.
fn draw(shape_slider: Int) -> List(Path) {
  let depth = 4 + shape_slider / 20
  branch(Point(0, 420), Point(0, -220), 0, depth)
}

// shard: a glowing recursive branching tree.
fn shard(shape_slider: Int) -> List(Path) {
  branch(Point(0, 320), Point(0, -180), 0, 4)
}

// key: a golden solar eclipse with radiating sunbeams.
fn key(shape_slider: Int) -> List(Path) {
  let shift = { shape_slider % 15 } * 4 - 30
  [
    Path(ColorCircle(Point(0, 0), 150, 255, 195, 65), 0, 10, 4),
    Path(ColorCircle(Point(shift, -15), 115, 70, 170, 255), 4, 14, 3),
    Path(ColorLine(Point(0, -260), Point(0, -175), 255, 220, 100), 8, 16, 3),
    Path(ColorLine(Point(0, 175), Point(0, 260), 255, 220, 100), 8, 16, 3),
    Path(ColorLine(Point(-260, 0), Point(-175, 0), 255, 220, 100), 10, 18, 3),
    Path(ColorLine(Point(175, 0), Point(260, 0), 255, 220, 100), 10, 18, 3),
    Path(ColorLine(Point(-185, -185), Point(-125, -125), 255, 220, 100), 12, 20, 3),
    Path(ColorLine(Point(125, 125), Point(185, 185), 255, 220, 100), 12, 20, 3),
    Path(ColorLine(Point(-185, 185), Point(-125, 125), 255, 220, 100), 14, 22, 3),
    Path(ColorLine(Point(125, -125), Point(185, -185), 255, 220, 100), 14, 22, 3),
  ]
}

fn branch(p: Point, d: Point, level: Int, depth: Int) -> List(Path) {
  case level == depth {
    True -> []
    False -> {
      let q = Point(p.x + d.x, p.y + d.y)
      let left = Point({ d.x - d.y } / 2, { d.y + d.x } / 2)
      let right = Point({ d.x + d.y } / 2, { d.y - d.x } / 2)
      [
        Path(Line(p, q), level * 4, level * 4 + 4, depth - level),
        ..list.append(
          branch(q, left, level + 1, depth),
          branch(q, right, level + 1, depth),
        )
      ]
    }
  }
}
",
  ),
  #(
    "colored_orbits",
    "// WHAT THIS IS: the Gleam code editor for the Lidar Maze game.
// Don't panic if you don't want to code — click Play (▶) or press L to start.
// Controls: W/S/A/D move, Shift sprints, mouse/arrows look, hold click/Space
// to scan, M opens the 3D radar phone.
//
// HOW THIS CODE CONNECTS TO THE GAME:
//   - draw(shape_slider)  -> preview shown outside the maze
//   - shard(shape_slider) -> shape of every collectible shard (appears when scanned)
//   - key(shape_slider)   -> shape of the key (appears when scanned)
//
// PRESET (weird combo): Colored Orbit shards + Radioactive Atom key.
fn draw(shape_slider: Int) -> List(Path) {
  let n = 4 + shape_slider / 20
  orbits(n, 40, 0)
}

// shard: concentric rainbow-tinted orbital rings.
fn shard(shape_slider: Int) -> List(Path) {
  let n = 4 + shape_slider / 25
  orbits(n, 40, 0)
}

// key: a glowing cyan atom with crossed electron shells.
fn key(shape_slider: Int) -> List(Path) {
  let e = 130 + { shape_slider % 20 } * 4
  [
    Path(ColorCircle(Point(0, 0), 48, 120, 255, 220), 0, 8, 4),
    Path(ColorCircle(Point(0, 0), 190, 70, 195, 255), 4, 14, 2),
    Path(ColorLine(Point(-220, -140), Point(220, 140), 90, 220, 255), 6, 16, 3),
    Path(ColorLine(Point(-220, 140), Point(220, -140), 90, 220, 255), 6, 16, 3),
    Path(ColorCircle(Point(e, 90), 26, 255, 110, 220), 10, 20, 3),
    Path(ColorCircle(Point(0 - e, -90), 26, 255, 220, 90), 12, 22, 3),
    Path(ColorCircle(Point(0, -190), 26, 120, 255, 160), 14, 24, 3),
  ]
}

fn orbits(n: Int, radius: Int, i: Int) -> List(Path) {
  case i >= n {
    True -> []
    False -> {
      let r = 40 + i * 55
      let hue = i * 40
      [
        Path(ColorCircle(Point(0, 0), r, hue, 120, 220 - hue), i * 4, i * 4 + 8, 3),
        Path(ColorLine(Point(0 - r, 0), Point(r, 0), 255 - hue, 180, hue), i * 4 + 2, i * 4 + 10, 2),
        ..orbits(n, radius, i + 1)
      ]
    }
  }
}
",
  ),
]
