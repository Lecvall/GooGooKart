// Banc de chargement web de GooGooKart : du premier octet au kart jouable.
//
//   NODE_PATH=<dossier contenant playwright> node outils/banc_chargement_web.cjs <export web> \
//     [--debit 20] [--latence 30] [--pck-serveur goo.pck] [--sortie mesures.json] [--etiquette avant]
//
// Le dossier web est servi comme sur le Pi derrière Cloudflare :
// - une URL versionnée (« ?v= » ou nom « index-<empreinte>. ») est mise en cache un an (immutable) ;
// - le reste répond « no-cache » avec un ETag (revalidation 304) ;
// - un fichier « X.br » voisin est servi en brotli (brotli_static de nginx) ;
// - sinon HTML, JS, Wasm et JSON sont compressés en zstd à la volée, comme Cloudflare ;
//   le .pck (application/octet-stream) part tel quel.
// --debit limite le débit descendant (Mbit/s) avec la latence donnée, par Chromium (CDP).
//
// Le jeu est lancé avec « -- --banc » : il journalise « BANC moteur|menu_affiche|entree|
// rejoindre|jouable » et expose window.ggkBanc.rejoindre(adresse) et .quitter().
// Parcours :
//   1. profil neuf (cache vide) : menu, essai, retour, Docks, retour, Mine, retour ;
//   2. même profil (cache chaud), une page neuve par arène : menu puis première connexion.
// Les serveurs dédiés headless sont démarrés un par un (temps de démarrage mesuré).
// Un processus lourd à la fois : lancer avec « flock /tmp/googookart-banc.lock nice -n 10 ».
const { chromium } = require("playwright");
const { spawn } = require("node:child_process");
const crypto = require("node:crypto");
const fs = require("node:fs");
const http = require("node:http");
const os = require("node:os");
const path = require("node:path");
const zlib = require("node:zlib");

const options = { captures: "", debit: 0, latence: 0, sortie: "", etiquette: "", "pck-serveur": "", port: "19310" };
const positionnels = [];
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  if (a.startsWith("--")) options[a.slice(2)] = process.argv[++i];
  else positionnels.push(a);
}
const dossier = path.resolve(positionnels[0] || "");
if (!fs.existsSync(path.join(dossier, "index.html"))) {
  console.error("Usage : node outils/banc_chargement_web.cjs <dossier de l'export web> [options]");
  process.exit(2);
}
const projet = path.resolve(__dirname, "../goo-goo-kart");
const ARENES = ["essai", "docks", "mine"];
const portBase = Number(options.port);
const JEU_MS = 3000;
const capturesFaites = new Set();
if (options.captures) fs.mkdirSync(options.captures, { recursive: true });

// ---------- Serveur de fichiers ----------
const TYPES = { ".wasm": "application/wasm", ".js": "application/javascript", ".html": "text/html",
  ".json": "application/json", ".png": "image/png", ".svg": "image/svg+xml", ".pck": "application/octet-stream" };
const COMPRESSIBLES = new Set([".wasm", ".js", ".html", ".json", ".svg"]);
const memoire = new Map();
function contenu(fichier) {
  if (!memoire.has(fichier)) {
    let brut = fs.readFileSync(fichier);
    if (fichier.endsWith(".html")) {
      brut = Buffer.from(brut.toString("utf8").replace(/"args":\[[^\]]*\]/, '"args":["--","--banc"]'));
    }
    const ext = path.extname(fichier);
    const entree = { brut, etag: '"' + crypto.createHash("sha1").update(brut).digest("hex").slice(0, 16) + '"' };
    if (fs.existsSync(fichier + ".br")) entree.br = fs.readFileSync(fichier + ".br");
    else if (COMPRESSIBLES.has(ext)) entree.zstd = zlib.zstdCompressSync(brut, { params: { [zlib.constants.ZSTD_c_compressionLevel]: 3 } });
    memoire.set(fichier, entree);
  }
  return memoire.get(fichier);
}
const fichiers = http.createServer((req, res) => {
  const url = new URL(req.url, "http://localhost");
  const fichier = path.join(dossier, path.normalize(decodeURIComponent(url.pathname)).replace(/^(\.\.[/\\])+/, ""));
  if (url.pathname === "/") return res.writeHead(302, { Location: "/index.html" }).end();
  if (!fichier.startsWith(dossier) || !fs.existsSync(fichier) || !fs.statSync(fichier).isFile()) return res.writeHead(404).end();
  const ext = path.extname(fichier);
  const c = contenu(fichier);
  const versionne = url.searchParams.has("v") || /\/index-[0-9a-f]{16}\./.test(url.pathname);
  res.setHeader("Content-Type", TYPES[ext] || "application/octet-stream");
  res.setHeader("Cache-Control", versionne ? "public, max-age=31536000, immutable" : "no-cache");
  res.setHeader("ETag", c.etag);
  res.setHeader("Vary", "Accept-Encoding");
  if (req.headers["if-none-match"] === c.etag) return res.writeHead(304).end();
  const accepte = req.headers["accept-encoding"] || "";
  let corps = c.brut;
  if (c.br && accepte.includes("br")) { corps = c.br; res.setHeader("Content-Encoding", "br"); }
  else if (c.zstd && accepte.includes("zstd")) { corps = c.zstd; res.setHeader("Content-Encoding", "zstd"); }
  res.setHeader("Content-Length", corps.length);
  res.end(corps);
});

