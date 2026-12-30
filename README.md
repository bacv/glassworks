<p align="center">
  <img src="docs/images/logo.png" alt="Glassworks" width="640">
</p>

<p align="center">A puzzle hunt for several players in an abandoned glass factory.<br>Runs in Logos Basecamp on macOS and Linux.</p>

![Tall windows in the furnace hall](docs/images/tall.jpg)

## Install

You need [Logos Basecamp](https://github.com/logos-co/logos-basecamp/releases/latest) on an Apple Silicon Mac or on Linux (x86_64 or arm64).

**1. Add the Glassworks repository.** In Basecamp, open **Manage Packages** (the cube icon at the bottom left), then **Manage Repositories**. Under **Add a repository**, paste this address and click **Add**:

```
https://raw.githubusercontent.com/bacv/logos-modules/main/logos-repo.json
```

![Adding the repository in Basecamp](docs/images/install-1.png)

**2. Install Glassworks.** Go back to the packages, search for `glassworks` and click **INSTALL** beside **Glassworks**.

![Glassworks in the package list](docs/images/install-2.png)

Basecamp shows what it adds: the game's own module, the Delivery Module and what they need. It also says that the packages are not signed by a publisher you trust, because they come from this repository and not from Logos. If that is fine with you, click **Install anyway** and wait until the row says **INSTALLED**. This can take several minutes.

![What Basecamp installs](docs/images/install-3.png)

**3. Play.** Click the Glassworks icon in the left sidebar, then **Play**. The game opens in its own window. If it does not start the first time, restart Basecamp once.

![The Glassworks page with Play](docs/images/install-4.png)

On Linux x86_64 the processor needs ADX: Intel Broadwell or newer, AMD Zen or newer. Without it, a module that the game depends on crashes.

The packages are also on the [releases page](https://github.com/bacv/glassworks/releases), for installing by hand.

## The game

The factory has been empty for years, but somebody left notes on the walls. Read them, work the old machines, and find out what is hidden here.

- **36 puzzles** to solve, alone or with friends
- **13 treasures** to find
- **Drones** to fly, roofs to climb, and a lot of glass to break
- **Characters** with their own voices and stories

| | | |
|---|---|---|
| ![Sun rays in the hall](docs/images/rays.jpg) | ![Building a node](docs/images/node.jpg) | ![Drones over the factory](docs/images/swarm.jpg) |

When you think you have found a treasure, you can claim it on the Logos blockchain. For that, start the blockchain module in Basecamp first, with some money in its wallet. Every claim costs gas, and only a claim shows whether you were right. You can play and solve everything without it.

## Controls

| Key | |
|---|---|
| W A S D, Shift | move, run |
| Space | jump, climb |
| E | use, inspect, take, sit |
| Left click | use what you hold: throw, paint, swing |
| Right click | zoom in |
| Q | pick up a stone or a bottle, put things away |
| F | hand lamp |
| C | claim the thing you are inspecting |
| G, B | wave, dance |
| Tab | notebook: notes, leads, hints and claims |
| T | talk to everyone |
| Esc | menu |

## Play with friends

Players on the same home network find each other, and movement goes straight between them. Friends elsewhere are visible too,
but their movement comes over Logos messaging and is about two seconds late.

To make it fast there as well, movement goes through a game server. Its address stands on the Glassworks page in Basecamp, above
Play. It can be a name, a URL or an IPv4 address, with `:port` if the port is not 47806. Nobody has to open a port at home, and players do
not learn each other's address. Everybody needs the same server and version 0.4.0 or newer.

With a private network such as WireGuard between you, no server is needed: enter the address of one friend instead. One is enough, because players
tell each other about the others on that network. The firewall must let UDP ports 47806 to 47813 in.

The page then says "Game server: connected", and the menu in the game says to how many players the connection is fast. Chat and claims
always go over Logos.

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
like the room they are in. The speech is made on the listener's own computer by the Kokoro model, which the
game fetches once, about 100 MB, and keeps between updates. Until then, and on a computer too slow for it, `say` on macOS or `espeak-ng` on Linux takes over. "Read chat aloud" in the menu
switches it off; the words stay visible.

## Achievements

The Glassworks page in Basecamp shows what you have done (glass broken, metres walked and so on), your achievements, and what your own
blockchain node knows: its block, your wallet, and the claims of this hunt with their channels. Without a node that card only says so.

## Development

How to build, test and change the game: [docs/development.md](docs/development.md). Origin and licence of every asset: [ASSETS.md](ASSETS.md).
