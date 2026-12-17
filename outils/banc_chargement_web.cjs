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
// --menu-seul 1 lance uniquement le menu à froid puis à chaud, sans serveur Godot.
// --navigateur firefox utilise Firefox et les compteurs Resource Timing, sans simulation réseau/CPU.
// --arenes palais limite les connexions aux arènes demandées.
// --pistes googoo,voie_lardon ajoute des mesures de courses locales en solo.
// --course-seule 1 mesure seulement le démarrage direct des pistes demandées.
// --cpu 4 applique le ralentissement simulé de Chromium au fil principal.
// BANC_ANGLE=swiftshader force le rendu logiciel. Sous Linux sans fenêtre,
// BANC_ANGLE=vulkan permet de demander ANGLE/Vulkan ; vérifier le champ « rendu ».
//
// Le jeu est lancé avec « -- --banc » : il journalise « BANC moteur|menu_affiche|entree|
// rejoindre|jouable » et expose window.ggkBanc.rejoindre(adresse) et .quitter().
// Parcours :
//   1. profil neuf (cache vide) : menu, Palais, retour, Docks, retour, Mine, retour ;
//   2. même profil (cache chaud), une page neuve par arène : menu puis première connexion.
// Les serveurs dédiés headless sont démarrés un par un (temps de démarrage mesuré).
// Un processus lourd à la fois : lancer avec « flock /tmp/googookart-banc.lock nice -n 10 ».
const { chromium, firefox } = require("playwright");
const { spawn } = require("node:child_process");
const crypto = require("node:crypto");
const fs = require("node:fs");
const http = require("node:http");
const os = require("node:os");
const path = require("node:path");
const zlib = require("node:zlib");

const options = { captures: "", debit: 0, latence: 0, cpu: 1, "menu-seul": "0", sortie: "", etiquette: "", "pck-serveur": "", port: "19310" };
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
const menuSeul = options["menu-seul"] === "1";
const courseSeule = options["course-seule"] === "1";
const ARENES = menuSeul || courseSeule || options.arenes === "" ? [] : (options.arenes || "palais,docks,mine").split(",");
const PISTES = menuSeul || !options.pistes ? [] : options.pistes.split(",");
if (PISTES.some(piste => !/^[a-z0-9_]+$/.test(piste))) throw Error("Indiquer des identifiants de piste.");
const avecFirefox = options.navigateur === "firefox";
if (avecFirefox && (Number(options.debit) || Number(options.cpu) !== 1)) {
  throw Error("La simulation du réseau et du CPU nécessite Chromium.");
}
const portBase = Number(options.port);
const JEU_MS = 3000;
const MENU_MS = 5000;
const capturesFaites = new Set();
if (options.captures) fs.mkdirSync(options.captures, { recursive: true });

