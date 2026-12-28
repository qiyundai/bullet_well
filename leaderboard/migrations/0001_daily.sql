CREATE TABLE runs (
  id TEXT PRIMARY KEY,
  player TEXT NOT NULL,
  day INTEGER NOT NULL,
  board TEXT NOT NULL,
  started INTEGER NOT NULL,
  finished INTEGER,
  score INTEGER CHECK (score BETWEEN 0 AND 1000000)
) STRICT;

CREATE INDEX expired_runs ON runs(day);

CREATE TABLE bests (
  day INTEGER NOT NULL,
  board TEXT NOT NULL,
  player TEXT NOT NULL,
  score INTEGER NOT NULL,
  finished INTEGER NOT NULL,
  PRIMARY KEY (day, board, player)
) STRICT;

CREATE INDEX ranking ON bests(day, board, score DESC, finished, player);

CREATE TRIGGER record_best AFTER UPDATE OF score ON runs
WHEN OLD.score IS NULL AND NEW.score IS NOT NULL
BEGIN
  INSERT INTO bests (day, board, player, score, finished)
  VALUES (NEW.day, NEW.board, NEW.player, NEW.score, NEW.finished)
  ON CONFLICT (day, board, player) DO UPDATE
    SET score = excluded.score, finished = excluded.finished
    WHERE excluded.score > bests.score;
END;
