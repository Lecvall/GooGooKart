// Exporte d'abord le projet Web puis passe son dossier en argument à ce banc local.
const { chromium } = require("playwright");
const { spawn } = require("node:child_process");
const path = require("node:path");
const fs = require("node:fs");
const http = require("node:http");
const projet = path.resolve(__dirname, "../goo-goo-kart");
const port = process.env.GOOGOO_PORT || "19146";
const adresse = "ws://127.0.0.1:" + port;
const dossier = path.resolve(process.argv[2]);
const fichiers = http.createServer((req, res) => {
  const fichier = path.basename(new URL(req.url,"http://localhost").pathname);
  const chemin = path.join(dossier,fichier);
  if (!fs.existsSync(chemin) || !fs.statSync(chemin).isFile()) {
    res.writeHead(404).end();
    return;
  }
  const types = {".js":"application/javascript",".wasm":"application/wasm",".html":"text/html",".png":"image/png"};
  res.setHeader("Content-Type",types[path.extname(fichier)] || "application/octet-stream");
  if (fichier === "index.html") {
    res.end(fs.readFileSync(chemin,"utf8").replace('"args":[]',
      '"args":JSON.parse(new URLSearchParams(location.search).get("args"))'));
  } else fs.createReadStream(chemin).pipe(res);
});
const selection = process.argv.slice(3).flatMap(arg => arg.startsWith("--cas=") ? arg.slice(6).split(",") : [arg === "--course" ? "course" : arg]);
const cas = [
  ["knacki", 0, "Knacki froide", "Explosion de la Knacki"],
  ["boost", 0, "Eau gazeuse à prouts", "PV B 70"],
  ["popups", 0, "Salve de pop-ups", "Effet popups", true],
  ["mine", 0, "Mine glitch", "Effet ecran_pixelise", true],
  ["bouclier", 0, "Bouclier", "Coup annulé"],
  ["manette", 0, "", "Effet flaque sur A"],
  ["flaque", 0, "", "Effet commandes_folles"],
  ["aleatoire", 1, "", "Pouvoir activé"],
  ["bras", 2, "", "Effet paralyse"],
  ["missile", 3, "", "Effet ordres_remy", true],
  ["drone", 0, "Drone de combat", "mitraille"],
  ["margeniol", 4, "", "Explosion de bulles"],
  ["carbo", 6, "", "PV B 65"],
  ["vinaigre", 5, "Bouclier", "PV B 85"],
  ["dj_alpinus", 7, "", "Effet brouille sur B", true],
  ["conduite", 2, "Eau gazeuse à prouts", "Effet boost"],
  ["course", 0, "Salve de pop-ups", "Résultats course"],
];
const attendre = ms => new Promise(resolve => setTimeout(resolve, ms));
async function attendreTrace(pair, trace) {
  for (let i = 0; i < 400; i++) {
    if (pair.log.includes(trace)) return;
    if (pair.proc.exitCode !== null) break;
    await attendre(100);
  }
  throw Error(trace + " absent · " + pair.log.slice(-1200));
}
async function mesurer(navigateur, [nom, pilote, arme, trace, victime]) {
  const course = nom === "course";
  const manette = nom === "manette";
  const processus = [];
  const scenario = course ? ["--pilote-course","--mode","course","--balade","0","--tours","2"] : ["--scenario-bonus",nom];
  const page = await navigateur.newPage({viewport:{width:900,height:540}});
  const erreurs = [];
  let dessin = 0;
  let prechauffe = false;
  let fenetreCourseRecue = false;
  let fenetreCourseVisible = false;
  page.on("console", msg => {
    const texte = msg.text();
    if (course && /^(Préparation|Démarrage) musique/.test(texte)) console.log(texte);
    if (/SCRIPT ERROR|Shader compilation failed|SHADER ERROR|Parse Error/i.test(texte)) erreurs.push(texte);
    if (texte === "Effets préchauffés") prechauffe = true;
    if (texte === "Effet popups sur A") fenetreCourseRecue = true;
    if (texte === "Fenêtre d’effet visible en course") fenetreCourseVisible = true;
    const pic = texte.match(/^Dessin conduite (\d+)/);
    if (pic) dessin = Math.max(dessin, Number(pic[1]));
  });
  page.on("pageerror", erreur => erreurs.push(erreur.message));
  function lancer(...args) {
    const proc = spawn("godot", ["--headless","--audio-driver","Dummy","--path",projet,
      "--",...scenario,"--journal",...args], {env:{...process.env,GOOGOO_PORT:port}});
    processus.push(proc);
    const pair = {proc,log:""};
    proc.stdout.on("data", data => pair.log += data);
    proc.stderr.on("data", data => pair.log += data);
    return pair;
  }
  function joueur(pseudo, personnage) {
    return lancer("--rejoindre",adresse,"--pseudo",pseudo,"--pilote",String(personnage));
  }
  try {
    const nombre = ["drone", "vinaigre", "dj_alpinus"].includes(nom) ? 3 : 2;
    const serveur = lancer("--serveur","--arme",arme || "Knacki froide",
      "--joueurs-min",String(nombre));
    await attendreTrace(serveur,"Serveur WebSocket");
    if (victime) await attendreTrace(joueur("A",pilote),"Arrivée A");
    const pseudo = victime ? "B" : "A";
    const args = ["--","--rejoindre",adresse,"--pseudo",pseudo,"--pilote",String(victime ? 5 : pilote),
      ...scenario,"--journal","--mesure-effets"];
    if (manette) args.push("--manette-externe");
    await page.addInitScript(({courseLocale, manette}) => {
      if (manette) {
        const boutons = Array.from({length: 17}, () => ({value: 0, pressed: false, touched: false}));
        const pad = {index: 2, id: "Manette virtuelle standard", connected: true,
          mapping: "standard", buttons: boutons, axes: [0, 0, 0, 0]};
        Object.defineProperty(navigator, "getGamepads", {value: () => [null, null, pad, null]});
        window.appuyerY = presse => { boutons[3] = {value: Number(presse), pressed: presse, touched: presse}; };
      }
      if (courseLocale) {
        const Socket = window.WebSocket;
        window.WebSocket = class extends Socket {
          constructor(...args) {
            super(...args);
            this.addEventListener("open", () => { window.mesure = true; }, {once:true});
          }
        };
      }
      window.intervalles = [];
      let dernier;
      let debut;
      function image(t) {
        if (window.mesure) {
          if (debut === undefined) debut = t;
          else window.intervalles.push([t - dernier, t - debut]);
        }
        dernier = t;
        requestAnimationFrame(image);
      }
      requestAnimationFrame(image);
    }, {courseLocale: course, manette});
    const jeu = page.waitForEvent("console",{predicate:m=>m.text().includes(course ? "Partie reçue depart" : "Partie reçue en_cours"),timeout:60000});
    jeu.catch(()=>{});
    await page.goto("http://127.0.0.1:" + fichiers.address().port + "/index.html?args=" + encodeURIComponent(JSON.stringify(args)));
    await attendreTrace(serveur,"Arrivée " + pseudo);
    if (!victime) await attendreTrace(joueur("B",nom === "bouclier" ? 3 : 5), "Arrivée B");
    if (nombre === 3) joueur("C",5);
    await jeu;
    await page.evaluate(()=>window.mesure=true);
    if (manette) {
      await page.waitForTimeout(1000);
      if (serveur.log.includes(trace)) throw Error("Pouvoir déclenché avant l’appui sur Y");
      await page.evaluate(() => window.appuyerY(true));
    }
    await attendreTrace(serveur,trace);
    if (manette) {
      await page.evaluate(() => window.appuyerY(false));
      if (erreurs.length) throw Error(erreurs.join("\n"));
      console.log("Manette standard, index 2 : Y a déclenché la flaque sur le serveur");
      return;
    }
    await page.keyboard.down("ArrowUp");
    await page.waitForTimeout(1700);
    await page.keyboard.up("ArrowUp");
    if (erreurs.length) throw Error(erreurs.join("\n"));
    if (!prechauffe) throw Error("préchauffage des effets non confirmé");
    if (course && fenetreCourseRecue) {
      if (!fenetreCourseVisible) throw Error("fenêtre de Course reçue sans affichage");
      console.log("Fenêtre d’effet visible dans Chromium en course");
    }
    const images = await page.evaluate(()=>window.intervalles);
    if (!images.length) throw Error("aucune image");
    const pauses = images.filter(([duree])=>duree>50);
    console.log(nom, images.length, Math.max(...images.map(([duree])=>duree)).toFixed(1), pauses.length);
    for (const [duree, age] of pauses) {
      console.log("  intervalle", duree.toFixed(1), "ms à", age.toFixed(0), "ms du premier affichage mesuré");
    }
    if (nom === "conduite") {
      if (!dessin) throw Error("aucun compteur de dessin pour les trois effets simultanés");
      console.log("Appels de dessin au pic avec trois effets :", dessin);
    }
    if (pauses.length) process.exitCode = 1;
  } finally {
    await page.close();
    for (const proc of processus) proc.kill();
    await Promise.all(processus.map(proc=>proc.exitCode !== null || proc.signalCode ? null :
      new Promise(resolve=>proc.once("exit",resolve))));
  }
}
(async()=>{
  const navigateur = await chromium.launch({channel:"chromium",args:["--use-angle=" + (process.env.GOOGOO_ANGLE || "gl"),"--enable-gpu",
    "--ignore-gpu-blocklist","--no-sandbox"]});
  try {
    await new Promise(resolve=>fichiers.listen(0,"127.0.0.1",resolve));
    console.log("Scénario images maximum_ms intervalles_supérieurs_à_50_ms");
    if (selection.some(nom=>!cas.some(ligne=>ligne[0]===nom))) throw Error("Scénario inconnu");
    for (const ligne of cas.filter(ligne=>selection.length ? selection.includes(ligne[0]) : ligne[0] !== "manette")) {
      try { await mesurer(navigateur,ligne); }
      catch(e) { console.error(ligne[0], e.message); process.exitCode = 1; }
    }
  } finally { await navigateur.close(); fichiers.close(); }
})().catch(err=>{console.error(err);process.exitCode=1;});
