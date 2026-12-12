// Partie multijoueur avec serveur dédié local et client WASM fenêtré sous Xvfb.
// Le clavier et la souris entrent par X11 (outils/x11_entrees.py).
// Mesure le tangage/lacet de la caméra à chaque image (--mesure-visee côté client).
//   godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web <dossier>/index.html
//   NODE_PATH=~/.local/share/googookart-outils/node_modules xvfb-run -a -s "-screen 0 1920x1080x24" \
//     node outils/banc_visee_venerarbre_web.cjs <dossier>
// NAVIGATEUR=firefox pour Firefox, ECHELLE=0.8 pour un écran à 80 %, CLIC_REPRISE=3 pour le clic droit.
// CAPTURE_INTERDITE=1 exerce un véritable refus du navigateur par la politique CSP de la page.
// ACTIVATION_MS règle la durée du geste utilisateur sur le profil Firefox de l'essai.
// TRACE_VISEE=<fichier.csv> conserve chaque image, JOURNAL_VISEE=<fichier.log> chaque événement.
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

const godot = process.env.GODOT || path.join(os.homedir(), ".local/bin/godot");
const port = process.env.GOOGOO_PORT || "19157";
const adresse = "ws://127.0.0.1:" + port;
const dossier = path.resolve(process.argv[2] || "");
const echelle = Number(process.env.ECHELLE || 1);
const interdit = process.env.CAPTURE_INTERDITE === "1";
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
    if (interdit) res.setHeader("Content-Security-Policy", "sandbox allow-scripts allow-same-origin");
    res.end(fs.readFileSync(chemin, "utf8").replace('"args":[]',
      '"args":JSON.parse(new URLSearchParams(location.search).get("args"))'));
  } else fs.createReadStream(chemin).pipe(res);
});

