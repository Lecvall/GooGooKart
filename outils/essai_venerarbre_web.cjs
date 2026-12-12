// Rejoue les mesures natives dans WASM/Jolt. Sans argument, crée son export temporaire.
// NODE_PATH=~/.local/share/googookart-outils/node_modules node outils/essai_venerarbre_web.cjs
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const os = require("node:os");
const { spawnSync } = require("node:child_process");

function exporter(dossier) {
  const projet = path.resolve(__dirname, "../goo-goo-kart");
  const reglages = path.join(projet, "project.godot");
  const prereglages = path.join(projet, "export_presets.cfg");
  const originalProjet = fs.readFileSync(reglages, "utf8");
  const originalExport = fs.readFileSync(prereglages, "utf8");
  const journal = fs.openSync(path.join(dossier, "export.log"), "w");
  try {
    fs.writeFileSync(reglages, originalProjet.replace(/^run\/main_scene=.*$/m,
      'run/main_scene="res://tests/venerarbre_fluidite.tscn"'));
    const debut = originalExport.indexOf("[preset.1]");
    const fin = originalExport.indexOf("[preset.2]");
    fs.writeFileSync(prereglages, originalExport.slice(0, debut)
      + originalExport.slice(debut, fin).replace("tests/*, ", "") + originalExport.slice(fin));
    const resultat = spawnSync(process.env.GODOT || path.join(os.homedir(), ".local/bin/godot"),
      ["--headless", "--audio-driver", "Dummy", "--path", projet, "--export-release", "Web", path.join(dossier, "index.html")],
      { stdio: ["ignore", journal, journal] });
    assert.equal(resultat.status, 0, `Export échoué : ${dossier}/export.log`);
  } finally {
    fs.closeSync(journal);
    fs.writeFileSync(reglages, originalProjet);
    fs.writeFileSync(prereglages, originalExport);
  }
}

async function essayer() {
  const dossier = process.argv[2] ? path.resolve(process.argv[2]) : fs.mkdtempSync(path.join(os.tmpdir(), "venerarbre-web-"));
  if (!process.argv[2]) exporter(dossier);
  console.log("Export d'essai : " + dossier);
  const serveur = http.createServer((req, res) => {
    const nom = path.basename(new URL(req.url, "http://localhost").pathname);
    const fichier = path.join(dossier, nom);
    if (!fs.existsSync(fichier) || !fs.statSync(fichier).isFile()) return res.writeHead(404).end();
    const types = { ".html": "text/html", ".js": "application/javascript", ".wasm": "application/wasm" };
    res.setHeader("Content-Type", types[path.extname(nom)] || "application/octet-stream");
    if (nom === "index.html") {
      res.end(fs.readFileSync(fichier));
    } else fs.createReadStream(fichier).pipe(res);
  });
  await new Promise(resolve => serveur.listen(0, "127.0.0.1", resolve));
  let navigateur;
  try {
    navigateur = await chromium.launch({ headless: true, args: ["--no-sandbox", "--enable-unsafe-swiftshader"] });
    const page = await navigateur.newPage({ viewport: { width: 900, height: 540 } });
    const erreurs = [];
    const traces = [];
    page.on("pageerror", erreur => erreurs.push(erreur.message));
    page.on("console", message => {
      const texte = message.text();
      traces.push(texte);
      if (/SCRIPT ERROR|Parse Error|^ERROR:/i.test(texte)) erreurs.push(texte);
      console.log(texte);
    });
    // Le banc injecte ses événements ; aucune capture de souris système n'est nécessaire.
    await page.addInitScript(() => { Element.prototype.requestPointerLock = () => Promise.resolve(); });
    const fin = page.waitForEvent("console", {
      predicate: message => message.text().startsWith("Essai fluidité Vénérarbre :"), timeout: 90000,
    });
    fin.catch(() => {});
    await page.goto(`http://127.0.0.1:${serveur.address().port}/index.html`);
    try { await fin; } catch (erreur) {
      const ecran = await page.locator("body").innerText();
      throw Error(`${erreur.message}\n${ecran}\n${traces.join("\n")}`);
    }
    assert(traces.includes("Essai fluidité Vénérarbre : 0 échec(s)"), traces.join("\n"));
    assert.equal(erreurs.length, 0, erreurs.join("\n"));
    console.log("Chromium WebGL Compatibility : zéro erreur, mesures fluidité et trois entrées validées.");
  } finally {
    if (navigateur) await navigateur.close();
    await new Promise(resolve => serveur.close(resolve));
  }
}
essayer().catch(erreur => { console.error(erreur); process.exitCode = 1; });
