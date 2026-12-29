# Pac-Man Roblox architecture

Single-player maze game with deterministic ghost AI, pellets, power pellets, and scoring. Pure shared modules own gameplay; client modules own presentation and input.

## Modules

- `src/shared/Config.luau`: tuning constants.
- `src/shared/LevelData.luau`: maze layouts, pellets, power pellets, and ghost spawns.
- `src/shared/Physics.luau`: grid movement and collision helpers.
- `src/shared/Simulation.luau`: deterministic Pac-Man state machine.
- `src/client/Game.client.luau`: composition root.
- `src/client/WorldView.luau`: maze, lighting, camera, effects.
- `src/client/EntityView.luau`: Pac-Man, ghosts, pellets, effects.
- `src/client/HudView.luau`: score, lives, pause, game-over UI.
- `src/client/Input.luau`: keyboard, touch, gamepad.
- `src/client/Audio.luau`: music and sound cues.

Agents must only edit assigned files and run targeted checks where possible.
