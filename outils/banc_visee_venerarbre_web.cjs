// Partie multijoueur avec serveur dédié local et client WASM fenêtré sous Xvfb.
// Le clavier et la souris entrent par X11 (outils/x11_entrees.py).
// Mesure le tangage/lacet de la caméra à chaque image (--mesure-visee côté client).
//   godot --headless --path goo-goo-kart --export-release Web <dossier>/index.html
//   NODE_PATH=~/.local/share/googookart-outils/node_modules xvfb-run -a -s "-screen 0 1280x800x24" \
//     node outils/banc_visee_venerarbre_web.cjs <dossier>
// NAVIGATEUR=firefox pour Firefox. TRACE_VISEE=<fichier.csv> conserve chaque image.
// --ozone-platform=x11 : sans lui, Chromium s'ouvre sur la session Wayland et non sur Xvfb.
// Code 0 : le tir ne touche jamais la visée, la caméra suit la souris image par image.
delete process.env.WAYLAND_DISPLAY;
const { chromium, firefox } = require("playwright");
const FIREFOX = process.env.NAVIGATEUR === "firefox";
const { spawn } = require("node:child_process");
const readline = require("node:readline");
const path = require("node:path");
const fs = require("node:fs");
const http = require("node:http");
const os = require("node:os");

const projet = path.resolve(__dirname, "../goo-goo-kart");
const godot = process.env.GODOT || path.join(os.homedir(), ".local/bin/godot");
const port = process.env.GOOGOO_PORT || "19157";
const adresse = "ws://127.0.0.1:" + port;
const dossier = path.resolve(process.argv[2] || "");
const SENSIBILITE = 0.0025; // rad par px CSS attendus (ui/venerarbre_controles.gd)
const TOLERANCE = 0.00001; // rad, soit 0,004 px à la sensibilité par défaut
const attendre = ms => new Promise(resolve => setTimeout(resolve, ms));
const deg = r => (r * 180 / Math.PI).toFixed(2);

const fichiers = http.createServer((req, res) => {
  const nom = path.basename(new URL(req.url, "http://localhost").pathname);
  const chemin = path.join(dossier, nom);
  if (!fs.existsSync(chemin) || !fs.statSync(chemin).isFile()) return res.writeHead(404).end();
  const types = { ".js": "application/javascript", ".wasm": "application/wasm", ".html": "text/html", ".png": "image/png" };
  res.setHeader("Content-Type", types[path.extname(nom)] || "application/octet-stream");
  if (nom === "index.html") {
    res.end(fs.readFileSync(chemin, "utf8").replace('"args":[]',
      '"args":JSON.parse(new URLSearchParams(location.search).get("args"))'));
  } else fs.createReadStream(chemin).pipe(res);
});

const processus = [];
function lancer(...args) {
  const proc = spawn(godot, ["--headless", "--audio-driver", "Dummy", "--path", projet,
    "--", "--scenario-bonus", "venerarbre", "--journal", ...args], { env: { ...process.env, GOOGOO_PORT: port } });
  processus.push(proc);
  const pair = { proc, log: "" };
  proc.stdout.on("data", d => pair.log += d);
  proc.stderr.on("data", d => pair.log += d);
  return pair;
}
async function attendreTrace(pair, trace, limite = 600) {
  for (let i = 0; i < limite; i++) {
    if (pair.log.includes(trace)) return;
    if (pair.proc.exitCode !== null) break;
    await attendre(100);
  }
  throw Error(trace + " absent : " + pair.log.slice(-1500));
}

// Entrées X11 réelles.
const x = spawn("python3", [path.join(__dirname, "x11_entrees.py")], { stdio: ["pipe", "pipe", "inherit"] });
processus.push(x);
const enAttente = [];
readline.createInterface({ input: x.stdout }).on("line", () => enAttente.shift()?.());
const X = commande => new Promise(resolve => { enAttente.push(resolve); x.stdin.write(commande + "\n"); });

async function attendreCondition(condition, libelle) {
  const fin = Date.now() + 5000;
  while (!condition()) {
    if (Date.now() >= fin) throw Error(libelle);
    await attendre(5);
  }
}

