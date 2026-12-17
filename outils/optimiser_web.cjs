// Prépare un export Web pour un cache navigateur durable et un transfert réduit.
//
//   node outils/optimiser_web.cjs <dossier de l'export web>
//
// 1. Empreintes : le moteur (index.wasm, index.js, worklets audio) devient index-<empreinte>.*
//    et le pack index-<empreinte>.pck. nginx les sert « immutable » : une visite suivante ne
//    retélécharge rien, et un déploiement qui ne change que le jeu garde le moteur en cache.
// 2. Brotli 11 : X.br à côté de chaque fichier texte ou binaire compressible (brotli_static).
//    Les .br déjà calculés sont réutilisés depuis ~/.cache/googookart/br (clé : SHA-256).
//    Le pack du jeu change à chaque version : niveau 4, 0,5 s au lieu de 3 min pour 4 % de plus.
//    Le pack PC, très peu téléchargé, n'est pas compressé.
const crypto = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const zlib = require("node:zlib");
const projet = path.resolve(__dirname, "../goo-goo-kart");

const dossier = path.resolve(process.argv[2] || "");
const html = path.join(dossier, "index.html");
if (!fs.existsSync(html) || !fs.existsSync(path.join(dossier, "index.wasm"))) {
  console.error("Usage : node outils/optimiser_web.cjs <dossier contenant index.html et index.wasm>");
  process.exit(2);
}
const empreinte = (...fichiers) => {
  const h = crypto.createHash("sha256");
  for (const f of fichiers) h.update(fs.readFileSync(path.join(dossier, f)));
  return h.digest("hex").slice(0, 16);
};
const cartes = {};
if (process.argv.includes("--cartes")) {
  for (const [scene, fichier] of require("./separer_cartes_web.cjs")(dossier, projet)) {
    const nom = "index-" + empreinte(fichier.nom) + ".pck";
    fs.renameSync(path.join(dossier, fichier.nom), path.join(dossier, nom));
    cartes[scene] = { nom, taille: fichier.taille };
  }
}

// Godot 4.7.2 mono-thread écrit six gains Web Audio et la vitesse à chaque
// mise à jour des sons 3D, y compris les canaux muets. Chaque écriture envoie
// un événement au moteur audio. Lire la valeur courante garde aussi les
// redémarrages de source corrects. Ne toucher qu'au gabarit release vérifié,
// avant de calculer son empreinte et de compresser le fichier.
const pont = path.join(dossier, "index.js");
let js = fs.readFileSync(pont, "utf8");
if (crypto.createHash("sha256").update(js).digest("hex") ===
    "33c94cb3175f3333b82e2a3be5e8e86f77986f0aa2042b1631f6367a4e5bb6ba") {
  for (const canal of ["L", "R", "SL", "SR", "C", "LFE"]) {
    const gain = `this._${canal.toLowerCase()}.gain.value`;
    const volume = `volume[GodotAudio.GodotChannel.CHANNEL_${canal}]??0`;
    js = js.replace(`${gain}=${volume}`, `if(${gain}!==(${volume}))${gain}=${volume}`);
  }
  const vitesse = "this._source.playbackRate.value";
  const taux = "this.getPlaybackRate()*this.getPitchScale()";
  js = js.replace(`${vitesse}=${taux}`,
    `const taux=${taux};if(${vitesse}!==Math.fround(taux))${vitesse}=taux`);
  fs.writeFileSync(pont, js);
} else {
  console.warn("Gabarit Web différent, pont audio laissé intact.");
}

const moteur = "index-" + empreinte("index.wasm", "index.js");
const pack = "index-" + empreinte("index.pck") + ".pck";
const renommages = { "index.wasm": moteur + ".wasm", "index.js": moteur + ".js", "index.pck": pack,
  "index.audio.worklet.js": moteur + ".audio.worklet.js",
  "index.audio.position.worklet.js": moteur + ".audio.position.worklet.js" };
for (const [ancien, nouveau] of Object.entries(renommages)) {
  if (fs.existsSync(path.join(dossier, ancien))) fs.renameSync(path.join(dossier, ancien), path.join(dossier, nouveau));
}

