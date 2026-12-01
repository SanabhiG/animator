//// The drawings that a browser with no saved library starts with: each one's
//// name and source.

pub const all = [
  #(
    "fan",
    "fn draw(shape_slider: Int) -> List(Path) {
  fan(30, Point(-200, -200))
}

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
    "fn draw(shape_slider: Int) -> List(Path) {
  let turns = 20 + shape_slider / 4
  spiral(Point(0, 0), Point(1, 0), 0, turns)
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
    "string_art",
    "fn draw(shape_slider: Int) -> List(Path) {
  let n = 8 + shape_slider / 10
  list.flatten([
    quadrant(1, 1, n, 0),
    quadrant(-1, 1, n, n + 1),
    quadrant(-1, -1, n, { n + 1 } * 2),
    quadrant(1, -1, n, { n + 1 } * 3),
  ])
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
    "tree",
    "fn draw(shape_slider: Int) -> List(Path) {
  let depth = 4 + shape_slider / 20
  branch(Point(0, 420), Point(0, -220), 0, depth)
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
    "fn draw(shape_slider: Int) -> List(Path) {
  let n = 4 + shape_slider / 20
  orbits(n, 40, 0)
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
  #(
    "purple_shard",
    "fn draw(shape_slider: Int) -> List(Path) {
  let w = 130 + shape_slider / 2
  let h = 260
  let top = Point(0, 0 - h)
  let bot = Point(0, h)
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
",
  ),
  #(
    "maze_props",
    "fn draw(shape_slider: Int) -> List(Path) {
  shard(shape_slider)
}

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

fn key(shape_slider: Int) -> List(Path) {
  [
    Path(ColorCircle(Point(0, -150), 90, 90, 200, 255), 0, 10, 3),
    Path(ColorLine(Point(0, -60), Point(0, 260), 90, 200, 255), 6, 16, 3),
    Path(ColorLine(Point(0, 180), Point(110, 180), 90, 200, 255), 12, 20, 3),
    Path(ColorLine(Point(0, 250), Point(80, 250), 90, 200, 255), 16, 24, 3),
  ]
}
",
  )

]