(async () => {
  if (!fs.existsSync(path.join(dossier, "index.html"))) throw Error("Dossier d'export web attendu en argument");
  await new Promise(resolve => fichiers.listen(0, "127.0.0.1", resolve));
  const serveur = lancer("--serveur", "--joueurs-min", "2");
  await attendreTrace(serveur, "Serveur WebSocket");
  const navigateur = FIREFOX
    ? await firefox.launch({ headless: false, executablePath: process.env.FIREFOX_BIN, env: { ...process.env, MOZ_ENABLE_WAYLAND: "0" },
      args: ["--width", "1000", "--height", "640"], firefoxUserPrefs: { "webgl.force-enabled": true } })
    : await chromium.launch({ headless: false, args: ["--no-sandbox", "--ozone-platform=x11", "--use-angle=swiftshader",
    "--enable-unsafe-swiftshader", "--window-position=0,0", "--window-size=1000,640"] });
  const echecs = [];
  try {
    const page = await navigateur.newPage({ viewport: null });
    const traces = [];
    const erreurs = [];
    const images = [];
    const mouvements = [];
    const lignes = ["phase,image,dx_css,dy_css,tir,vise,fov,coups,tangage_attendu,tangage_observe,lacet_attendu,lacet_observe"];
    let xCumule = 0, yCumule = 0, coups = 0;
    page.on("console", m => {
      const t = m.text();
      traces.push(t);
      const champs = t.split(" ");
      if (t.startsWith("Banc souris ")) {
        const [dx, dy, boutons] = champs.slice(2).map(Number);
        xCumule += dx;
        yCumule += dy;
        mouvements.push({ dx, dy, boutons });
      } else if (t === "Visée coup") {
        coups++;
      } else if (t.startsWith("Visée image ")) {
        const [image, tangage, lacet, tir, vise, fov, active] = champs.slice(2).map(Number);
        images.push({ image, tangage, lacet, tir, vise, fov, active, coups, xCumule, yCumule });
      }
      if (/SCRIPT ERROR|Parse Error|^ERROR:/i.test(t)) erreurs.push(t);
    });
    page.on("pageerror", e => erreurs.push(e.message));
    await page.addInitScript(() => {
      // Même fil que Godot. L'ordre des événements DOM et de frame_pre_draw
      // associe les pixels réellement livrés à leur première image affichée.
      window.addEventListener("pointermove", e => {
        if (e.isTrusted && e.pointerType === "mouse" && document.pointerLockElement) {
          console.log("Banc souris " + [e.movementX, e.movementY, e.buttons].join(" "));
        }
      }, true);
      const demander = Element.prototype.requestPointerLock;
      Element.prototype.requestPointerLock = function (...args) {
        console.log("Demande de verrou");
        return demander.apply(this, args);
      };
      document.addEventListener("pointerlockchange", () => console.log("Verrou pointeur " + !!document.pointerLockElement));
      window.addEventListener("blur", () => console.log("Perte de focus"));
    });
    const args = ["--", "--rejoindre", adresse, "--pseudo", "A", "--pilote", "0", "--scenario-bonus", "venerarbre", "--journal", "--mesure-visee"];
    const enCours = page.waitForEvent("console", { predicate: m => m.text().includes("Partie reçue en_cours"), timeout: 120000 });
    enCours.catch(() => {});
    await page.goto(`http://127.0.0.1:${fichiers.address().port}/index.html?args=` + encodeURIComponent(JSON.stringify(args)));
    try { await attendreTrace(serveur, "Arrivée A"); }
    catch (e) { throw Error(e.message + "\nNavigateur :\n" + traces.slice(-30).join("\n")); }
    lancer("--rejoindre", adresse, "--pseudo", "B", "--pilote", "5");
    await enCours;
    await attendreTrace(serveur, "Vénérarbre prêt pour le contrôle navigateur", 900);
    await page.waitForTimeout(1500);
    await page.bringToFront();
    // Un point dans le canevas, hors du centre de verrouillage.
    const point = await page.evaluate(() => {
      const r = document.querySelector("canvas").getBoundingClientRect();
      const bord = (window.outerWidth - window.innerWidth) / 2;
      return [Math.round(window.screenX + bord + r.x + r.width * 0.62),
        Math.round(window.screenY + window.outerHeight - window.innerHeight - bord + r.y + r.height / 2)];
    });
    await X(`abs ${point[0]} ${point[1]}`);
    // Sans gestionnaire de fenêtres, un clic donne le focus clavier au canevas.
    await X("bouton 1 1"); await attendre(60); await X("bouton 1 0");
    await page.waitForTimeout(300);
    await page.waitForFunction(() => document.hasFocus() && document.activeElement === document.querySelector("canvas"));
    await X("touche v 1"); await attendre(100); await X("touche v 0");
    await attendreCondition(() => images.length > 0, "Vue à pied absente après V");
    if (!await page.evaluate(() => !!document.pointerLockElement)) {
      // Une activation sans verrou peut être suivie d'un clic de capture.
      console.log("Capture par clic gauche après V");
      await X("bouton 1 1"); await attendre(100); await X("bouton 1 0");
    }
    await page.waitForFunction(() => document.pointerLockElement === document.querySelector("canvas"));
    await attendreCondition(() => traces.includes("Verrou pointeur true"), "Notification de verrouillage absente");
    console.log((FIREFOX ? "Firefox " : "Chromium ") + navigateur.version() + ", pointeur verrouillé sur le canevas");
    const debutVerrou = traces.length;
    const derniere = () => images.at(-1);
    let finTrajet = mouvements.length;
    let masque = 0;

    function verifierImmobile() {
      const parasite = mouvements.slice(finTrajet).find(m => m.dx || m.dy);
      if (parasite) throw Error("Déplacement reçu souris immobile : " + JSON.stringify(parasite));
    }

    async function bouton(numero, appui) {
      const bit = numero === 1 ? 1 : 2;
      masque = appui ? masque | bit : masque & ~bit;
      await X("bouton " + numero + " " + Number(appui));
      await attendreCondition(() => derniere().tir === Number(!!(masque & 1))
        && derniere().vise === Number(!!(masque & 2)), "Commande Godot absente pour le masque " + masque);
    }

    async function trajet(dx, dy, pas = 1, intervalle = 16) {
      verifierImmobile();
      const avant = derniere();
      const debut = mouvements.length;
      await X(["rel", dx, dy, pas, intervalle].join(" "));
      // Barrière sur les pixels natifs affichés, jamais sur la rotation obtenue.
      await attendreCondition(() => derniere().xCumule === avant.xCumule + dx * pas
        && derniere().yCumule === avant.yCumule + dy * pas, "Déplacement X11 incomplet dans le DOM : " + [dx, dy, pas])
        .catch(e => { throw Error(e.message + ", reçu " + JSON.stringify(mouvements.slice(debut))); });
      for (const m of mouvements.slice(debut)) {
        if ((m.dx || m.dy) && (m.boutons !== masque || m.dx * dy !== m.dy * dx || m.dx * dx + m.dy * dy < 0))
          throw Error("Mouvement navigateur étranger au geste X11 : " + JSON.stringify(m));
      }
      finTrajet = mouvements.length;
    }

    async function balayage() {
      await trajet(0, -5, 24);
      await trajet(4, 5, 24);
      await trajet(-4, 0, 24);
    }

    async function mesurer(nom, geste, tirAttendu) {
      const reference = derniere();
      const debut = images.length;
      await geste();
      verifierImmobile();
      const lot = images.slice(debut);
      if (!lot.length) throw Error("Aucune image pour " + nom);
      let precedent = reference;
      let tangage = reference.tangage, lacet = reference.lacet;
      let maxT = 0, maxL = 0, ecarts = 0;
      for (const vue of lot) {
        const dx = vue.xCumule - precedent.xCumule, dy = vue.yCumule - precedent.yCumule;
        tangage = Math.max(-1.35, Math.min(1.35, tangage - dy * SENSIBILITE));
        lacet -= dx * SENSIBILITE;
        lacet = Math.atan2(Math.sin(lacet), Math.cos(lacet));
        const erreurT = Math.abs(vue.tangage - tangage);
        const dl = vue.lacet - lacet;
        const erreurL = Math.abs(Math.atan2(Math.sin(dl), Math.cos(dl)));
        maxT = Math.max(maxT, erreurT);
        maxL = Math.max(maxL, erreurL);
        if (!(erreurT <= TOLERANCE && erreurL <= TOLERANCE && vue.active)) ecarts++;
        lignes.push([nom, vue.image, dx, dy, vue.tir, vue.vise, vue.fov, vue.coups,
          tangage, vue.tangage, lacet, vue.lacet].join(","));
        precedent = vue;
      }
      const tirs = precedent.coups - reference.coups;
      console.log(nom + " : " + lot.length + " images, " + tirs + " tirs serveur, " + ecarts
        + " images en écart, maximum tangage " + deg(maxT) + "°, lacet " + deg(maxL) + "°");
      if (ecarts) echecs.push(nom + " : rotation incorrecte sur " + ecarts + " images");
      if (tirAttendu && tirs < 2) echecs.push(nom + " : moins de deux tirs confirmés par le serveur");
    }

    await mesurer("Sans tirer", balayage, false);
    await mesurer("Tir maintenu", async () => {
      await bouton(1, true);
      await balayage();
    }, true);
    await mesurer("Retour de butée en tirant", async () => {
      // Depuis le niveau : 480 px vers le haut, puis un geste qui atteint la butée.
      for (let i = 0; i < 5; i++) await trajet(0, -6, 16, 3);
      await trajet(0, -8, 20, 2);
      await trajet(3, 5, 8, 2); // les deux axes doivent répondre dès cette image
      await trajet(-6, 25, 4, 2);
      for (let i = 0; i < 4; i++) await trajet(0, 10, 10, 2);
    }, true);
    await mesurer("Zoom pendant le tir", async () => {
      await bouton(3, true);
      await balayage();
      await attendreCondition(() => derniere().fov === 45, "Le clic droit doit zoomer à 45°");
      await bouton(1, false);
    }, true);
    await mesurer("Tir pendant le zoom", async () => {
      await bouton(1, true);
      await balayage();
      // Un geste rapide en diagonale, puis le retour en deux temps.
      // Les trois mouvements X11 sont rendus sur des images distinctes.
      const dy = Math.round(await page.evaluate(() => innerHeight) * 0.60 / 16);
      await trajet(4, dy, 16, 2);
      await trajet(-4, -dy, 8, 2);
      await trajet(-4, -dy, 8, 2);
      await bouton(3, false);
      await bouton(1, false);
      await attendreCondition(() => derniere().fov === 75, "Retour à 75° après le zoom");
    }, true);
    await mesurer("Rafale immobile", async () => {
      await bouton(1, true);
      const debut = coups;
      await attendreCondition(() => coups >= debut + 4, "Rafale immobile sans tirs confirmés");
      await bouton(1, false);
    }, true);
    const changements = traces.slice(debutVerrou).filter(t => /^(Demande de verrou|Verrou pointeur|Perte de focus)/.test(t));
    if (changements.length) echecs.push("Capture interrompue en jeu : " + changements.join(", "));
    if (process.env.TRACE_VISEE) fs.writeFileSync(process.env.TRACE_VISEE, lignes.join("\n") + "\n");
    if (erreurs.length) echecs.push("erreurs : " + erreurs.join(" | "));
  } finally {
    await navigateur.close();
    for (const p of processus) p.kill();
    fichiers.close();
  }
  if (echecs.length) {
    console.log("ÉCHECS :\n - " + echecs.join("\n - "));
    process.exitCode = 1;
  } else console.log("Visée Vénérarbre navigateur : 0 échec");
})().catch(e => { console.error(e); for (const p of processus) p.kill(); process.exit(1); });
