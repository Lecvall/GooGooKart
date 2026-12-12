// Partie multijoueur avec serveur dédié local et client WASM fenêtré sous Xvfb.
// Le clavier et la souris entrent par X11 (outils/x11_entrees.py).
// Mesure le tangage/lacet de la caméra à chaque image (--mesure-visee côté client).
//   godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web <dossier>/index.html
//   NODE_PATH=~/.local/share/googookart-outils/node_modules xvfb-run -a -s "-screen 0 1920x1080x24" \
//     node outils/banc_visee_venerarbre_web.cjs <dossier>
// NAVIGATEUR=firefox pour Firefox, ECHELLE=0.8 pour un écran à 80 %, CLIC_REPRISE=3 pour le clic droit.
// CAPTURE_INTERDITE=1 exerce un véritable refus du navigateur par la politique CSP de la page.
// ACTIVATION_MS règle la durée du geste utilisateur sur le profil Firefox de l'essai.
// MICRO_VISEE=1 sélectionne les séries de 60 pas et le délai des effets avec 100 ms aller-retour.
// MICRO_VISEE=tir limite la mesure aux clics. MUTTER_VISEE=1 utilise le compositeur
// privé ggk-wayland. SANS_VERROU=0 ou 1 impose le réglage via le vrai menu de pause.
// Pour Wayland, partager le bus D-Bus et le XDG_RUNTIME_DIR du processus mutter
// --headless --wayland --virtual-monitor 1280x720 --wayland-display ggk-wayland,
// puis lancer ici avec WAYLAND_DISPLAY=ggk-wayland et GDK_BACKEND=wayland (python3-gi).
// TRACE_VISEE=<fichier.csv> conserve chaque image, JOURNAL_VISEE=<fichier.log> chaque événement.
// --ozone-platform=x11 : sans lui, Chromium s'ouvre sur la session Wayland et non sur Xvfb.
// Code 0 : le tir ne touche jamais la visée, la caméra suit la souris image par image.
const mutter = process.env.MUTTER_VISEE === "1";
if (!mutter) delete process.env.WAYLAND_DISPLAY;
const { chromium, firefox } = require("playwright");
const FIREFOX = mutter || process.env.NAVIGATEUR === "firefox";
const { spawn } = require("node:child_process");
const readline = require("node:readline");
const path = require("node:path");
const fs = require("node:fs");
const http = require("node:http");
const net = require("node:net");
const os = require("node:os");

const godot = process.env.GODOT || path.join(os.homedir(), ".local/bin/godot");
const port = process.env.GOOGOO_PORT || "19157";
const adresse = "ws://127.0.0.1:" + port;
const dossier = path.resolve(process.argv[2] || "");
const echelle = Number(process.env.ECHELLE || 1);
const interdit = process.env.CAPTURE_INTERDITE === "1";
const micro = mutter || ["1", "tir"].includes(process.env.MICRO_VISEE);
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
// Retarde chaque tronçon TCP de 50 ms, sans attendre la réponse pour envoyer le suivant.
const relais = net.createServer(client => {
  const serveur = net.connect(Number(port), "127.0.0.1");
  for (const [source, cible] of [[client, serveur], [serveur, client]]) {
    source.setNoDelay(true);
    source.on("data", bloc => setTimeout(() => { if (!cible.destroyed) cible.write(bloc); }, 50));
    source.on("error", () => cible.destroy());
    source.on("close", () => cible.destroy());
  }
});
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

