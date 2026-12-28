/** Everything the game may count. `src/core/counts.gd` builds the same names and a test compares the two. */
const names = {
  run: ["endless", "daily", "ranked"],
  score: [0, 10, 25, 50, 100, 200, 400],
  time: [0, 15, 30, 60, 120, 300],
  biome: [0, 1, 2, 3, 4, 5, 6],
  end: ["bullet", "fall", "lava", "boss", "enemy"],
  controls: ["two", "two-fixed", "one", "one-fixed", "buttons", "keys", "pad"],
  shop: ["view", "buy", "bought", "restored"],
  back: [1, 7, 30]
}

export const keys = new Set(["open", "new",
  ...Object.entries(names).flatMap(([group, values]) => values.map(value => `${group}:${value}`))])

export const platforms = new Set(["android", "ios", "windows", "macos", "linux", "web"]
  .flatMap(os => [os, os + "-demo"]))
