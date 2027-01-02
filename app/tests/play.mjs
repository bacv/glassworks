import { writeFileSync } from "node:fs";
import { resolve } from "node:path";

const { test, run } = await import(resolve(process.env.LOGOS_QT_MCP, "test-framework/framework.mjs"));

async function object(app, objectName) {
  let match = null;
  await app.waitFor(async () => {
    match = ((await app.findByProperty("objectName", objectName)).matches ?? [])[0];
    if (!match) throw new Error(`no ${objectName}`);
  }, { timeout: 60000, interval: 500, description: `${objectName} to exist` });
  return match;
}

async function read(app, target, expression) {
  const answer = await app.inspector.send("evaluate", { objectId: target.id ?? target.objectId, expression });
  if (answer.error) throw new Error(answer.error);
  return String(answer.result);
}

test("the app opens and reaches its backend", async (app) => {
  const play = await object(app, "play");
  await app.waitFor(async () => {
    if (await read(app, play, "enabled") !== "true") throw new Error("Play is disabled");
  }, { timeout: 60000, interval: 500, description: "Play to be enabled" });
});

test("the game server can be set and nonsense is refused", async (app) => {
  const address = await object(app, "address");
  await app.waitFor(async () => {
    if (await read(app, address, "text") !== "glassworks.voo.fm") throw new Error("no address yet");
  }, { timeout: 60000, interval: 500, description: "the address to be filled in" });
  const complaint = await object(app, "complaint");
  const set = async (text, wanted) => {
    await read(app, address, `text = ${JSON.stringify(text)}`);
    await read(app, address, "textInput.editingFinished()");
    await app.waitFor(async () => {
      const said = await read(app, complaint, "text");
      if ((said !== "") !== wanted) throw new Error(`complaint is "${said}"`);
    }, { timeout: 10000, interval: 200, description: `an answer to ${text}` });
  };
  await set("play.example.org:0", true);
  await set("127.0.0.1:47999", false);
});

test("Play starts the 3D game, which reports back", async (app) => {
  await app.click("Play");
  const status = await object(app, "status");
  await app.waitFor(async () => {
    const text = await read(app, status, "text");
    if (!text.startsWith("Open in its own window")) throw new Error(`status is "${text}"`);
  }, { timeout: 120000, interval: 1000, description: "the game to report its graphics adapter" });
  console.log(await read(app, status, "text"));
});

test("the app shows the state of the Logos network", async (app) => {
  const network = await object(app, "network");
  await app.waitFor(async () => {
    const text = await read(app, network, "text");
    if (!text.includes("waiting for other nodes") && !text.includes("online")) throw new Error(`network is "${text}"`);
  }, { timeout: 60000, interval: 1000, description: "the delivery node to start" });
  console.log(await read(app, network, "text"));
});

test("the page shows the chain and the record", async (app) => {
  const node = await object(app, "node");
  await app.waitFor(async () => {
    const text = await read(app, node, "text");
    if (text === "" || text.startsWith("Asking")) throw new Error(`node is "${text}"`);
  }, { timeout: 60000, interval: 1000, description: "an answer about the node" });
  console.log(await read(app, node, "text"));
  const glass = await object(app, "stat_glass");
  if (!/^[0-9,]+$/.test(await read(app, glass, "text"))) throw new Error("no count of broken glass");
});

test("the explorer opens and says something about the channel", async (app) => {
  await app.click("Explorer");
  const channel = await object(app, "channel");
  await app.waitFor(async () => {
    if (await read(app, channel, "visible") !== "true" || await read(app, channel, "text") === "") throw new Error("the explorer is not open");
  }, { timeout: 10000, interval: 500, description: "the explorer to open" });
  console.log(await read(app, channel, "text"));
  await app.click("Overview");
});

test("the map opens and keeps Play in reach", async (app) => {
  await app.click("Map");
  const map = await object(app, "map");
  const play = await object(app, "play");
  await app.waitFor(async () => {
    if (await read(app, map, "visible") !== "true" || Number(await read(app, map, "width")) < 300) throw new Error("the map is not open");
    if (await read(app, play, "visible") !== "true") throw new Error("Play is out of reach");
  }, { timeout: 10000, interval: 500, description: "the map to open" });
  const shot = await app.screenshot();
  if (process.env.MAP_SHOT) writeFileSync(process.env.MAP_SHOT, Buffer.from(shot.image, "base64"));
  await app.click("Overview");
});

test("the page shows its cover", async (app) => {
  const shot = await app.screenshot();
  if (process.env.SHOT) writeFileSync(process.env.SHOT, Buffer.from(shot.image, "base64"));
  if (!(shot.width > 300)) throw new Error("no picture");
});

run();