// ---------- Serveur de fichiers ----------
const TYPES = { ".wasm": "application/wasm", ".js": "application/javascript", ".html": "text/html",
  ".json": "application/json", ".png": "image/png", ".svg": "image/svg+xml", ".pck": "application/octet-stream", ".ogg": "audio/ogg" };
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
    // La page est modifiée ci-dessus (arguments du banc) : son .br ne correspond plus.
    if (fs.existsSync(fichier + ".br") && ext !== ".html") entree.br = fs.readFileSync(fichier + ".br");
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
  const piste = url.searchParams.get("piste");
  if (ext === ".html" && piste && PISTES.includes(piste)) {
    const args = ["--", "--banc", "--solo", "--mode", "course", "--piste",
      `res://modes/course/${piste}/${piste}.tscn`, "--balade", "0"];
    return res.end(c.brut.toString("utf8").replace('"args":["--","--banc"]', '"args":' + JSON.stringify(args)));
  }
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
  jeu.stderr.on("data", texte => {
    if (/SCRIPT ERROR|Parse Error/.test(texte)) console.error("Serveur " + arene + " :", String(texte).slice(0, 400));
  });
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
  window.banc = { marques: [], images: [], premierDessin: 0, longues: [], gl: [], wasm: [], rendu: "" };
  const barres = new WeakSet();
  new MutationObserver(() => {
    const style = document.getElementById("ggk-chargement")?.firstChild?.style;
    if (!style || barres.has(style)) return;
    barres.add(style);
    let effetsEnCours = false;
    Object.defineProperty(style, "transform", {
      get() { return style.getPropertyValue("transform"); },
      set(valeur) {
        const progression = Number(valeur.match(/^scaleX\(([^)]+)\)$/)?.[1]);
        if (progression === 0.7 && !effetsEnCours) {
          effetsEnCours = true;
          window.banc.marques.push(["effets_debut", performance.now()]);
        } else if (effetsEnCours && progression > 0.7) {
          effetsEnCours = false;
          window.banc.marques.push(["effets_fin", performance.now()]);
        }
        style.setProperty("transform", valeur);
      },
    });
  }).observe(document, { subtree: true, childList: true });
  for (const nom of ["compileStreaming", "instantiateStreaming", "compile", "instantiate"]) {
    const original = WebAssembly[nom];
    if (!original) continue;
    WebAssembly[nom] = function (...args) {
      const debut = performance.now();
      const promesse = original.apply(this, args);
      promesse.then(resultat => {
        const fin = performance.now();
        const exports = (resultat.instance || resultat).exports;
        const memoire = exports && Object.values(exports).find(valeur => valeur instanceof WebAssembly.Memory);
        window.banc.wasm.push({ nom, debut, fin, memoireInitiale: memoire?.buffer.byteLength });
      }, () => {});
      return promesse;
    };
  }
  const obtenirContexte = HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext = function (type, ...args) {
    const gl = obtenirContexte.call(this, type, ...args);
    if (type === "webgl2" && gl && !window.banc.rendu) {
      const info = gl.getExtension("WEBGL_debug_renderer_info");
      window.banc.rendu = info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
    }
    return gl;
  };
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
// Repères « nom@ms(+programmes WebGL liés depuis le repère précédent) ».
const relatives = (liste, debut, fin, gl = []) => {
  let avant = debut;
  return liste.filter(m => m[1] >= debut && m[1] <= fin).map(m => {
    const liens = gl.filter(([t, , f]) => f === "programmes" && t >= avant && t < m[1]).length;
    avant = m[1];
    return m[0] + "@" + Math.round(m[1] - debut) + (liens ? `(+${liens}p)` : "");
  });
};

function pauses(images, debut, fin) {
  let plus50 = 0, max = 0;
  for (let i = 1; i < images.length; i++) {
    const d = Math.min(images[i], fin) - Math.max(images[i - 1], debut);
    if (d > 50) plus50++;
    max = Math.max(max, d);
  }
  return { plus50, max: Math.round(max) };
}

function mesureEffets(marques, images, debut, fin) {
  const borne = nom => marques.find(([repere, t]) => repere === nom && t >= debut && t <= fin)?.[1];
  const premier = borne("effets_debut"), dernier = borne("effets_fin");
  if (premier !== undefined && dernier !== undefined)
    return { duree: Math.round(dernier - premier), ...pauses(images, premier, dernier) };
  return null;
}

async function ouvrirPage(contexte) {
  const page = await contexte.newPage();
  const reseau = { requetes: 0, octets: 0, parFichier: {}, statuts: {} };
  if (!avecFirefox) await mesurerCDP(contexte, page, reseau);
  page.on("pageerror", e => console.error("Erreur page :", e.message));
  page.on("console", m => { if (["error", "warning"].includes(m.type()) && !m.text().includes("api/salons") && !/Failed to (fetch|load resource)/.test(m.text())) console.error("Console :", m.text().slice(0, 300)); });
  page.on("requestfailed", r => console.error("Requête échouée :", r.url(), r.failure()?.errorText));
  await page.addInitScript(scriptPage);
  return { page, reseau };
}

async function mesurerCDP(contexte, page, reseau) {
  const cdp = await contexte.newCDPSession(page);
  await cdp.send("Network.enable");
  if (Number(options.cpu) > 1) {
    await cdp.send("Emulation.setCPUThrottlingRate", { rate: Number(options.cpu) });
  }
  if (Number(options.debit) > 0) {
    const octets = Number(options.debit) * 1e6 / 8;
    await cdp.send("Network.emulateNetworkConditions", { offline: false, latency: Number(options.latence) || 0,
      downloadThroughput: octets, uploadThroughput: octets });
  }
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
}