const processus = [];
function lancer(...args) {
  // Les trois pairs exécutent le même pack, y compris pour un export archivé.
  const proc = spawn(godot, ["--headless", "--audio-driver", "Dummy", "--main-pack", path.join(dossier, "index.pck"),
    "--", "--journal", ...args], { env: { ...process.env, GOOGOO_PORT: port } });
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
  const serveur = lancer("--serveur", "--joueurs-min", "2", "--scenario-bonus", "venerarbre");
  await attendreTrace(serveur, "Serveur WebSocket");
  const navigateur = FIREFOX
    ? await firefox.launch({ headless: false, executablePath: process.env.FIREFOX_BIN, env: { ...process.env, MOZ_ENABLE_WAYLAND: "0" },
      args: ["--width", "1000", "--height", "640"], firefoxUserPrefs: { "media.volume_scale": "0.0", "webgl.force-enabled": true, "layout.css.devPixelsPerPx": String(echelle),
        ...(process.env.ACTIVATION_MS ? { "dom.user_activation.transient.timeout": Number(process.env.ACTIVATION_MS) } : {}) } })
    : await chromium.launch({ headless: false, executablePath: process.env.CHROMIUM_BIN, args: ["--mute-audio", "--no-sandbox", "--ozone-platform=x11", "--use-angle=swiftshader", "--force-device-scale-factor=" + echelle,
    "--enable-unsafe-swiftshader", "--window-position=0,0", "--window-size=1000,640"] });
  const echecs = [];
  const traces = [];
  const lignes = ["phase,image,dx_mousemove,dy_mousemove,dx_pointermove,dy_pointermove,dx_pointerrawupdate,dy_pointerrawupdate,tir,vise,fov,coups,tangage_attendu,tangage_observe,lacet_attendu,lacet_observe,camera_x,camera_y,camera_z,dx_libre,dy_libre"];
  try {
    const page = await navigateur.newPage({ viewport: null });
    const erreurs = [];
    const images = [];
    const mouvements = [];
    let xCumule = 0, yCumule = 0, xPointer = 0, yPointer = 0, xBrut = 0, yBrut = 0, xLibre = 0, yLibre = 0, coups = 0;
    page.on("console", m => {
      const t = m.text();
      traces.push(t);
      const champs = t.split(" ");
      if (t.startsWith("Banc souris ")) {
        const [dx, dy, boutons] = champs.slice(2).map(Number);
        xCumule += dx;
        yCumule += dy;
        mouvements.push({ dx, dy, boutons });
      } else if (t.startsWith("Banc pointermove ")) {
        xPointer += Number(champs[2]);
        yPointer += Number(champs[3]);
      } else if (t.startsWith("Banc pointerrawupdate ")) {
        xBrut += Number(champs[2]);
        yBrut += Number(champs[3]);
      } else if (t.startsWith("Banc libre ")) {
        xLibre += Number(champs[2]);
        yLibre += Number(champs[3]);
      } else if (t === "Visée coup") {
        coups++;
      } else if (t.startsWith("Visée image ")) {
        const [image, tangage, lacet, tir, vise, fov, active, suspendu, x, y, z] = champs.slice(2).map(Number);
        images.push({ image, tangage, lacet, tir, vise, fov, active, suspendu, x, y, z,
          coups, xCumule, yCumule, xPointer, yPointer, xBrut, yBrut, xLibre, yLibre });
      }
      if (/SCRIPT ERROR|Parse Error|^ERROR:/i.test(t)) erreurs.push(t);
    });
    page.on("pageerror", e => erreurs.push(e.message));
    await page.addInitScript(() => {
      // Même fil que Godot. L'ordre des événements DOM et de frame_pre_draw
      // associe les pixels réellement livrés à leur première image affichée.
      window.addEventListener("mousemove", e => {
        if (!e.isTrusted || e.sourceCapabilities?.firesTouchEvents) return;
        const flux = document.pointerLockElement?.id === "canvas" ? "souris" : "libre";
        console.log("Banc " + flux + " " + [e.movementX, e.movementY, e.buttons].join(" "));
      }, true);
      for (const type of ["pointermove", "pointerrawupdate"]) {
        window.addEventListener(type, e => {
          if (e.isTrusted && e.pointerType === "mouse" && document.pointerLockElement?.id === "canvas")
            console.log("Banc " + type + " " + e.movementX + " " + e.movementY);
        }, true);
      }
      const demander = Element.prototype.requestPointerLock;
      let geste;
      for (const type of ["keydown", "pointerdown", "mousedown", "click"]) {
        window.addEventListener(type, ev => { if (ev.isTrusted) geste = ev; }, true);
      }
      Element.prototype.requestPointerLock = function (...args) {
        console.log("Demande de verrou");
        console.log("Geste du verrou " + (geste?.eventPhase ? geste.type : "différé") + " activation=" + navigator.userActivation.isActive);
        const resultat = demander.apply(this, args);
        resultat?.catch(e => console.log("Refus du navigateur " + e.name));
        return resultat;
      };
      document.addEventListener("pointerlockchange", () => console.log("Verrou pointeur " + !!document.pointerLockElement));
      window.addEventListener("keydown", e => {
        if (e.key === "Escape") console.log("Échap livré au jeu");
      }, true);
      window.addEventListener("blur", () => console.log("Perte de focus"));
    });
    // Le seul salon présenté par l'annuaire de l'essai est le serveur local.
    let annuaireLu = false;
    await page.route("https://googookart.davidtom.ovh/api/salons*", async route => {
      await route.fulfill({ json: [{ nom: "Salon local", adresse, etat: "attente", joueurs: 0, max: 8 }],
        headers: { "Access-Control-Allow-Origin": "*" } });
      annuaireLu = true;
    });
    await page.routeWebSocket(/^wss?:\/\/googookart\.davidtom\.ovh\//, ws => ws.close());
    const args = ["--", "--journal", "--mesure-visee"];
    const enCours = page.waitForEvent("console", { predicate: m => m.text().includes("Partie reçue en_cours"), timeout: 120000 });
    enCours.catch(() => {});
    const options = new URLSearchParams({ args: JSON.stringify(args), mesure_visee: "1" });
    await page.goto(`http://127.0.0.1:${fichiers.address().port}/index.html?${options}`);
    await page.waitForFunction(() => !document.getElementById("statut") || document.getElementById("statut").classList.contains("fini"),
      null, { timeout: 90000 });
    await page.bringToFront();
    async function cliquerMenu(x, y) {
      const xy = await page.evaluate(([x, y]) => {
        const r = document.querySelector("canvas").getBoundingClientRect();
        const f = Math.min(r.width / 1152, r.height / 648), bord = (outerWidth - innerWidth) / 2;
        return [Math.round((screenX + bord + r.x + r.width / 2 + (x - 576) * f) * devicePixelRatio),
          Math.round((screenY + outerHeight - innerHeight - bord + r.y + r.height / 2 + (y - 324) * f) * devicePixelRatio)];
      }, [x, y]);
      await X("abs " + xy.join(" ")); await X("bouton 1 1"); await attendre(70); await X("bouton 1 0");
    }
    // GrilleDepart désactive la souris pendant l'animation d'entrée de chaque page.
    for (let essai = 0; essai < 3 && !annuaireLu; essai++) {
      await attendre(850);
      await cliquerMenu(270, 460); // Multijoueur.
      await attendre(250);
    }
    await attendreCondition(() => annuaireLu, "Le menu multijoueur n'a pas ouvert l'annuaire");
    await attendre(1000);
    await cliquerMenu(620, 258); // Premier salon.
    await attendre(1000);
    await cliquerMenu(490, 230); // Premier pilote.
    try { await attendreTrace(serveur, "Arrivée Pilote"); }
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
      return [Math.round((window.screenX + bord + r.x + r.width * 0.62) * devicePixelRatio),
        Math.round((window.screenY + window.outerHeight - window.innerHeight - bord + r.y + r.height / 2) * devicePixelRatio)];
    });
    await X(`abs ${point[0]} ${point[1]}`);
    // Garder le focus issu du vrai choix du pilote jusqu'à l'appui sur V.
    await page.waitForFunction(() => document.hasFocus() && document.activeElement === document.querySelector("canvas"));
    await X("touche v 1"); await attendre(100); await X("touche v 0");
    await attendreCondition(() => images.length > 0, "Vue à pied absente après V");
    const derniere = () => images.at(-1);
    function mesurerSansRotation(phase, avant, vues) {
      let precedente = avant, ecarts = 0;
      for (const v of vues) {
        lignes.push([phase, v.image, v.xCumule - precedente.xCumule, v.yCumule - precedente.yCumule,
          v.xPointer - precedente.xPointer, v.yPointer - precedente.yPointer, v.xBrut - precedente.xBrut, v.yBrut - precedente.yBrut,
          v.tir, v.vise, v.fov, v.coups, avant.tangage, v.tangage, avant.lacet, v.lacet, v.x, v.y, v.z,
          v.xLibre - precedente.xLibre, v.yLibre - precedente.yLibre].join(","));
        if (Math.abs(v.tangage - avant.tangage) + Math.abs(v.lacet - avant.lacet) > TOLERANCE) ecarts++;
        precedente = v;
      }
      return ecarts;
    }
    async function cliquerInvitation() {
      const xy = await page.evaluate(() => {
        const bouton = document.getElementById("capture-souris");
        if (!bouton || !bouton.getClientRects().length) return null;
        const r = bouton.getBoundingClientRect(), bord = (outerWidth - innerWidth) / 2;
        return [Math.round((screenX + bord + r.x + r.width / 2) * devicePixelRatio),
          Math.round((screenY + outerHeight - innerHeight - bord + r.y + r.height / 2) * devicePixelRatio)];
      });
      if (xy) await X("abs " + xy.join(" "));
      await X("bouton 1 1"); await attendre(100); await X("bouton 1 0");
      return !!xy;
    }
    console.log("Après V : " + traces.filter(t => /^(Geste du verrou|Refus du navigateur|Verrou pointeur)/.test(t)).join(", "));
    if (!traces.includes("Geste du verrou keydown activation=true")) echecs.push("La demande de V a quitté le keydown natif");
    if (interdit) {
      const avant = derniere(), debut = images.length;
      await X("bouton 3 1"); await X("rel -2 1 8 12");
      await X("bouton 1 1"); await X("rel 1 4 8 12"); await attendre(650);
      await X("bouton 1 0"); await X("bouton 3 0");
      const invitation = await cliquerInvitation();
      await attendre(300);
      const lot = images.slice(debut);
      if (!lot.length || !traces.some(t => t.startsWith("Refus du navigateur ")) || traces.includes("Verrou pointeur true"))
        echecs.push("Absence de refus effectif du navigateur");
      if (!invitation) echecs.push("Invitation de capture absente");
      if (!lot.some(v => v.xLibre !== avant.xLibre || v.yLibre !== avant.yLibre)) echecs.push("Aucun mouvement du curseur libre reçu");
      const ecarts = mesurerSansRotation("Capture interdite", avant, lot);
      const tirs = derniere().coups - avant.coups;
      console.log("Capture interdite : " + lot.length + " images, invitation=" + invitation + ", " + ecarts + " écarts, " + tirs + " tirs serveur");
      if (ecarts || tirs || lot.some(v => v.tir || v.vise)) echecs.push("Commande souris active sans verrou");
      if (echecs.length) throw Error(echecs.join(" | "));
      console.log("Visée Vénérarbre navigateur : 0 échec");
      return;
    }
    if (!await page.evaluate(() => !!document.pointerLockElement)) {
      const avant = derniere(), debut = images.length;
      await X("rel 1 1 10 20");
      await attendreCondition(() => derniere().xLibre !== avant.xLibre || derniere().yLibre !== avant.yLibre, "Mouvement libre absent après V");
      if (mesurerSansRotation("V sans verrou", avant, images.slice(debut))) echecs.push("Rotation avec le curseur libre après V");
      console.log("Capture par clic après V");
      if (!await cliquerInvitation()) echecs.push("Invitation de capture absente");
    }
    await page.waitForFunction(() => document.pointerLockElement === document.querySelector("canvas"), null, { timeout: 5000 })
      .catch(() => { throw Error("Le canevas reste sans verrou : " + traces.filter(t => /^(Geste du verrou|Refus du navigateur)/.test(t)).join(", ")); });
    await attendreCondition(() => traces.includes("Verrou pointeur true"), "Notification de verrouillage absente");
    if (await page.locator("#capture-souris").isVisible()) echecs.push("Invitation visible avec la souris verrouillée");
    const dpr = await page.evaluate(() => devicePixelRatio);
    if (Math.abs(dpr - echelle) > 0.001) throw Error("Échelle du navigateur inattendue : " + dpr);
    const demandes = traces.filter(t => t === "Demande de verrou").length;
    console.log((FIREFOX ? "Firefox " : "Chromium ") + navigateur.version() + ", DPR " + dpr + ", " + demandes + " demande(s) de verrou à l’entrée");
    if (demandes !== 1) echecs.push("Nombre de demandes à l’entrée : " + demandes);
    const debutVerrou = traces.length;
    let finTrajet = mouvements.length;
    let masque = 0;

    function verifierImmobile() {
      const parasite = mouvements.slice(finTrajet).find(m => m.dx || m.dy);
      if (parasite) throw Error("Déplacement reçu souris immobile : " + JSON.stringify(parasite));
    }

    async function presser(numero, appui) {
      const bit = numero === 1 ? 1 : 2;
      masque = appui ? masque | bit : masque & ~bit;
      await X("bouton " + numero + " " + Number(appui));
    }

    async function bouton(numero, appui) {
      await presser(numero, appui);
      await attendreCondition(() => derniere().tir === Number(!!(masque & 1))
        && derniere().vise === Number(!!(masque & 2)), "Commande Godot absente pour le masque " + masque);
    }

    async function trajet(dx, dy, pas = 1, intervalle = 16, clic = null) {
      verifierImmobile();
      const avant = derniere();
      const debut = mouvements.length;
      const masqueInitial = masque;
      const px = Math.round(dx * dpr), py = Math.round(dy * dpr);
      const deplacer = n => X(["rel", px, py, n, intervalle].join(" "));
      if (clic) {
        await deplacer(Math.floor(pas / 2));
        await presser(...clic);
        await deplacer(Math.ceil(pas / 2));
      } else await deplacer(pas);
      // Barrière sur les pixels natifs affichés, jamais sur la rotation obtenue.
      // Aux échelles fractionnaires, les extrémités sont arrondies en pixels CSS.
      const arrondi = dpr === 1 ? 0 : 1.0001;
      await attendreCondition(() => Math.abs(derniere().xCumule - avant.xCumule - px * pas / dpr) <= arrondi
        && Math.abs(derniere().yCumule - avant.yCumule - py * pas / dpr) <= arrondi, "Déplacement X11 incomplet dans le DOM : " + [px, py, pas])
        .catch(e => { throw Error(e.message + ", mousemove " + JSON.stringify(mouvements.slice(debut))
          + ", pointermove " + [xPointer - avant.xPointer, yPointer - avant.yPointer]
          + ", pointerrawupdate " + [xBrut - avant.xBrut, yBrut - avant.yBrut]); });
      for (const m of mouvements.slice(debut)) {
        if ((m.dx || m.dy) && ((m.boutons !== masque && m.boutons !== masqueInitial)
          || (dpr === 1 && m.dx * dy !== m.dy * dx) || m.dx * px + m.dy * py < 0))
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
      let erreurGeste;
      try {
        await geste();
        verifierImmobile();
      } catch (e) {
        erreurGeste = e;
      }
      const lot = images.slice(debut);
      if (!lot.length) throw erreurGeste ?? Error("Aucune image pour " + nom);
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
        if (Math.hypot(vue.x - reference.x, vue.y - reference.y, vue.z - reference.z) > 0.1)
          throw Error("Déplacement de la caméra du pilote immobile, image " + vue.image);
        lignes.push([nom, vue.image, dx, dy, vue.xPointer - precedent.xPointer, vue.yPointer - precedent.yPointer,
          vue.xBrut - precedent.xBrut, vue.yBrut - precedent.yBrut, vue.tir, vue.vise, vue.fov, vue.coups,
          tangage, vue.tangage, lacet, vue.lacet, vue.x, vue.y, vue.z, vue.xLibre - precedent.xLibre, vue.yLibre - precedent.yLibre].join(","));
        precedent = vue;
      }
      const tirs = precedent.coups - reference.coups;
      console.log(nom + " : " + lot.length + " images, " + tirs + " tirs serveur, " + ecarts
        + " images en écart, maximum tangage " + deg(maxT) + "°, lacet " + deg(maxL) + "°");
      if (ecarts) echecs.push(nom + " : rotation incorrecte sur " + ecarts + " images");
      if (tirAttendu && tirs < 2) echecs.push(nom + " : moins de deux tirs confirmés par le serveur");
      if (erreurGeste) throw erreurGeste;
    }

    await mesurer("Sans tirer", balayage, false);
    await mesurer("Un pixel à la fois", async () => {
      for (const [dx, dy] of [[1, 0], [0, 1], [-1, 0], [0, -1]]) await trajet(dx, dy);
      if (dpr > 1) {
        // À haute densité, chaque pas matériel représente moins d'un pixel CSS.
        for (const [dx, dy] of [[1, 0], [0, 1], [-1, 0], [0, -1]]) await trajet(dx / dpr, dy / dpr, 12, 24);
      }
    }, false);
    await mesurer("Trois appuis de tir en zoom", async () => {
      await bouton(3, true);
      await attendreCondition(() => derniere().fov === 45, "Zoom absent avant les trois tirs");
      for (let i = 0; i < 3; i++) {
        const avant = coups;
        await bouton(1, true);
        await attendreCondition(() => coups > avant, "Appui sans confirmation du serveur");
        await bouton(1, false);
      }
      await bouton(3, false);
    }, true);
    await mesurer("Clic droit seul", async () => {
      await bouton(3, true);
      await balayage();
      await attendreCondition(() => derniere().fov === 45, "Zoom seul absent");
      await bouton(3, false);
    }, false);
    await mesurer("Clics dans un balayage", async () => {
      // Chaque transition tombe au milieu d’un déplacement X11, sans attendre la caméra.
      await trajet(4, -4, 24, 16, [1, true]);
      await trajet(-4, 4, 24, 16, [3, true]);
      await trajet(-4, -4, 24, 16, [1, false]);
      await trajet(4, 4, 24, 16, [3, false]);
    }, true);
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
    const avantSortie = derniere();
    const avantEchap = traces.length;
    await X("touche Escape 1"); await X("touche Escape 0");
    await page.waitForFunction(() => !document.pointerLockElement);
    // Approcher le bas du canevas avec le curseur libre, comme avant un tir en zoom.
    await X("abs " + point[0] + " " + (point[1] + Math.round(120 * dpr)));
    await attendreCondition(() => derniere().image >= avantSortie.image + 2, "Images absentes après Échap");
    // Certains navigateurs réservent Échap au déverrouillage, d’autres le livrent aussi au HUD.
    if (derniere().suspendu ?? traces.slice(avantEchap).includes("Échap livré au jeu")) {
      await X("touche Escape 1"); await X("touche Escape 0");
      await attendreCondition(() => !derniere().suspendu, "La pause est restée ouverte");
    }
    // Le navigateur impose son délai de reprise après une sortie volontaire par Échap.
    await attendre(1500);
    const boutonReprise = process.env.CLIC_REPRISE === "3" ? 3 : 1;
    if (boutonReprise === 1) {
      if (!await cliquerInvitation()) echecs.push("Invitation de reprise absente après Échap");
    } else {
      await X("bouton 3 1");
      await attendre(350);
      if (!await page.evaluate(() => document.pointerLockElement?.id === "canvas")) {
        echecs.push("Verrou absent au premier clic droit de reprise");
        await X("bouton 1 1"); await attendre(100); await X("bouton 1 0");
      }
    }
    await page.waitForFunction(() => document.pointerLockElement?.id === "canvas");
    if (boutonReprise === 3) {
      const avantTirs = coups;
      await X("bouton 1 1");
      await attendreCondition(() => coups >= avantTirs + 3, "Trois tirs absents après le clic droit de reprise");
      await X("bouton 1 0"); await X("bouton 3 0");
    }
    await attendreCondition(() => !derniere().tir && !derniere().vise, "Bouton resté actif après la reprise");
    const reprises = traces.slice(avantEchap).filter(t => t === "Demande de verrou").length;
    console.log("Échap et premier clic de reprise : " + reprises + " demande(s)");
    if (reprises !== 1) echecs.push("Nombre de demandes à la reprise : " + reprises);
    // Un échantillon matériel immobile après le changement de cible doit laisser la vue stable.
    const imageReprise = derniere().image;
    await X("rel 0 0");
    await attendreCondition(() => derniere().image > imageReprise + 1, "Image absente à la reprise");
    // Au déverrouillage, le navigateur peut livrer le retour du curseur à sa position libre.
    // Vérifier chaque image de la transition, puis comparer les pixels du nouveau verrou.
    const ecartsReprise = mesurerSansRotation("Sortie et reprise", avantSortie, images.filter(v => v.image > avantSortie.image));
    console.log("Curseur libre, reprise et tirs : " + ecartsReprise + " images en écart");
    if (ecartsReprise) echecs.push("La sortie ou la reprise a déplacé la caméra");
    finTrajet = mouvements.length;
    await mesurer("Premier pas après reprise", async () => {
      // Pointer Lock peut remettre le premier delta à zéro après une interruption.
      // Mesurer ce premier pas seul avant de vérifier strictement tous les suivants.
      const avant = derniere();
      await X("rel 0 -1");
      await attendre(200);
      await attendreCondition(() => derniere().image > avant.image + 1, "Premier pas non affiché");
      const dx = derniere().xCumule - avant.xCumule, dy = derniere().yCumule - avant.yCumule;
      console.log("Premier pas X11 (0,-1), mousemove (" + dx + "," + dy + ")");
      if (dx || dy > 0 || dy < -Math.ceil(1 / dpr)) echecs.push("Déplacement parasite au premier pas du nouveau verrou");
      finTrajet = mouvements.length;
    }, false);
    await mesurer("Après reprise", balayage, false);
    if (erreurs.length) echecs.push("erreurs : " + erreurs.join(" | "));
  } finally {
    if (process.env.TRACE_VISEE) fs.writeFileSync(process.env.TRACE_VISEE, lignes.join("\n") + "\n");
    if (process.env.JOURNAL_VISEE) fs.writeFileSync(process.env.JOURNAL_VISEE, traces.join("\n") + "\n");
    await navigateur.close();
    for (const p of processus) p.kill();
    fichiers.close();
  }
  if (echecs.length) {
    console.log("ÉCHECS :\n - " + echecs.join("\n - "));
    process.exitCode = 1;
  } else console.log("Visée Vénérarbre navigateur : 0 échec");
})().catch(e => { console.error(e); for (const p of processus) p.kill(); process.exit(1); });