// Entrées réelles du serveur X11 ou du compositeur Wayland.
let x;
let erreurEntrees;
const enAttente = [];
function X(commande) {
  if (!x) {
    x = spawn(mutter ? "/usr/bin/python3" : "python3", [path.join(__dirname, mutter ? "entrees_mutter.py" : "x11_entrees.py")],
      { stdio: ["pipe", "pipe", "inherit"] });
    processus.push(x);
    readline.createInterface({ input: x.stdout }).on("line", () => enAttente.shift()?.resolve());
    function interrompre(erreur) {
      erreurEntrees = erreur;
      for (const attente of enAttente.splice(0)) attente.reject(erreur);
    }
    x.on("exit", code => interrompre(Error("Injecteur d'entrées arrêté, code " + code)));
    x.on("error", interrompre);
    x.stdin.on("error", interrompre);
  }
  if (erreurEntrees) return Promise.reject(erreurEntrees);
  return new Promise((resolve, reject) => {
    enAttente.push({ resolve, reject });
    x.stdin.write(commande + "\n");
  });
}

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
  if (micro) await new Promise(resolve => relais.listen(0, "127.0.0.1", resolve));
  const optionsFirefox = { headless: false, executablePath: process.env.FIREFOX_BIN, env: { ...process.env, MOZ_ENABLE_WAYLAND: mutter ? "1" : "0" },
    args: mutter ? [] : ["--width", "1000", "--height", "640"], firefoxUserPrefs: { "media.volume_scale": "0.0", "webgl.force-enabled": true, "layout.css.devPixelsPerPx": String(echelle),
      ...(process.env.ACTIVATION_MS ? { "dom.user_activation.transient.timeout": Number(process.env.ACTIVATION_MS) } : {}) } };
  const navigateur = FIREFOX ? await firefox.launch(optionsFirefox)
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
    let reperes = 0, imageRepere = 0;
    let xCumule = 0, yCumule = 0, xPointer = 0, yPointer = 0, xBrut = 0, yBrut = 0, xLibre = 0, yLibre = 0, coups = 0;
    page.on("console", m => {
      const t = m.text();
      traces.push(t);
      const champs = t.split(" ");
      if (t === "Banc fin de série") {
        reperes++;
        imageRepere = images.length;
      } else if (t.startsWith("Banc souris ")) {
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
        const [image, tangage, lacet, tir, vise, fov, active, suspendu, x, y, z, eclair] = champs.slice(2).map(Number);
        images.push({ image, tangage, lacet, tir, vise, fov, active, suspendu, x, y, z, eclair,
          coups, xCumule, yCumule, xPointer, yPointer, xBrut, yBrut, xLibre, yLibre });
      }
      if (/SCRIPT ERROR|Parse Error|^ERROR:/i.test(t)) erreurs.push(t);
    });
    page.on("pageerror", e => erreurs.push(e.message));
    if (micro) await page.addInitScript(() => {
      // Même horloge pour l'appui DOM, les deux appels d'effets Godot et le rendu.
      window.bancTirs = [];
      let image = 0;
      const noter = (type, ms = performance.now()) => window.bancTirs.push({ type, ms, image });
      window.addEventListener("keydown", ev => {
        if (ev.isTrusted && ev.code === "KeyU") console.log("Banc fin de série");
      }, true);
      window.addEventListener("mousedown", ev => {
        if (ev.isTrusted && ev.button === 0 && ev.target.id === "canvas") noter("clic");
      }, true);
      const log = console.log;
      console.log = function (...args) {
        const texte = args[0];
        if (typeof texte === "string" && texte.startsWith("Visée image ")) {
          if (texte.split(" ")[13] === "1") noter("éclair rendu");
          image++;
        }
        if (["Visée éclair", "Visée son et traînée", "Visée coup"].includes(texte)) noter(texte);
        log.apply(this, args);
      };
    });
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
      const salon = micro ? "ws://127.0.0.1:" + relais.address().port : adresse;
      await route.fulfill({ json: [{ nom: "Salon local", adresse: salon, etat: "attente", joueurs: 0, max: 8 }],
        headers: { "Access-Control-Allow-Origin": "*" } });
      annuaireLu = true;
    });
    await page.routeWebSocket(/^wss?:\/\/googookart\.davidtom\.ovh\//, ws => ws.close());
    const args = ["--audio-driver", "Dummy", "--", "--journal", "--mesure-visee"];
    // Wayland ne communique pas les coordonnées de la fenêtre au client.
    if (mutter) args.push("--rejoindre", "ws://127.0.0.1:" + relais.address().port, "--pseudo", "Pilote", "--pilote", "0");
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
    if (!mutter) {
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
    }
    try { await attendreTrace(serveur, "Arrivée Pilote"); }
    catch (e) { throw Error(e.message + "\nNavigateur :\n" + traces.slice(-30).join("\n")); }
    lancer("--rejoindre", adresse, "--pseudo", "B", "--pilote", "5");
    await enCours;
    await attendreTrace(serveur, "Vénérarbre prêt pour le contrôle navigateur", 900);
    await page.waitForTimeout(1500);
    await page.bringToFront();
    const precisionInitiale = await page.evaluate(() => !!window.ggkVisee.precisionParDefaut);
    const precision = micro && (process.env.SANS_VERROU === undefined ? precisionInitiale : process.env.SANS_VERROU === "1");
    if (precision !== precisionInitiale) {
      // Le banc de capture exerce le verrou, même sur un Firefox qui démarre en visée libre.
      async function toucheMenu(touche) {
        await page.keyboard.press(touche);
        await page.evaluate(() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))));
      }
      await toucheMenu("Escape");
      await toucheMenu("Tab"); await toucheMenu("Enter"); // Paramètres
      for (let i = 0; i < 5; i++) await toucheMenu("Tab"); // Après les quatre curseurs.
      await toucheMenu("Space"); await toucheMenu("Escape");
    }
    // Un point dans le canevas, hors du centre de verrouillage.
    const point = await page.evaluate(() => {
      const r = document.querySelector("canvas").getBoundingClientRect();
      const bord = (window.outerWidth - window.innerWidth) / 2;
      return [Math.round((window.screenX + bord + r.x + r.width * 0.62) * devicePixelRatio),
        Math.round((window.screenY + window.outerHeight - window.innerHeight - bord + r.y + r.height / 2) * devicePixelRatio)];
    });
    await X(mutter ? "abs 400 320" : `abs ${point[0]} ${point[1]}`);
    if (mutter) await page.locator("canvas").click();
    // Garder le focus issu du vrai choix du pilote jusqu'à l'appui sur V.
    await page.waitForFunction(() => document.hasFocus() && document.activeElement === document.querySelector("canvas"));
    if (mutter) await page.keyboard.press("v");
    else { await X("touche v 1"); await attendre(100); await X("touche v 0"); }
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
    if (!precision && !traces.includes("Geste du verrou keydown activation=true")) echecs.push("La demande de V a quitté le keydown natif");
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
    if (!precision && !await page.evaluate(() => !!document.pointerLockElement)) {
      const avant = derniere(), debut = images.length;
      await X("rel 1 1 10 20");
      await attendreCondition(() => derniere().xLibre !== avant.xLibre || derniere().yLibre !== avant.yLibre, "Mouvement libre absent après V");
      if (mesurerSansRotation("V sans verrou", avant, images.slice(debut))) echecs.push("Rotation avec le curseur libre après V");
      console.log("Capture par clic après V");
      if (!await cliquerInvitation()) echecs.push("Invitation de capture absente");
    }
    if (precision) {
      await page.waitForFunction(() => !document.pointerLockElement && window.ggkVisee.active(), null, { timeout: 5000 });
    } else {
      await page.waitForFunction(() => document.pointerLockElement === document.querySelector("canvas"), null, { timeout: 5000 })
        .catch(() => { throw Error("Le canevas reste sans verrou : " + traces.filter(t => /^(Geste du verrou|Refus du navigateur)/.test(t)).join(", ")); });
      await attendreCondition(() => traces.includes("Verrou pointeur true"), "Notification de verrouillage absente");
    }
    if (await page.locator("#capture-souris").isVisible()) echecs.push("Invitation visible pendant la visée");
    const dpr = await page.evaluate(() => devicePixelRatio);
    if (Math.abs(dpr - echelle) > 0.001) throw Error("Échelle du navigateur inattendue : " + dpr);
    const demandes = traces.filter(t => t === "Demande de verrou").length;
    console.log((FIREFOX ? "Firefox " : "Chromium ") + navigateur.version() + ", DPR " + dpr + ", " + demandes + " demande(s) de verrou à l’entrée");
    if (demandes !== (precision ? 0 : 1)) echecs.push("Nombre de demandes à l’entrée : " + demandes);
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

    if (micro) {
      async function finirSerie() {
        // Attendre le dessin après le repère clavier, même si aucun pixel n'a été livré.
        const cible = reperes + 1;
        if (mutter) await page.keyboard.press("u");
        else { await X("touche u 1"); await X("touche u 0"); }
        await attendreCondition(() => reperes >= cible && images.length >= imageRepere + 2, "Série non rendue");
      }
      if (mutter && process.env.MICRO_VISEE !== "tir") {
        for (const [dx, dy] of [[0, -.5], [1, -.5]]) {
          const avant = derniere();
          await X(["rel", dx, dy, 60, 10].join(" "));
          await finirSerie();
          const fin = derniere(), tangage = fin.tangage - avant.tangage, lacet = fin.lacet - avant.lacet;
          console.log("Wayland 60 × (" + [dx, dy] + ") : lacet " + lacet.toFixed(6) + ", tangage " + tangage.toFixed(6));
          if (Math.abs(tangage + 60 * dy * SENSIBILITE) > TOLERANCE || Math.abs(lacet + 60 * dx * SENSIBILITE) > TOLERANCE)
            echecs.push("Fraction Wayland perdue");
        }
        if (precision) {
          const avant = derniere();
          await X("bouton 2 1"); await X("rel -2 1 30 10"); await X("bouton 2 0"); await finirSerie();
          if (Math.abs(derniere().tangage - avant.tangage) + Math.abs(derniere().lacet - avant.lacet) > TOLERANCE)
            echecs.push("Repositionnement à la molette visible dans la caméra");
          await bouton(3, true); await bouton(1, true);
          await attendreCondition(() => derniere().fov === 45 && coups > avant.coups, "Tir en zoom absent");
          await bouton(1, false); await bouton(3, false);
          if (await page.evaluate(() => !!document.pointerLockElement)) echecs.push("Recapture en visée sans verrou");
          if (Math.abs(derniere().tangage - avant.tangage) + Math.abs(derniere().lacet - avant.lacet) > TOLERANCE)
            echecs.push("Rotation parasite en tirant en zoom");
          await attendre(600);
        }
        if (echecs.length || erreurs.length) throw Error([...echecs, ...erreurs].join(" | "));
        console.log("Micro-visée Wayland : 0 échec");
      }
      // Appuis séparés : chaque confirmation a le temps de revenir avant la mesure suivante.
      for (let i = 0; i < 4; i++) {
        await page.evaluate(() => { window.bancTirs.length = 0; });
        const avant = coups;
        await X("bouton 1 1");
        if (i < 3) await attendreCondition(() => derniere().tir === 1, "Appui absent de la commande rendue");
        await X("bouton 1 0");
        await attendreCondition(() => coups > avant, "Clic sans tir serveur").catch(e => echecs.push(e.message));
        await attendre(250);
        const evenements = await page.evaluate(() => window.bancTirs);
        const clic = evenements.find(e => e.type === "clic");
        if (!clic) throw Error("Appui DOM absent");
        for (const type of ["Visée éclair", "Visée son et traînée", "Visée coup"]) {
          const effets = evenements.filter(e => e.type === type);
          if (!effets.length || (i === 3 && effets.length !== 1)) echecs.push(type + " déclenché " + effets.length + " fois");
          if (!effets.length) continue;
          const rendus = effets[0].image - clic.image;
          console.log(type + " après clic " + (i + 1) + " : " + (effets[0].ms - clic.ms).toFixed(1) + " ms, " + rendus + " rendu(s) intermédiaire(s)");
          if (type !== "Visée coup" && rendus) echecs.push(type + " différé au clic " + (i + 1));
        }
        const eclairs = evenements.filter(e => e.type === "Visée éclair");
        const sons = evenements.filter(e => e.type === "Visée son et traînée");
        if (eclairs.length !== sons.length || eclairs.some((e, j) => e.image !== sons[j].image))
          echecs.push("Son ou traînée dissociés de l'éclair local");
        if (derniere().eclair !== undefined && !evenements.some(e => e.type === "éclair rendu" && e.image === clic.image))
          echecs.push("Éclair absent du premier rendu");
      }
      if (derniere().eclair !== undefined) {
        await page.evaluate(() => { window.bancTirs.length = 0; });
        await bouton(1, true); await attendre(1200); await bouton(1, false);
        const rafale = await page.evaluate(() => window.bancTirs);
        const rendus = new Set(rafale.filter(e => e.type === "éclair rendu").map(e => e.image));
        const tirs = rafale.filter(e => e.type === "Visée éclair");
        const visibles = tirs.filter(e => rendus.has(e.image)).length;
        console.log("Rafale : " + visibles + "/" + tirs.length + " éclairs visibles dès leur premier rendu");
        if (tirs.length < 3 || visibles !== tirs.length) echecs.push("Éclair perdu pendant la rafale");
        if (tirs.length > 1) {
          const duree = tirs.at(-1).ms - tirs[0].ms;
          console.log("Rafale : " + tirs.length + " tirs en " + duree.toFixed(1) + " ms entre le premier et le dernier");
          if (Math.abs((tirs.length - 1) - duree / 100) > 1.25)
            echecs.push("Cadence locale éloignée de 10 tirs/s aux instants " + tirs.map(e => Math.round(e.ms - tirs[0].ms)).join(", ") + " ms");
        }
      }
      const deplacements = process.env.MICRO_VISEE === "tir" ? [] : [false, true];
      for (const marche of deplacements) {
        for (const appui of [false, true]) {
          await bouton(1, appui);
          for (const pas of [1, 2, 3]) {
            const sens = (pas === 2 ? -1 : 1) * (appui ? -1 : 1);
            for (const [dx, dy] of [[0, -sens * pas], [sens * pas, 0]]) {
              const debut = derniere();
              const debutLot = images.length;
              if (marche) {
                for (const direction of ["Up", "Down"]) {
                  if (mutter) await page.keyboard.down("Arrow" + direction);
                  else await X("touche " + direction + " 1");
                  await X(["rel", dx, dy, 30, 10].join(" "));
                  if (mutter) await page.keyboard.up("Arrow" + direction);
                  else await X("touche " + direction + " 0");
                }
              } else await X(["rel", dx, dy, 60, 10].join(" "));
              await finirSerie();
              const fin = derniere();
              const lot = images.slice(debutLot);
              const mouvement = Math.max(...lot.map(v => Math.hypot(v.x - debut.x, v.z - debut.z)));
              const nom = [marche ? "Marche" : "Arrêt", appui ? "tir" : "libre", dx, dy].join(" ");
              if (marche && mouvement < .2) echecs.push(nom + " : marche absente");
              if (fin.tir !== Number(appui)) echecs.push(nom + " : bouton incorrect");
              const lacet = fin.lacet - debut.lacet, tangage = fin.tangage - debut.tangage;
              const delta = dx ? Math.atan2(Math.sin(lacet), Math.cos(lacet)) : tangage;
              const attendu = -60 * (dx || dy) / dpr * SENSIBILITE;
              const xDOM = precision ? "xLibre" : "xCumule", yDOM = precision ? "yLibre" : "yCumule";
              const dxDOM = fin[xDOM] - debut[xDOM], dyDOM = fin[yDOM] - debut[yDOM];
              console.log(nom + " : DOM " + dxDOM + " " + dyDOM + ", angle " + delta.toFixed(6) + " / " + attendu.toFixed(6));
              const tolerance = TOLERANCE + (dpr === 1 ? 0 : SENSIBILITE);
              if (Math.abs(delta - attendu) > tolerance || Math.abs(dx ? tangage : lacet) > TOLERANCE)
                echecs.push(nom + " : angle incorrect");
              if (lot.some(v => Math.abs(v.tangage - debut.tangage + (v[yDOM] - debut[yDOM]) * SENSIBILITE) > TOLERANCE
                || Math.abs(v.lacet - debut.lacet + (v[xDOM] - debut[xDOM]) * SENSIBILITE) > TOLERANCE))
                echecs.push(nom + " : pixels DOM absents au rendu");
            }
          }
          await bouton(1, false);
        }
      }
      if (erreurs.length || echecs.length) throw Error([...erreurs, ...echecs].join(" | "));
      console.log("Micro-visée et effets immédiats : 0 échec");
      return;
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
    if (micro) relais.close();
  }
  if (echecs.length) {
    console.log("ÉCHECS :\n - " + echecs.join("\n - "));
    process.exitCode = 1;
  } else console.log("Visée Vénérarbre navigateur : 0 échec");
})().catch(e => { console.error(e); for (const p of processus) p.kill(); process.exit(1); });