async function attendreMarque(page, nom, nombre = 1, delai = 180000) {
  try {
    await page.waitForFunction(([n, k]) => window.banc.marques.filter(m => m[0] === n).length >= k,
      [nom, nombre], { timeout: delai, polling: 20 });
  } catch (e) {
    const dernieres = await page.evaluate(() => window.banc.marques.slice(-12)).catch(() => []);
    console.error(`Repère « ${nom} » n° ${nombre} absent ; derniers :`, dernieres.map(m => m[0] + "@" + Math.round(m[1])).join(" "));
    throw e;
  }
}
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
  const octetsMenu = avecFirefox ? await page.evaluate(() => performance.getEntriesByType("resource")
    .reduce((total, entree) => total + entree.transferSize, 0)) : reseau.octets;
  // Avec la page de démarrage du jeu (window.ggkPret), le menu n'est montré qu'une fois fluide.
  if (await page.evaluate(() => typeof window.ggkPret === "function")) await attendreMarque(page, "menu_revele");
  if (options.captures && !capturesFaites.has("menu")) {
    capturesFaites.add("menu");
    await page.screenshot({ path: path.join(options.captures, "menu.png") });
  }
  // Menu interactif : fin du dernier intervalle d'image > 50 ms dans les 5 s qui suivent
  // l'affichage. Ensuite, un clic ou une touche est traité en moins de 50 ms.
  await page.waitForTimeout(MENU_MS);
  const m = await marques(page);
  const ressources = await page.evaluate(() => Object.fromEntries(performance.getEntriesByType("resource")
    .map(r => [r.name.split("/").pop().split("?")[0], {
      fin: Math.round(r.responseEnd), transfert: r.transferSize, encode: r.encodedBodySize, decode: r.decodedBodySize,
    }])));
  if (avecFirefox) {
    reseau.parFichier = Object.fromEntries(Object.entries(ressources).map(([nom, entree]) => [nom, entree.transfert]));
    reseau.requetes = Object.keys(ressources).length;
    reseau.octets = Object.values(reseau.parFichier).reduce((total, taille) => total + taille, 0);
  }
  const banc = await page.evaluate(() => window.banc);
  const menu = (m.some(x => x[0] === "menu_revele") ? derniere : (l, n) => derniere(l, "menu_affiche"))(m, "menu_revele");
  let entree = menu;
  for (let i = 1; i < banc.images.length; i++) {
    const [a, b] = [banc.images[i - 1], banc.images[i]];
    if (b > menu && a < menu + MENU_MS && b - a > 50) entree = b;
  }
  return {
    octetsMenu, octets: reseau.octets, requetes: reseau.requetes, statuts: { ...reseau.statuts }, parFichier: { ...reseau.parFichier },
    wasmRecu: ressources[Object.keys(ressources).find(k => k.endsWith(".wasm"))]?.fin,
    pckRecu: ressources[Object.keys(ressources).find(k => k.endsWith(".pck"))]?.fin,
    ressources, wasm: banc.wasm, rendu: banc.rendu,
    moteur: Math.round(derniere(m, "moteur")), premiereImage: Math.round(banc.premierDessin),
    menuDessine: Math.round(derniere(m, "menu_affiche")), menuAffiche: Math.round(menu), menuInteractif: Math.round(entree),
    pausesChargement: pauses(banc.images, 0, menu), pausesMenu: pauses(banc.images, menu, menu + MENU_MS),
    glChargement: coutGL(banc.gl, 0, menu), glMenu: coutGL(banc.gl, menu, menu + MENU_MS),
    reperes: relatives(m, 0, menu + MENU_MS, banc.gl),
  };
}

