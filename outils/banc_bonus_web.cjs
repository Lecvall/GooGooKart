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
const course = process.argv.includes("--course");
const selection = process.argv.find(arg => arg.startsWith("--cas="))?.slice(6);
const cas = course ? [["course", 0, "Salve de pop-ups", "Résultats course"]] : [
  ["knacki", 0, "Knacki froide", "Roquette créée"],
  ["boost", 0, "Eau gazeuse à prouts", "PV B 70"],
  ["popups", 0, "Salve de pop-ups", "Effet popups", true],
  ["mine", 0, "Mine glitch", "Effet ecran_pixelise", true],
  ["bouclier", 0, "Bouclier", "Coup annulé"],
  ["flaque", 0, "", "Effet commandes_folles"],
  ["aleatoire", 1, "", "Pouvoir activé"],
  ["bras", 2, "", "Effet paralyse"],
  ["missile", 3, "", "Effet ordres_remy", true],
  ["drone", 4, "", "mitraille"],
  ["carbo", 6, "", "PV B 65"],
  ["vinaigre", 5, "Bouclier", "PV B 85"],
  ["dj_alpinus", 7, "", "Effet brouille sur B", true],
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
  const processus = [];
  const scenario = course ? ["--pilote-course","--mode","course","--tours","2"] : ["--scenario-bonus",nom];
  const page = await navigateur.newPage({viewport:{width:900,height:540}});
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
      ...scenario,"--journal"];
    await page.addInitScript(courseLocale => {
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
      function image(t) {
        if (dernier && window.mesure) window.intervalles.push(t-dernier);
        dernier = t;
        requestAnimationFrame(image);
      }
      requestAnimationFrame(image);
    }, course);
    const jeu = page.waitForEvent("console",{predicate:m=>m.text().includes(course ? "Partie reçue depart" : "Partie reçue en_cours"),timeout:60000});
    jeu.catch(()=>{});
    await page.goto("http://127.0.0.1:" + fichiers.address().port + "/index.html?args=" + encodeURIComponent(JSON.stringify(args)));
    await attendreTrace(serveur,"Arrivée " + pseudo);
    if (!victime) await attendreTrace(joueur("B",nom === "bouclier" ? 3 : 5), "Arrivée B");
    if (nombre === 3) joueur("C",5);
    await jeu;
    await page.evaluate(()=>window.mesure=true);
    await attendreTrace(serveur,trace);
    await page.keyboard.down("ArrowUp");
    await page.waitForTimeout(1700);
    await page.keyboard.up("ArrowUp");
    const temps = await page.evaluate(()=>window.intervalles);
    if (!temps.length) throw Error("aucune image");
    const pauses = temps.filter(x=>x>50).length;
    console.log(nom, temps.length, Math.max(...temps).toFixed(1), pauses);
    if (pauses) process.exitCode = 1;
  } finally {
    await page.close();
    for (const proc of processus) proc.kill();
    await Promise.all(processus.map(proc=>proc.exitCode !== null || proc.signalCode ? null :
      new Promise(resolve=>proc.once("exit",resolve))));
  }
}
(async()=>{
  await new Promise(resolve=>fichiers.listen(0,"127.0.0.1",resolve));
  const navigateur = await chromium.launch({channel:"chromium",args:["--use-angle=gl","--enable-gpu",
    "--ignore-gpu-blocklist","--no-sandbox"]});
  try {
    console.log("Scénario images maximum_ms intervalles_supérieurs_à_50_ms");
    for (const ligne of cas.filter(([nom]) => !selection || selection.split(",").includes(nom))) {
      try { await mesurer(navigateur,ligne); }
      catch(e) { console.error(ligne[0], e.message); process.exitCode = 1; }
    }
  } finally { await navigateur.close(); fichiers.close(); }
})().catch(err=>{console.error(err);process.exitCode=1;});
