# Glassworks

A treasure hunt for several players in an abandoned glass factory. It runs from Logos Basecamp on Linux and macOS.

Somewhere in the building is one item that holds the treasure. Five locks in the factory each keep one true clue about it. The
notes, graffiti and scrawls on the walls tell how to open them. The notebook sorts what you have read, gives hints in steps,
puts a lock on the compass and counts which items fit your reading of the clues. Friends open the locks together. When you inspect
an item, your computer works on it with one core for about ten seconds. After that you can claim it. You choose what to
claim: some, all or none. Every claim costs gas, and only a claim shows whether you were right, so claiming everything can
cost more than you win. To claim, start the blockchain module in Basecamp first, with some money in its wallet. The game tells
you if it is missing, and then sends and pays nothing.

## Play

On x86_64 the CPU needs ADX (Intel Broadwell or newer, AMD Zen or newer). A module that `delivery_module` needs crashes without it.

Install these in Basecamp, then open Glassworks and press Play. The game opens in its own window.

1. Add this package repository: `https://raw.githubusercontent.com/bacv/logos-modules/main/logos-repo.json`
2. Install `delivery_module` from the Logos catalog, with the modules it asks for
3. Install `glassworks_core`, then `glassworks_ui`, and restart Basecamp

One package holds the builds for macOS on Apple Silicon, Linux x86_64 and Linux arm64. The same files are on the
[releases page](https://github.com/bacv/treasure-hunt/releases) for installing by hand.

| Key | |
|---|---|
| WASD, Shift | walk, run |
| Space | jump, climb |
| E | inspect |
| C | claim the item you are inspecting |
| F | hand lamp |
| G | wave |
| Q | pick up a stone or a bottle, put a bottle down |
| Left click | throw it. Windows, bottles and other glass break |
| Tab | notebook: leads, hints, suspects, and claims for several items |
| T | talk to everyone |
| Esc | menu: name, quality, old console look |

## Play with friends

Players on the same home network find each other, and movement goes straight between them. Friends elsewhere are visible too,
but their movement comes over Logos messaging and is about two seconds late.

To make it fast there as well, movement goes through a game server. Its address stands on the Glassworks page in Basecamp, above
Play. It can be a name, a URL or an IPv4 address, with `:port` if the port is not 47806. Nobody has to open a port at home, and players do
not learn each other's address. Everybody needs the same server and version 0.4.0 or newer.

With a private network such as WireGuard between you, no server is needed: enter the address of one friend instead. One is enough, because players
tell each other about the others on that network. The firewall must let UDP ports 47806 to 47813 in.

In the menu, "Play as a woman" changes your body for everybody who sees you, and "Jiggle" sets how much it moves: 1 is natural, 3.5 is a lot.

The page then says "Game server: connected", and the menu in the game says to how many players the connection is fast. Chat and claims
always go over Logos.

To run a server on a Linux machine, open its UDP port 47806 and run `tools/serve.sh user@machine <its public address>`. Behind a UDP proxy
on the same machine, use `127.0.0.1` instead; the proxy must keep a port of its own for every player. It serves the hunt in
`game/hunt.json` and only passes movement on.

## Achievements and the chain on the Basecamp page

The Glassworks page in Basecamp shows what you have done (glass broken, metres walked and so on), your achievements, and what your own
blockchain node knows: its block, your wallet, and the claims of this hunt with their channels. Without a node that card only says so.

To add an achievement, add one line to `module/rust-lib/core/src/feats.json`: a name, a text, the `stat` it looks at and the `goal`. For a new
stat, call `main.feats.count("name")` in the game each time it happens, or `main.feats.mark("name", what)` if each thing counts once.
Stats listed under `stats` are shown as numbers. The module keeps the counts in `feats.json` in its data folder.

## Shared toys

Anything small that all players should see the same way is one call: `main.toys.add(id, start, most, change)` keeps a number, `put` or
`turn` changes it for everybody, and `change(value, loud)` shows it. Players who join later get the value by themselves, with `loud` false.
`main.toys.spot(at, text, do)` puts an E prompt on a point or a node. See `under.gd` and `play.gd` for examples.

## Play with your AI agent

Your agent can join as a player of its own. It walks beside you, reads notes, inspects things, throws stones and talks. You
hear it speak, its words are in the chat, and you answer with T. Other players see and hear it too, marked "(agent)".
It can also follow another player by name, and it hears who comes and who leaves, so it can welcome your friends.

1. In the menu, switch on "Let my AI agent join me (MCP)".
2. Press "Copy command" and run it where your agent runs. For Claude Code it looks like this:
   `claude mcp add --transport http glassworks http://127.0.0.1:7717/mcp --header "Authorization: Bearer <key>"`
   Any agent that can use an MCP server over HTTP works with the same address and header.
3. Tell your agent: "Join me in Glassworks."

The game tells your agent everything it needs: what the hunt is, how the work, the claims and Logos fit together, and how to
guide you. It sees what you have not tried yet, teaches it when it fits, and can put a marker over things for you.

The server listens on this computer only and needs the key.

## Talking

Press T, type and press Enter. Your words appear above your head, and people near you hear them from where you stand:
quieter with distance, muffled behind walls. Every player and agent has their own voice and keeps it while the game runs. The voices echo
like the room they are in. The speech is made on the listener's own computer by the Kokoro model, which comes with the
game. On a computer too slow for it, `say` on macOS or `espeak-ng` on Linux takes over. "Read chat aloud" in the menu
switches it off; the words stay visible.

Unknown words, names and numbers are read by simple English rules in `game/scripts/phonemes.gd`. To try the natural voice
from the source, build the package and set `GLASSWORKS_MOUTH` to its `game/voice` folder and `GLASSWORKS_VOICE` to `assets/lidl/game/voice`.

## Build

```
nix build .#module-lgx-portable
nix build .#lgx-portable
```

This needs Nix 2.36 or a similarly recent version. Nix 2.26 cannot resolve the inputs of `delivery_module`.

## Where things are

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
| `godot --headless --path game --fixed-fps 60 -- --run=fun` | spray widths, the jogger, pigeons, the bell, waving, and what counts for achievements |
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
