# Woman with springs (proof of concept)

- `godot --path game -- --run=jiggle` shows her on a small stage. Up and down or 0 to 6 change the strength, Tab takes over the controls.
- `godot --path game -- --body=woman --jiggle=3.5` uses her as your own body in the normal game. In the menu the same is "Play as a woman" and "Jiggle". Other players see it, if they have version 0.4.2 or newer.
- `godot --headless --path game -- --run=jiggle --check=1` tests the springs.
- `python3 tools/actor_f.py` makes `game/world/actor_f.glb` and `actor_f.png`. It needs only Python.
- `game/scripts/springs.gd` holds the springs. `strength`: 0 is off, 1 natural, 3.5 the demo. `FARTHEST` limits the reach, `pace` is the speed of each spring, `loose` its damping.
- `game/shaders/actor_f.gdshader` bends the mesh round the springs, thighs included, so no gap opens. The second UV holds the place along the ponytail.