// ---------- Serveurs dédiés ----------
const serveurs = {};
function demarrerServeur(arene, port) {
  const t0 = performance.now();
  const base = options["pck-serveur"] ? ["--main-pack", path.resolve(options["pck-serveur"])] : ["--path", projet];
  const jeu = spawn("godot", ["--headless", "--audio-driver", "Dummy", ...base, "--", "--serveur", "--arene", arene,
    "--bots", "3"], { env: { ...process.env, GOOGOO_PORT: String(port), GOOGOO_NOM: "Banc " + arene }, stdio: ["ignore", "pipe", "pipe"] });
  jeu.stderr.on("data", () => {});
  return new Promise((ok, erreur) => {
    const delai = setTimeout(() => erreur(Error("Démarrage du serveur " + arene + " expiré")), 60000);
    jeu.once("exit", code => { clearTimeout(delai); erreur(Error("Arrêt du serveur " + arene + " : " + code)); });
    let tampon = "";
    jeu.stdout.on("data", texte => {
      tampon += texte;
      if (tampon.includes("Serveur WebSocket")) {
        clearTimeout(delai);
        jeu.removeAllListeners("exit");
        jeu.stdout.removeAllListeners("data");
        jeu.stdout.on("data", () => {});
        serveurs[arene] = jeu;
        ok(performance.now() - t0);
      }
    });
  });
}

// ---------- Mesures dans la page ----------
function scriptPage() {
  window.banc = { marques: [], images: [], premierDessin: 0, longues: [], gl: [] };
  const journal = console.log;
  console.log = function (...args) {
    const texte = args.join(" ");
    if (texte.startsWith("BANC ")) window.banc.marques.push([texte.slice(5).split(" ")[0], performance.now()]);
    return journal.apply(this, args);
  };
  const prototype = WebGL2RenderingContext.prototype;
  for (const nom of ["drawArrays", "drawElements"]) {
    const original = prototype[nom];
    prototype[nom] = function (...a) {
      if (!window.banc.premierDessin) window.banc.premierDessin = performance.now();
      return original.apply(this, a);
    };
  }
  // Appels WebGL potentiellement synchrones : compilation des programmes et envois de textures.
  const familles = { compileShader: "compilation", linkProgram: "compilation", getShaderParameter: "compilation",
    getProgramParameter: "compilation", texImage2D: "textures", texSubImage2D: "textures", compressedTexImage2D: "textures",
    texImage3D: "textures", bufferData: "tampons", bufferSubData: "tampons" };
  for (const [nom, famille] of Object.entries(familles)) {
    const original = prototype[nom];
    prototype[nom] = function (...a) {
      const t = performance.now();
      const r = original.apply(this, a);
      const d = performance.now() - t;
      if (d > 0.2 || nom === "linkProgram") window.banc.gl.push([t, d, nom === "linkProgram" ? "programmes" : famille]);
      return r;
    };
  }
  function image(t) { window.banc.images.push(t); requestAnimationFrame(image); }
  requestAnimationFrame(image);
  try {
    new PerformanceObserver(liste => {
      for (const e of liste.getEntries()) window.banc.longues.push([e.startTime, e.duration]);
    }).observe({ type: "longtask", buffered: true });
  } catch (e) {}
}

function coutGL(gl, debut, fin) {
  const r = {};
  for (const [t, d, famille] of gl) {
    if (t < debut || t > fin) continue;
    if (famille === "programmes") r.programmes = (r.programmes || 0) + 1;
    else r[famille] = (r[famille] || 0) + d;
  }
  for (const k in r) r[k] = Math.round(r[k]);
  return r;
}
const relatives = (liste, debut, fin) => liste.filter(m => m[1] >= debut && m[1] <= fin).map(m => m[0] + "@" + Math.round(m[1] - debut));

