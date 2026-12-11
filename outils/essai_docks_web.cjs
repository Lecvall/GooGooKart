// Exécuter avec Playwright disponible dans NODE_PATH et un export Web index.html.
// Arguments : dossier Web, dossier de captures (ou "-"), puis identifiants d'arène.
// Sans identifiant, conserve le parcours historique des Docks.
const { chromium } = require("playwright");
const { spawn } = require("node:child_process");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");

const dossier = path.resolve(process.argv[2]);
const port = process.env.GOOGOO_PORT || "19493";
const captures = process.argv[3] === "-" ? undefined : process.argv[3];
const arenes = process.argv.slice(4);
const args = ["--", "--rejoindre", "ws://127.0.0.1:" + port, "--pseudo", "Gabier", "--journal", "--diag-images"];
const fichiers = http.createServer((req, res) => {
  const fichier = path.join(dossier, path.basename(new URL(req.url, "http://localhost").pathname));
  if (!fs.existsSync(fichier) || !fs.statSync(fichier).isFile()) return res.writeHead(404).end();
  const types = { ".wasm": "application/wasm", ".js": "application/javascript", ".html": "text/html" };
  res.setHeader("Content-Type", types[path.extname(fichier)] || "application/octet-stream");
  if (fichier.endsWith(".html")) {
    res.end(fs.readFileSync(fichier, "utf8").replace('"args":[]', '"args":' + JSON.stringify(args)));
  } else fs.createReadStream(fichier).pipe(res);
});

async function essayer(navigateur, arene) {
  const jeu = spawn("godot", ["--headless", "--audio-driver", "Dummy", "--path",
    path.resolve(__dirname, "../goo-goo-kart"), "--", "--serveur", "--arene", arene,
    "--bots", "4", "--port", port, "--journal"], { env: { ...process.env, GOOGOO_PORT: port }, stdio: ["ignore", "pipe", "inherit"] });
  let page;
  try {
    await new Promise((ok, erreur) => {
      const delai = setTimeout(() => erreur(Error("Démarrage du serveur expiré")), 20000);
      jeu.once("exit", code => { clearTimeout(delai); erreur(Error("Arrêt Godot " + code)); });
      jeu.stdout.on("data", texte => {
        if (texte.includes("Serveur WebSocket")) { clearTimeout(delai); ok(); }
      });
    });
    page = await navigateur.newPage({ viewport: { width: 1280, height: 720 } });
    await page.addInitScript(() => {
      window.phase = "chargement";
      window.intervalles = { chargement: [], jeu: [] };
      let precedent = performance.now();
      let appels = 0;
      let triangles = 0;
      window.maximum = { appels: 0, triangles: 0 };
      window.commencerJeu = () => {
        precedent = performance.now();
        appels = triangles = 0;
        window.phase = "jeu";
      };
      const prototype = WebGL2RenderingContext.prototype;
      for (const nom of ["drawArrays", "drawElements", "drawArraysInstanced", "drawElementsInstanced"]) {
        const original = prototype[nom];
        prototype[nom] = function (...argumentsGL) {
          appels++;
          const compte = argumentsGL[nom.startsWith("drawArrays") ? 2 : 1];
          const instances = nom.endsWith("Instanced") ? argumentsGL.at(-1) : 1;
          if (argumentsGL[0] === this.TRIANGLES) triangles += instances * compte / 3;
          if (argumentsGL[0] === this.TRIANGLE_STRIP || argumentsGL[0] === this.TRIANGLE_FAN)
            triangles += instances * Math.max(0, compte - 2);
          return original.apply(this, argumentsGL);
        };
      }
      function enregistrer(t) {
        if (t > precedent) window.intervalles[window.phase].push(t - precedent);
        if (window.phase === "jeu") {
          window.maximum.appels = Math.max(appels, window.maximum.appels);
          window.maximum.triangles = Math.max(triangles, window.maximum.triangles);
        }
        appels = triangles = 0;
        precedent = t;
        requestAnimationFrame(enregistrer);
      }
      requestAnimationFrame(enregistrer);
    });
    const entree = page.waitForEvent("console", {
      predicate: m => m.text().includes("Partie reçue en_cours"), timeout: 90000
    });
    // Le chargement est désormais un CanvasLayer Godot. Le diagnostic de
    // mémoire « partie » est émis après son retrait et la première image.
    const charge = page.waitForEvent("console", {
      predicate: m => m.text().startsWith("MEMOIRE ") && /"etape"\s*:\s*"partie"/.test(m.text()),
      timeout: 90000
    });
    const jeuPret = Promise.all([entree, charge]);
    jeuPret.catch(() => {});
    await page.goto("http://127.0.0.1:" + fichiers.address().port + "/index.html");
    await jeuPret;
    await page.evaluate(() => window.commencerJeu());
    await page.waitForTimeout(1000);
    await page.keyboard.down("ArrowUp");
    await page.keyboard.down("ArrowRight");
    await page.waitForTimeout(850);
    await page.keyboard.up("ArrowRight");
    await page.waitForTimeout(1400);
    await page.keyboard.up("ArrowUp");
    await page.waitForTimeout(6000);
    console.log(arene, await page.evaluate(() => {
      const gl = document.querySelector("canvas").getContext("webgl2");
      const extension = gl.getExtension("WEBGL_debug_renderer_info");
      const mesures = { maximumJeuToutesPasses: window.maximum, moteur: extension && gl.getParameter(extension.UNMASKED_RENDERER_WEBGL) };
      for (const [phase, valeurs] of Object.entries(window.intervalles)) {
        valeurs.sort((a, b) => a - b);
        mesures[phase] = { images: valeurs.length, max: valeurs.at(-1),
          p95: valeurs[Math.floor(.95 * valeurs.length)], plus50: valeurs.filter(t => t > 50).length };
      }
      return mesures;
    }));
    if (captures) {
      await page.screenshot({path: path.join(captures, arene === "docks" ? "poursuite-quai.png" : arene + "-poursuite.png")});
      await page.keyboard.down("ArrowUp");
      await page.keyboard.down("ArrowLeft");
      await page.waitForTimeout(1000);
      await page.keyboard.up("ArrowLeft");
      await page.waitForTimeout(900);
      await page.keyboard.up("ArrowUp");
      await page.screenshot({path: path.join(captures, arene === "docks" ? "poursuite-cargaisons.png" : arene + "-virage.png")});
    }
  } finally {
    if (page) await page.close();
    if (jeu.exitCode === null && jeu.signalCode === null) {
      const termine = new Promise(ok => jeu.once("exit", ok));
      jeu.kill();
      await termine;
    }
  }
}
async function executer() {
  await new Promise(ok => fichiers.listen(0, "127.0.0.1", ok));
  let navigateur;
  try {
    navigateur = await chromium.launch({ executablePath: process.env.DOCKS_CHROMIUM,
      args: ["--enable-unsafe-swiftshader", "--use-gl=angle",
        "--use-angle=" + (process.env.DOCKS_ANGLE || "gl"), "--ignore-gpu-blocklist"] });
    for (const arene of arenes.length ? arenes : ["docks"]) await essayer(navigateur, arene);
  } finally {
    if (navigateur) await navigateur.close();
    fichiers.close();
  }
}
executer().catch(e => { console.error(e); process.exitCode = 1; });