let page = fs.readFileSync(html, "utf8");
const motif = /const GODOT_CONFIG = (\{.*\});/;
const config = JSON.parse(page.match(motif)[1]);
config.executable = moteur;
config.mainPack = pack;
config.fileSizes = Object.fromEntries(Object.entries(config.fileSizes).map(([nom, taille]) => [renommages[nom] || nom, taille]));
page = page.replace(motif, () => "const GODOT_CONFIG = " + JSON.stringify(config) + ";");
const script = /src="index\.js(\?v=[^"]*)?"/;
if (!script.test(page)) throw Error("Balise <script src=\"index.js\"> introuvable");
page = page.replace(script, `src="${moteur}.js"`);

// 3. Musiques exclues du pack web (exclude_filter du préréglage « Web ») : servies à côté,
//    sous un nom à empreinte, et annoncées au jeu par window.GGK_MUSIQUES (core/musiques.gd).
const preset = fs.readFileSync(path.join(projet, "export_presets.cfg"), "utf8").split(/^\[preset\.\d+\]$/m)
  .find(bloc => /^name="Web"$/m.test(bloc));
const exclusions = (preset.match(/^exclude_filter="([^"]*)"$/m) || [, ""])[1].split(",").map(f => f.trim());
const musiques = {};
for (const motif of exclusions.filter(f => /^ui\/musique\/[^*?]+\.ogg$/.test(f))) {
  const nom = "index-" + crypto.createHash("sha256").update(fs.readFileSync(path.join(projet, motif))).digest("hex").slice(0, 16) + ".ogg";
  fs.copyFileSync(path.join(projet, motif), path.join(dossier, nom));
  musiques["res://" + motif] = nom;
}
if (Object.keys(musiques).length) {
  page = page.replace("</head>", `<script>window.GGK_MUSIQUES = ${JSON.stringify(musiques)};</script>\n\t</head>`);
}

// Le même nom de cache que le pack principal, avec une empreinte par circuit.
const trajectoires = {};
for (const fichier of fs.readdirSync(dossier)) {
  const circuit = /^trajectoires-([a-z0-9_]+)\.pck$/.exec(fichier)?.[1];
  if (!circuit) continue;
  const nom = "index-" + empreinte(fichier) + ".pck";
  fs.renameSync(path.join(dossier, fichier), path.join(dossier, nom));
  trajectoires[circuit] = nom;
}
if (Object.keys(trajectoires).length) {
  page = page.replace("</head>", `<script>window.GGK_TRAJECTOIRES = ${JSON.stringify(trajectoires)};</script>\n\t</head>`);
}
if (Object.keys(cartes).length) {
  const code = fs.readFileSync(path.join(projet, "web/cartes.js"), "utf8");
  page = page.replace("</head>", `<script>window.GGK_CARTES = ${JSON.stringify(cartes)};\n${code}</script>\n\t</head>`);
}
fs.writeFileSync(html, page);

const cache = path.join(process.env.XDG_CACHE_HOME || path.join(os.homedir(), ".cache"), "googookart", "br");
fs.mkdirSync(cache, { recursive: true });
const packs = new Set([pack, ...Object.values(trajectoires), ...Object.values(cartes).map(fichier => fichier.nom)]);
let total = 0, compresse = 0;
for (const nom of fs.readdirSync(dossier)) {
  if (!/\.(wasm|pck|js|html|json|svg)$/.test(nom) || nom === "statut.json" || nom === "GooGooKart-PC.pck") continue;
  const brut = fs.readFileSync(path.join(dossier, nom));
  if (packs.has(nom)) {
    const br = zlib.brotliCompressSync(brut, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 4,
      [zlib.constants.BROTLI_PARAM_LGWIN]: 24, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: brut.length } });
    fs.writeFileSync(path.join(dossier, nom + ".br"), br);
    total += brut.length;
    compresse += br.length;
    continue;
  }
  const cle = path.join(cache, crypto.createHash("sha256").update(brut).digest("hex") + ".br");
  if (!fs.existsSync(cle)) {
    const br = zlib.brotliCompressSync(brut, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 11,
      [zlib.constants.BROTLI_PARAM_LGWIN]: 24, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: brut.length } });
    fs.writeFileSync(cle + ".tmp", br);
    fs.renameSync(cle + ".tmp", cle);
  }
  const taille = fs.statSync(cle).size;
  if (taille < brut.length * 0.95) {
    fs.copyFileSync(cle, path.join(dossier, nom + ".br"));
    total += brut.length;
    compresse += taille;
  }
}
console.log(`Moteur ${moteur}, pack ${pack} ; brotli : ${(total / 1e6).toFixed(1)} Mo → ${(compresse / 1e6).toFixed(1)} Mo`);
