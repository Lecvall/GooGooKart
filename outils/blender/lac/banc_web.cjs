// NODE_PATH=<dossier des modules> node outils/blender/lac/banc_web.cjs /tmp/export-web
const { chromium } = require("playwright");
const { spawn } = require("node:child_process");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");

const depot = path.resolve(__dirname, "../../..");
const dossier = path.resolve(process.argv[2]);
const port = process.env.GOOGOO_PORT || "19876";
const adresse = "ws://127.0.0.1:" + port;
const captures = path.join(depot, "captures/arenes/lac");
const types = {".html":"text/html", ".wasm":"application/wasm", ".js":"application/javascript"};
const fichiers = http.createServer((req, res) => {
  const fichier = path.join(dossier, path.basename(new URL(req.url, "http://localhost").pathname));
  if (!fs.existsSync(fichier) || !fs.statSync(fichier).isFile()) {
    res.writeHead(404).end();
    return;
  }
  res.setHeader("Content-Type", types[path.extname(fichier)] || "application/octet-stream");
  if (fichier.endsWith(".html")) {
    const args = ["--", "--rejoindre", adresse, "--pseudo", "Web", "--journal"];
    res.end(fs.readFileSync(fichier, "utf8").replace('"args":[]', '"args":' + JSON.stringify(args)));
  } else {
    fs.createReadStream(fichier).pipe(res);
  }
});

async function mesurer() {
  const serveur = spawn("godot", ["--headless", "--audio-driver", "Dummy", "--path",
    path.join(depot, "goo-goo-kart"), "--", "--serveur", "--arene", "lac", "--bots", "4"],
    {env:{...process.env, GOOGOO_PORT:port}, stdio:"ignore"});
  let navigateur;
  try {
    await new Promise(resolve => fichiers.listen(0, "127.0.0.1", resolve));
    navigateur = await chromium.launch({channel:"chromium", args:[
      "--use-angle=gl", "--enable-gpu", "--ignore-gpu-blocklist", "--no-sandbox"]});
    const page = await navigateur.newPage({viewport:{width:900, height:540}});
    await page.addInitScript(() => {
      window.phase = "moteur";
      window.intervalles = {moteur:[], connexion:[], jeu:[]};
      const Socket = window.WebSocket;
      window.WebSocket = class extends Socket {
        constructor(...args) {
          super(...args);
          window.phase = "connexion";
        }
      };
      let avant;
      requestAnimationFrame(function image(t) {
        if (avant && window.phase) window.intervalles[window.phase].push(t - avant);
        avant = t;
        requestAnimationFrame(image);
      });
    });
    const inscription = page.waitForEvent("console", {
      predicate:m => m.text().includes("Arrivée Web"), timeout:90000});
    inscription.catch(() => {});
    await page.goto("http://127.0.0.1:" + fichiers.address().port + "/index.html");
    await inscription;
    await page.waitForTimeout(1000);
    await page.evaluate(() => window.phase = "jeu");
    await page.keyboard.down("ArrowUp");
    await page.waitForTimeout(700);
    await page.keyboard.up("ArrowUp");
    await page.waitForTimeout(7500);
    await page.evaluate(() => window.phase = null);
    const mesures = await page.evaluate(() => window.intervalles);
    for (const [phase, valeurs] of Object.entries(mesures)) {
      valeurs.sort((a,b) => a-b);
      const pauses = valeurs.filter(ms => ms > 50.01).length;
      console.log(phase, "images", valeurs.length, "maximum_ms", valeurs.at(-1)?.toFixed(1),
        "p95_ms", valeurs[Math.floor(.95*valeurs.length)]?.toFixed(1), "pauses", pauses);
      if (!valeurs.length || pauses) process.exitCode = 1;
    }
    await page.screenshot({path:path.join(captures,"poursuite-depart.png")});
    await page.keyboard.down("ArrowRight");
    await page.keyboard.down("ArrowUp");
    await page.waitForTimeout(800);
    await page.keyboard.up("ArrowRight");
    await page.waitForTimeout(550);
    await page.keyboard.up("ArrowUp");
    await page.screenshot({path:path.join(captures,"poursuite-glace.png")});
  } finally {
    if (navigateur) await navigateur.close();
    serveur.kill();
    fichiers.close();
  }
}
mesurer().catch(err => {console.error(err); process.exitCode = 1;});
