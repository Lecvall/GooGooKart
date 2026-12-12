// Banc navigateur de la visée du Vénérarbre sur la VRAIE partie : serveur dédié
// local, client WASM dans un Chromium fenêtré sous Xvfb. Clavier et souris passent
// par de vrais événements X11 (outils/x11_entrees.py) : le verrouillage du pointeur
// et les pointermove sont ceux du navigateur, pas des événements CDP simulés.
// Mesure le tangage/lacet de la caméra à chaque image (--mesure-visee côté client).
//   godot --headless --path goo-goo-kart --export-release Web <dossier>/index.html
//   NODE_PATH=~/.local/share/googookart-outils/node_modules xvfb-run -a -s "-screen 0 1280x800x24" \
//     node outils/banc_visee_venerarbre_web.cjs <dossier>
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
const PIC = 500; // px CSS : ordre de grandeur des pics de recentrage relevés sous Windows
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

// « Visée image <image> <tangage caméra> <lacet caméra> <tangage> <lacet> <tir> ».
function lireImages(traces, depuis) {
  return traces.slice(depuis).map(t => t.match(/^Visée image (\d+) (\S+) (\S+) (\S+) (\S+) (\d)/)).filter(Boolean)
    .map(m => ({ image: +m[1], tangage: +m[2], lacet: +m[3], tir: m[6] === "1" }));
}
function derniere(traces) {
  for (let i = traces.length - 1; i >= 0; i--) if (traces[i].startsWith("Visée image")) return lireImages(traces, i)[0];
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
    page.on("console", m => {
      const t = m.text();
      traces.push(t);
      if (/SCRIPT ERROR|Parse Error|^ERROR:/i.test(t)) erreurs.push(t);
    });
    page.on("pageerror", e => erreurs.push(e.message));
    await page.addInitScript(() => {
      window.intervalles = [];
      let dernier;
      const image = t => { if (dernier !== undefined && window.mesure) window.intervalles.push(t - dernier); dernier = t; requestAnimationFrame(image); };
      requestAnimationFrame(image);
      window.mouvements = [];
      window.addEventListener("pointermove", e => { if (window.mesure) window.mouvements.push([e.movementX, e.movementY, e.buttons]); });
      window.demandesVerrou = 0;
      const demander = Element.prototype.requestPointerLock;
      Element.prototype.requestPointerLock = function (...a) { window.demandesVerrou++; console.log("Demande de verrou " + window.demandesVerrou); return demander.apply(this, a); };
      document.addEventListener("pointerlockchange", () => console.log("Verrou pointeur " + !!document.pointerLockElement));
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
    // Centre du canevas en coordonnées d'écran X11.
    const centre = await page.evaluate(() => {
      const r = document.querySelector("canvas").getBoundingClientRect();
      const bord = (window.outerWidth - window.innerWidth) / 2;
      return [Math.round(window.screenX + bord + r.x + r.width / 2),
        Math.round(window.screenY + window.outerHeight - window.innerHeight - bord + r.y + r.height / 2)];
    });
    await X(`abs ${centre[0]} ${centre[1]}`);
    // Sans gestionnaire de fenêtres, un clic donne le focus clavier au canevas.
    await X("bouton 1 1"); await attendre(60); await X("bouton 1 0");
    await page.waitForTimeout(300);
    console.log("Focus document :", await page.evaluate(() => document.hasFocus()), "centre écran", centre);
    await X("touche v 1"); await attendre(60); await X("touche v 0");
    for (let i = 0; i < 30 && !traces.some(t => t.startsWith("Visée image")); i++) await page.waitForTimeout(100);
    if (!traces.some(t => t.startsWith("Visée image"))) {
      // Firefox sans gestionnaire de fenêtres ignore le clavier X11 : V par le pilote.
      console.log("V transmis par Playwright");
      await page.keyboard.press("v");
    }
    for (let i = 0; i < 80 && !traces.some(t => t.startsWith("Visée image")); i++) await page.waitForTimeout(100);
    if (!traces.some(t => t.startsWith("Visée image"))) throw Error("Vue à pied absente :\n" + traces.slice(-40).join("\n"));
    await page.waitForTimeout(800);
    const verrou = await page.evaluate(() => !!document.pointerLockElement);
    console.log("Pointeur verrouillé après V :", verrou);
    if (!verrou) echecs.push("pointeur non verrouillé après V");
    await page.evaluate(() => window.mesure = true);

    // 1. Rafales de tir, souris immobile : la visée ne doit pas bouger.
    // Tout doit tenir dans les 15 s du Vénérarbre.
    for (let rafale = 0; rafale < 2; rafale++) {
      const avant = derniere(traces);
      const depuis = traces.length;
      await X("bouton 1 1");
      await page.waitForTimeout(400);
      await X("bouton 1 0");
      await page.waitForTimeout(300);
      const images = lireImages(traces, depuis);
      const ecartT = Math.max(...images.map(i => Math.abs(i.tangage - avant.tangage)));
      const ecartL = Math.max(...images.map(i => Math.abs(i.lacet - avant.lacet)));
      const tirs = images.filter(i => i.tir).length;
      console.log(`Rafale ${rafale + 1} : ${tirs} images en tir, tangage ${deg(avant.tangage)}° -> ${deg(images.at(-1).tangage)}°, écart max tangage ${deg(ecartT)}°, lacet ${deg(ecartL)}°`);
      if (process.env.DETAIL) for (const t of traces.slice(depuis)) if (/^(Visée entrée|Demande de verrou|Verrou)/.test(t)) console.log("   " + t);
      const redemandes = traces.slice(depuis).filter(t => t.startsWith("Demande de verrou")).length;
      if (redemandes) echecs.push(`rafale ${rafale + 1} : ${redemandes} nouvelle(s) demande(s) de verrou du pointeur alors qu'il est déjà verrouillé`);
      if (!tirs) echecs.push(`rafale ${rafale + 1} : aucun tir détecté`);
      if (ecartT > 1e-4 || ecartL > 1e-4) echecs.push(`rafale ${rafale + 1} : la visée a bougé (tangage ${deg(ecartT)}°, lacet ${deg(ecartL)}°)`);
    }

    // Vise un tangage donné par petits pointermove (moins de 100 px chacun, une image
    // chacun), corrigés d'après la mesure : vaut pour n'importe quelle sensibilité.
    async function viser(cible) {
      for (let essai = 0; essai < 6; essai++) {
        const t = derniere(traces).tangage;
        if (Math.abs(t - cible) < 0.004) return;
        let reste = Math.round((t - cible) / SENSIBILITE);
        while (reste) {
          const pas = Math.max(-80, Math.min(80, reste));
          reste -= pas;
          await page.evaluate(async dy => {
            window.dispatchEvent(new PointerEvent("pointermove", { bubbles: true, pointerType: "mouse", isPrimary: true, movementY: dy }));
            await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
          }, pas);
        }
        await page.waitForTimeout(250);
      }
    }

    // 2. Rafales pendant lesquelles le navigateur recentre le curseur verrouillé :
    // il émet une paire de mouvements opposés (+N puis -N, cf. Mozilla 1417702, pics
    // Chrome sous Windows), le retour arrivant dans une tâche, donc une image, plus
    // tard. Somme nulle : la visée doit revenir exactement au point visé.
    // Paire injectée en pointermove DOM (l'événement qu'écoute Godot 4.7) : sous X11,
    // Chromium rogne lui-même les grands mouvements verrouillés.
    for (const [rafale, [cible, pic]] of [[0, 500], [0.9, 200], [-0.9, -200]].entries()) {
      await viser(cible);
      const avant = derniere(traces);
      const depuis = traces.length;
      const nombre = await page.evaluate(() => window.mouvements.length);
      await X("bouton 1 1");
      await page.evaluate(async pic => {
        const c = document.querySelector("canvas").getBoundingClientRect();
        for (const dy of [-pic, pic]) {
          window.dispatchEvent(new PointerEvent("pointermove", { bubbles: true, pointerType: "mouse", isPrimary: true,
            buttons: 1, clientX: c.x + c.width / 2, clientY: c.y + c.height / 2, movementY: dy }));
          await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));
        }
      }, pic);
      await page.waitForTimeout(300);
      await X("bouton 1 0");
      await page.waitForTimeout(300);
      const images = lireImages(traces, depuis);
      if (!images.length) throw Error("Vue à pied terminée avant la fin des mesures");
      const recus = (await page.evaluate(() => window.mouvements)).slice(nombre).map(([, my]) => my);
      const ecart = images.at(-1).tangage - avant.tangage;
      const extremes = Math.max(...images.map(i => Math.abs(i.tangage - avant.tangage)));
      console.log(`Rafale avec recentrage ${rafale + 1} : movementY ${JSON.stringify(recus)} (somme ${recus.reduce((a, b) => a + b, 0)}), `
        + `tangage ${deg(avant.tangage)}° -> ${deg(images.at(-1).tangage)}° (écart final ${deg(ecart)}°, écart max ${deg(extremes)}°)`);
      if (Math.abs(ecart) > 1e-3) echecs.push(`rafale avec recentrage ${rafale + 1} : la visée finit décalée de ${deg(ecart)}°`);
    }
    await viser(0);

    // 3. Balayages réguliers (16 ms entre deux pas) : la caméra suit chaque image.
    for (const [nom, dx, dy, tir] of [["horizontal", 6, 0, false], ["vertical", 0, 4, false], ["en tirant", 0, -3, true]]) {
      const avant = derniere(traces);
      const depuis = traces.length;
      const pas = 40;
      const debutMouvements = await page.evaluate(() => window.mouvements.length);
      if (tir) await X("bouton 1 1");
      for (let i = 0; i < pas; i++) { await X(`rel ${dx} ${dy}`); await attendre(16); }
      if (tir) await X("bouton 1 0");
      await page.waitForTimeout(300);
      const images = lireImages(traces, depuis);
      const apres = images.at(-1);
      const attenduPixels = pas * (dx || dy);
      const obtenu = dx ? apres.lacet - avant.lacet : apres.tangage - avant.tangage;
      const variations = [];
      for (let i = 1; i < images.length; i++) variations.push(dx ? images[i].lacet - images[i - 1].lacet : images[i].tangage - images[i - 1].tangage);
      const enMouvement = variations.filter(v => Math.abs(v) > 1e-6);
      const pixelsVises = Math.abs(obtenu) / SENSIBILITE;
      const pasMax = Math.max(...variations.map(Math.abs));
      // Plus grand mouvement livré d'un bloc par le navigateur pendant le balayage.
      const livres = (await page.evaluate(() => window.mouvements)).slice(debutMouvements).map(([mx, my]) => Math.abs(dx ? mx : my));
      const blocNavigateur = Math.max(0, ...livres) * SENSIBILITE;
      console.log(`Balayage ${nom} : ${attenduPixels} px envoyés -> ${deg(obtenu)}° (${pixelsVises.toFixed(0)} px de visée), `
        + `${enMouvement.length} images en mouvement sur ${images.length}, plus grand pas ${deg(pasMax)}° (plus gros pointermove ${deg(blocNavigateur)}°)`);
      if (Math.sign(obtenu) !== -Math.sign(attenduPixels) || Math.abs(pixelsVises - Math.abs(attenduPixels)) > Math.abs(attenduPixels) * 0.05)
        echecs.push(`balayage ${nom} : ${deg(obtenu)}° pour ${attenduPixels} px (attendu ${deg(-SENSIBILITE * attenduPixels)}°)`);
      if (pasMax > Math.max(0.05, 4 * Math.abs(obtenu) / Math.max(1, enMouvement.length), 2.2 * blocNavigateur))
        echecs.push(`balayage ${nom} : saut de ${deg(pasMax)}° en une image (bloc navigateur ${deg(blocNavigateur)}°)`);
    }
    const intervalles = await page.evaluate(() => window.intervalles);
    const mouvements = await page.evaluate(() => window.mouvements);
    const pics = mouvements.filter(([mx, my]) => Math.abs(mx) > 40 || Math.abs(my) > 40);
    console.log(`pointermove navigateur : ${mouvements.length}, pics > 40 px : ${JSON.stringify(pics.slice(0, 8))}`);
    intervalles.sort((a, b) => a - b);
    console.log(`Images navigateur : ${intervalles.length}, intervalle médian ${intervalles[intervalles.length >> 1].toFixed(1)} ms`);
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
