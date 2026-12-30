# Development

## Build

```
nix build .#module-lgx-portable
nix build .#lgx-portable
```

This needs Nix 2.36 or a similarly recent version. Nix 2.26 cannot resolve the inputs of `delivery_module`.

## Where things are

Paths start at the top of the repository.

| | |
|---|---|
| `game/` | the Godot 4.8 project |
| `module/` | the Logos module in Rust: work, claims, chat, presence, starts the game |
| `app/` | the Basecamp app |
| `chain/` | posts claims to the Logos channel and reads them back |
| `tools/` | makes textures, geometry, light and sound, publishes a hunt, runs the tests |
| `docs/design.md` | decisions |
| `docs/logos.md` | how the network parts work, and what a cheater can do |
| `docs/progress.md` | state of the work |
| `ASSETS.md` | origin and licence of every asset |

After changing rooms, run `godot --headless --path game --fixed-fps 60 -- --run=spots`. It moves notes to clear wall.

## Run a game server

To run a server on a Linux machine, open its UDP port 47806 and run `tools/serve.sh user@machine <its public address>`. Behind a UDP proxy
on the same machine, use `127.0.0.1` instead; the proxy must keep a port of its own for every player. It serves the hunt in
`game/hunt.json` and only passes movement on.

## Add an achievement

To add an achievement, add one line to `module/rust-lib/core/src/feats.json`: a name, a text, the `stat` it looks at and the `goal`. For a new
stat, call `main.feats.count("name")` in the game each time it happens, or `main.feats.mark("name", what)` if each thing counts once.
Stats listed under `stats` are shown as numbers. The module keeps the counts in `feats.json` in its data folder.

## Shared toys

Anything small that all players should see the same way is one call: `main.toys.add(id, start, most, change)` keeps a number, `put` or
`turn` changes it for everybody, and `change(value, loud)` shows it. Players who join later get the value by themselves, with `loud` false.
`main.toys.spot(at, text, do)` puts an E prompt on a point or a node. See `under.gd` and `play.gd` for examples.

## Voices

Unknown words, names and numbers are read by simple English rules in `game/scripts/phonemes.gd`. `nix build .#voice` rebuilds the voice files; `game/world/voice.json` names the published ones.

## Test

| | |
|---|---|
| `godot --headless --path game --fixed-fps 60 -- --run=drill` | movement, doors, ladder, notes |
| `godot --headless --path game --fixed-fps 60 -- --run=walk` | every item and note can be reached |
| `godot --headless --path game --fixed-fps 60 --script res://tests/test_slide.gd` | walking up a gentle slope or under a low lintel does not slide sideways, and a door frame edge is still slipped past |
| `godot --headless --path game --fixed-fps 60 -- --run=climb` | the agent walks and climbs to every gallery, roof and corner, and follows there. With `--things=1`: to every item and note |
| `godot --headless --path game --fixed-fps 60 -- --run=escort` | the agent follows another player by name, also up a ladder, and hears who comes and leaves |
| `godot --headless --path game --fixed-fps 60 -- --run=acts` | sitting, breaking chairs, painting, talking to Lena, and what other players hear of it |
| `godot --headless --path game --fixed-fps 60 -- --run=ware` | bottles and other glass: pick up, put down, throw, break, and what other players hear of it |
| `godot --headless --path game --fixed-fps 60 -- --run=fun` | spray widths, the explorer, pigeons, the bell, waving, and what counts for achievements |
| `godot --headless --path game --max-fps 60 -- --run=chatter` | voices, speech bubbles, echo and steps of others; needs real time, so never `--fixed-fps` |
| `tools/under.py build DIR`, `tools/under_light.py blank DIR game/tunnel`, `--run=survey --out=DIR`, `tools/under_light.py bake DIR game/tunnel`, `--run=survey --pack=1` | rebuild the tunnel after a change to `game/tunnel/plan.json` or its lamps, about two minutes |
| `godot --headless --path game --fixed-fps 60 -- --run=dig` | the tunnel, every room reached on foot, its secret, rods, furballs, the beam plate, the arcade machine, glass animals, and the agent down there |
| `godot --headless --path game --fixed-fps 60 -- --run=games` | football pitch and matches, pigeon loft, the explorer and the golden owl, radio, dancing, whistle, swing, phone, slab and the blue box |
| `godot --headless --path game --fixed-fps 60 -- --run=carnival` | mine cart, crystal cave and its tune, cardboard boxes, flying plates, rockets, big heads |
| `GLASSWORKS_MOUTH=<voice folder> godot --headless --path game --max-fps 60 -- --run=hush` | others move their legs whenever they move, and the natural voice comes back after a crash, a hang or a slow spell |
| `godot --headless --path game --fixed-fps 60 -- --run=voyage` | the way to the dunes and back, seats and ladder there, and the agent on the same way |
| `tools/pair.sh` | two players on one machine: chairs, paint, sitting, Lena and the dunes as the other one sees them |
| `godot --path game -- --run=hands` | plays with real key presses and mouse moves, needs a display |
| `cargo test` in `module/rust-lib/core` | messages, work, claims |
| `tools/meet.sh test` | two games together, without Logos |
| `tools/meet.sh solve` | reads the clues, finds the treasure, gets the verdict. Needs the secret of the hunt |
| `tools/agent.sh` | plays through MCP as an agent, and checks that a second player sees it |
| `tools/net.sh` | two games together over two Logos hosts |
| `tools/near.sh` | rate and delay of the direct path between two players in two network namespaces |
| `tools/far.sh` | the same for three players behind a router, as over WireGuard, where two enter the address of the first |
| `tools/pack.sh upload` | exports the world once for all systems, uploads it and pins it in `world.json`; run it after every change in `game/`, or the build stops |
| `tools/basecamp.sh test` | the app in Basecamp |
