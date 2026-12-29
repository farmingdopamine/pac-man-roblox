# Maze data

`src/shared/LevelData.luau` describes the first arcade maze as a 28-column by
31-row tile grid. It keeps the wall and corridor drawing data together with
pellet positions, power pellets, and the player and ghost starts.

## Tile legend

| Character | Meaning |
| --- | --- |
| `#` | Wall |
| `.` | Small pellet on a traversable tile |
| `o` | Power pellet |
| `G` | Ghost starting tile |
| `=` | Ghost-house door |
| space | Traversable floor without a pellet |

Coordinates are one-based. `(1, 1)` is the top-left tile; X increases to the
right and Y increases downward, matching the shared simulation. Rows are stored
top to bottom. Pellet lists are built from the row characters, so their
coordinates stay aligned with the displayed layout.

The edge openings on row 15 form the horizontal wrap tunnel. Ghost spawns are
listed in left-to-right house order: Blinky `(13, 15)`, Pinky `(14, 15)`, Inky
`(15, 15)`, and Clyde `(16, 15)`. The player starts at `(14, 24)`, near the
lower center of the maze. The door sits at `(14, 13)`. Four power pellets are
at `(2, 4)`, `(27, 4)`, `(2, 24)`, and `(27, 24)`.

The data module checks the map dimensions, four power pellets, and that each
ghost spawn matches one `G` tile. It also checks that the player starts on a
walkable tile.