async function rejoindre(page, arene) {
  await page.waitForTimeout(1000);
  const avant = (await marques(page)).filter(m => m[0] === "jouable").length;
  const t0 = await page.evaluate(([a, id]) => { const t = performance.now(); window.ggkBanc.rejoindre(a, id); return t; },
    ["ws://127.0.0.1:" + (portBase + ARENES.indexOf(arene)), arene]);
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
  const m = await marques(page);
  return { arene, connexionJouable: Math.round(jouable - t0), pausesConnexion: pauses(images, t0, jouable),
    effets: mesureEffets(m, images, t0, jouable), pausesJeu3s: pauses(images, jouable, jouable + JEU_MS),
    glConnexion: coutGL(gl, t0, jouable), glJeu3s: coutGL(gl, jouable, jouable + JEU_MS),
    reperes: relatives(m, t0, jouable, gl) };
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
    latenceMs: Number(options.latence) || 0, cpu: Number(options.cpu), fichiers: {}, serveurs: {}, froid: {}, chaud: {} };
  for (const f of fs.readdirSync(dossier)) resultat.fichiers[f] = fs.statSync(path.join(dossier, f)).size;
  for (const [i, arene] of ARENES.entries()) {
    resultat.serveurs[arene] = Math.round(await demarrerServeur(arene, portBase + i));
  }
  await new Promise(ok => fichiers.listen(0, "127.0.0.1", ok));
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), "banc-chargement-"));
  const parametresNavigateur = { executablePath: process.env.BANC_CHROMIUM,
    viewport: { width: 1280, height: 720 }, args: ["--use-gl=angle", "--use-angle=" + (process.env.BANC_ANGLE || "gl"),
      "--ignore-gpu-blocklist", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required",
      "--mute-audio", "--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1"] };
  const navigateur = avecFirefox ? firefox : chromium;
  const parametres = avecFirefox ? {
    viewport: parametresNavigateur.viewport,
    proxy: { server: "http://127.0.0.1:9", bypass: "127.0.0.1" },
    firefoxUserPrefs: { "media.volume_scale": "0.0" },
  } : parametresNavigateur;
  if (!courseSeule) {
    const contexte = await navigateur.launchPersistentContext(profil, parametres);
    resultat.navigateur = contexte.browser()?.version();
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
      resultat.froid.marques = (await marques(page)).map(m => m[0] + "@" + Math.round(m[1]));
      await page.close();
      // 2. Cache chaud, une page neuve par arène.
      if (!ARENES.length) {
        ({ page, reseau } = await ouvrirPage(contexte));
        resultat.chaud.menu = await chargerMenu(page, reseau);
        await page.close();
      }
      for (const arene of ARENES) {
        ({ page, reseau } = await ouvrirPage(contexte));
        const menu = await chargerMenu(page, reseau);
        resultat.chaud[arene] = { menu, connexion: await rejoindre(page, arene) };
        await page.close();
      }
    } finally {
      await contexte.close();
    }
  }
  fs.rmSync(profil, { recursive: true, force: true });
  // 3. Partie solo (?solo=1, Palais et 7 bots) dans un profil neuf : ni cache HTTP
  // ni cache de programmes WebGL de Chromium.
  if (!menuSeul) {
    if (PISTES.length) {
      resultat.coursesSolo = {};
      for (const piste of PISTES) resultat.coursesSolo[piste] = await mesurerSolo(navigateur, parametres, piste);
    } else resultat.solo = await mesurerSolo(navigateur, parametres);
  }
  fichiers.close();
  for (const jeu of Object.values(serveurs)) jeu.kill();
  const texte = JSON.stringify(resultat, null, 1);
  if (options.sortie) fs.writeFileSync(options.sortie, texte);
  console.log(texte);
}

async function mesurerSolo(navigateur, parametresNavigateur, piste = "") {
  const profilSolo = fs.mkdtempSync(path.join(os.tmpdir(), "banc-chargement-"));
  const contexteSolo = await navigateur.launchPersistentContext(profilSolo, parametresNavigateur);
  try {
    const { page } = await ouvrirPage(contexteSolo);
    await page.goto("http://127.0.0.1:" + fichiers.address().port + "/index.html?solo=1&piste=" + piste);
    await attendreMarque(page, "jouable");
    const m = await marques(page);
    const jouable = derniere(m, "jouable");
    const debut = derniere(m, "etape_10");
    await page.waitForTimeout(JEU_MS);
    const solo = await page.evaluate(() => ({ images: window.banc.images, gl: window.banc.gl }));
    return { jouable: Math.round(jouable), chargement: Math.round(jouable - debut),
      pausesChargement: pauses(solo.images, debut, jouable), effets: mesureEffets(m, solo.images, debut, jouable),
      pausesJeu3s: pauses(solo.images, jouable, jouable + JEU_MS), gl: coutGL(solo.gl, 0, jouable),
      glJeu3s: coutGL(solo.gl, jouable, jouable + JEU_MS), reperes: relatives(m, 0, jouable, solo.gl) };
  } finally {
    await contexteSolo.close();
    fs.rmSync(profilSolo, { recursive: true, force: true });
  }
}
principal().catch(e => {
  console.error(e);
  for (const jeu of Object.values(serveurs)) jeu.kill();
  process.exit(1);
});