function pauses(images, debut, fin) {
  let plus50 = 0, max = 0;
  for (let i = 1; i < images.length; i++) {
    if (images[i - 1] < debut || images[i] > fin) continue;
    const d = images[i] - images[i - 1];
    if (d > 50) plus50++;
    max = Math.max(max, d);
  }
  return { plus50, max: Math.round(max) };
}

async function ouvrirPage(contexte) {
  const page = await contexte.newPage();
  const cdp = await contexte.newCDPSession(page);
  await cdp.send("Network.enable");
  if (Number(options.debit) > 0) {
    const octets = Number(options.debit) * 1e6 / 8;
    await cdp.send("Network.emulateNetworkConditions", { offline: false, latency: Number(options.latence) || 0,
      downloadThroughput: octets, uploadThroughput: octets });
  }
  const reseau = { requetes: 0, octets: 0, parFichier: {}, statuts: {} };
  const urls = new Map();
  cdp.on("Network.responseReceived", e => {
    urls.set(e.requestId, e.response.url);
    reseau.statuts[e.response.status] = (reseau.statuts[e.response.status] || 0) + 1;
  });
  cdp.on("Network.requestServedFromCache", e => { reseau.statuts.cache = (reseau.statuts.cache || 0) + 1; });
  cdp.on("Network.loadingFinished", e => {
    const url = urls.get(e.requestId);
    if (!url || !url.startsWith("http://127.0.0.1")) return;
    reseau.requetes++;
    reseau.octets += e.encodedDataLength;
    const nom = path.basename(new URL(url).pathname);
    reseau.parFichier[nom] = (reseau.parFichier[nom] || 0) + e.encodedDataLength;
  });
  page.on("pageerror", e => console.error("Erreur page :", e.message));
  await page.addInitScript(scriptPage);
  return { page, reseau };
}

const attendreMarque = (page, nom, nombre = 1, delai = 180000) => page.waitForFunction(
  ([n, k]) => window.banc.marques.filter(m => m[0] === n).length >= k, [nom, nombre], { timeout: delai, polling: 20 });
const marques = page => page.evaluate(() => window.banc.marques);
const derniere = (liste, nom) => liste.filter(m => m[0] === nom).at(-1)[1];

async function chargerMenu(page, reseau) {
  const t0 = Date.now();
  const navigation = page.goto("http://127.0.0.1:" + fichiers.address().port + "/index.html");
  if (options.captures && !capturesFaites.has("page")) {
    capturesFaites.add("page");
    await page.waitForTimeout(400);
    await page.screenshot({ path: path.join(options.captures, "demarrage-page.png") });
  }
  await navigation;
  await attendreMarque(page, "menu_affiche");
  if (options.captures && !capturesFaites.has("menu")) {
    capturesFaites.add("menu");
    await page.screenshot({ path: path.join(options.captures, "menu.png") });
  }
  // L'utilisateur tape dès que le menu apparaît : première touche traitée = menu interactif.
  while (!(await page.evaluate(() => window.banc.marques.some(m => m[0] === "entree")))) {
    await page.keyboard.press("KeyJ");
    await page.waitForTimeout(20);
    if (Date.now() - t0 > 180000) throw Error("Menu jamais interactif");
  }
  const m = await marques(page);
  const ressources = await page.evaluate(() => Object.fromEntries(performance.getEntriesByType("resource")
    .map(r => [r.name.split("/").pop().split("?")[0], Math.round(r.responseEnd)])));
  const banc = await page.evaluate(() => ({ premierDessin: window.banc.premierDessin, images: window.banc.images, gl: window.banc.gl }));
  const menu = derniere(m, "menu_affiche"), entree = derniere(m, "entree");
  return {
    octets: reseau.octets, requetes: reseau.requetes, statuts: { ...reseau.statuts }, parFichier: { ...reseau.parFichier },
    wasmRecu: ressources[Object.keys(ressources).find(k => k.endsWith(".wasm"))],
    pckRecu: ressources[Object.keys(ressources).find(k => k.endsWith(".pck"))],
    moteur: Math.round(derniere(m, "moteur")), premiereImage: Math.round(banc.premierDessin),
    menuAffiche: Math.round(menu), menuInteractif: Math.round(entree),
    pausesChargement: pauses(banc.images, 0, menu), pausesMenu: pauses(banc.images, menu, entree),
    glChargement: coutGL(banc.gl, 0, menu), reperes: relatives(m, 0, entree),
  };
}

async function rejoindre(page, arene) {
  await page.waitForTimeout(1000);
  const avant = (await marques(page)).filter(m => m[0] === "jouable").length;
  const t0 = await page.evaluate(a => { const t = performance.now(); window.ggkBanc.rejoindre(a); return t; },
    "ws://127.0.0.1:" + (portBase + ARENES.indexOf(arene)));
  if (options.captures && !capturesFaites.has(arene)) {
    capturesFaites.add(arene);
    const etapes = (await marques(page)).filter(m => m[0] === "etape_40").length;
    await attendreMarque(page, "etape_40", etapes + 1);
    await page.screenshot({ path: path.join(options.captures, "chargement-" + arene + ".png") });
  }
  await attendreMarque(page, "jouable", avant + 1);
  const jouable = derniere(await marques(page), "jouable");
  await page.waitForTimeout(JEU_MS);
  const { images, gl } = await page.evaluate(() => ({ images: window.banc.images, gl: window.banc.gl }));
  return { arene, connexionJouable: Math.round(jouable - t0), pausesConnexion: pauses(images, t0, jouable),
    pausesJeu3s: pauses(images, jouable, jouable + JEU_MS), glConnexion: coutGL(gl, t0, jouable),
    reperes: relatives(await marques(page), t0, jouable) };
}

async function quitter(page) {
  const avant = (await marques(page)).filter(m => m[0] === "menu_affiche").length;
  const t0 = await page.evaluate(() => { const t = performance.now(); window.ggkBanc.quitter(); return t; });
  await attendreMarque(page, "menu_affiche", avant + 1);
  const t1 = derniere(await marques(page), "menu_affiche");
  const { images, gl } = await page.evaluate(() => ({ images: window.banc.images, gl: window.banc.gl }));
  return { retourMenu: Math.round(t1 - t0), pausesRetour: pauses(images, t0, t1), glRetour: coutGL(gl, t0, t1) };
}

async function principal() {
  const resultat = { etiquette: options.etiquette, date: new Date().toISOString(), debitMbits: Number(options.debit) || null,
    latenceMs: Number(options.latence) || 0, fichiers: {}, serveurs: {}, froid: {}, chaud: {} };
  for (const f of fs.readdirSync(dossier)) resultat.fichiers[f] = fs.statSync(path.join(dossier, f)).size;
  for (const [i, arene] of ARENES.entries()) {
    resultat.serveurs[arene] = Math.round(await demarrerServeur(arene, portBase + i));
  }
  await new Promise(ok => fichiers.listen(0, "127.0.0.1", ok));
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), "banc-chargement-"));
  const contexte = await chromium.launchPersistentContext(profil, { executablePath: process.env.BANC_CHROMIUM,
    viewport: { width: 1280, height: 720 }, args: ["--use-gl=angle", "--use-angle=" + (process.env.BANC_ANGLE || "gl"),
      "--ignore-gpu-blocklist", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"] });
  try {
    // 1. Cache vide, puis tout le trajet dans la même page.
    let { page, reseau } = await ouvrirPage(contexte);
    resultat.froid.menu = await chargerMenu(page, reseau);
    resultat.froid.parcours = [];
    for (const arene of ARENES) {
      const etape = await rejoindre(page, arene);
      Object.assign(etape, await quitter(page));
      resultat.froid.parcours.push(etape);
    }
    resultat.froid.octetsTotal = reseau.octets;
    await page.close();
    // 2. Cache chaud : une page neuve par arène.
    for (const arene of ARENES) {
      ({ page, reseau } = await ouvrirPage(contexte));
      const menu = await chargerMenu(page, reseau);
      resultat.chaud[arene] = { menu, connexion: await rejoindre(page, arene) };
      await page.close();
    }
  } finally {
    await contexte.close();
    fs.rmSync(profil, { recursive: true, force: true });
    fichiers.close();
    for (const jeu of Object.values(serveurs)) jeu.kill();
  }
  const texte = JSON.stringify(resultat, null, 1);
  if (options.sortie) fs.writeFileSync(options.sortie, texte);
  console.log(texte);
}
principal().catch(e => {
  console.error(e);
  for (const jeu of Object.values(serveurs)) jeu.kill();
  process.exit(1);
});
