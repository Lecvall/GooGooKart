// Exécuter avec nice -n 10. Pour Chromium, exporter d'abord le projet Web.
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { execFile } = require("node:child_process");
const { promisify } = require("node:util");
const executer = promisify(execFile);
// Options : --arenes palais,docks  --sans-effets  --derapage  --variante sans_ombres  --qualite haute|auto|0..4  --resolution 1920x1080
// --pistes blocus_2,voie_lardon,googoo (course seule)  --captures dossier (Web, hors mesures)
// --balade 0 (sans balade avant la grille de Course)
// --selection (Web, trois ouvertures du choix de pilote)  --gpu (Chromium fenêtré, refuser le rendu logiciel)
// --grille (Web Course, inclure le salon et la mise en grille des quatre fantômes)
// --tactile (pointeur tactile)  --cpu-jeu 4 (ralentir seulement en jeu, après le chargement)
// --max-fps 0 (natif débridé)  --cpu-lent 4 (Chromium, CPU bridé via le protocole DevTools)
// --projet /copie/du/projet (natif)  --moteur "arguments moteur"  --profil /chemin/base (profil CPU Chromium)
const positionnels = [], options = {};
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  if (["--selection", "--grille", "--gpu", "--tactile"].includes(a)) options[a.slice(2)] = true;
  else if (a === "--sans-effets") options.sansEffets = true;
  else if (a === "--derapage") options.derapage = true;
  else if (a.startsWith("--")) options[a.slice(2)] = process.argv[++i];
  else positionnels.push(a);
}
const [mode, secondes = "60", web] = positionnels;
const projet = path.resolve(options.projet || path.join(__dirname, "../goo-goo-kart"));
if (!["natif", "web"].includes(mode) || !(Number(secondes) > 0) || (mode === "web" && !web))
  throw Error("Usage : banc_jeu.cjs natif|web secondes [dossier-export-web] [options]");
if (options.selection && (mode !== "web" || options.pistes || options.arenes || options.profil || options.captures || options["cpu-jeu"]))
  throw Error("--selection s'utilise seul en mode web.");
if (options.variante === "tableaux" && (options.pistes || Number(secondes) < 6))
  throw Error("La variante tableaux demande une bataille de 6 s au minimum.");
if (options.grille && (mode !== "web" || !options.pistes || options.balade != null))
  throw Error("--grille demande --pistes en mode web et règle déjà la durée de balade.");
if (options.pistes && options.arenes) throw Error("Choisir --pistes ou --arenes.");
if (options.pistes && !/^[a-z0-9_]+(,[a-z0-9_]+)*$/.test(options.pistes))
  throw Error("Indiquer les noms de dossiers de pistes séparés par des virgules.");
const arènes = (options.pistes || options.arenes || (options.selection ? "selection" : "palais,docks,mine,toits,lac")).split(",");
const [largeur, hauteur] = (options.resolution || "900x540").split("x").map(Number);
async function mesure() {
  let serveur, navigateur;
  try {
    if (mode === "web") {
      serveur = http.createServer((req, res) => {
        const nom = path.basename(new URL(req.url, "http://localhost").pathname) || "index.html";
        const fichier = path.join(web, nom);
        if (!fs.statSync(fichier, {throwIfNoEntry:false})?.isFile()) return res.writeHead(404).end();
        const types = {".wasm":"application/wasm", ".js":"application/javascript", ".html":"text/html"};
        res.setHeader("Content-Type", types[path.extname(nom)] || "application/octet-stream");
        if (nom === "index.html")
          res.end(fs.readFileSync(fichier,"utf8").replace('"args":[]',
            '"args":JSON.parse(new URLSearchParams(location.search).get("args"))'));
        else fs.createReadStream(fichier).pipe(res);
      });
      await new Promise(resolve => serveur.listen(0, "127.0.0.1", resolve));
      navigateur = await require("playwright").chromium.launch({
        headless:!options.gpu, executablePath:process.env.DOCKS_CHROMIUM,
        args:["--mute-audio",...(options.gpu ? ["--enable-gpu","--ignore-gpu-blocklist"] : []),"--use-gl=angle","--use-angle=gl","--disable-background-timer-throttling"],
      });
    }
    for (const arene of arènes) {
      const moteur = options.moteur ? options.moteur.trim().split(/\s+/) : [];
      const carte = options.pistes ? ["--mode", "course", "--piste", `res://modes/course/${arene}/${arene}.tscn`] : ["--arene", arene];
      const args = ["--solo", ...carte, "--bots", "7", "--banc-jeu", secondes];
      if (options.grille) args.push("--fantomes", "--banc", "--balade", "1");
      if (options.pistes && options.balade != null) args.push("--balade", options.balade);
      if (options.sansEffets) args.push("--banc-sans-effets");
      if (options.derapage) args.push("--banc-derapage");
      if (options.qualite) args.push("--qualite", options.qualite);
      if (options.variante) args.push("--banc-variante", options.variante);
      let ligne;
      let raf;
      if (mode === "web") {
        const page = await navigateur.newPage({hasTouch:!!options.tactile, viewport:{width:largeur,height:hauteur}});
        if (options.selection) {
          args.splice(0, args.length, "--banc");
          await page.route("**/*", route => new URL(route.request().url()).hostname === "127.0.0.1"
            ? route.continue() : route.abort());
        }
        await page.addInitScript(() => {
          window.horodatagesBanc = [];
          window.marquesBanc = {};
          const journal = console.log;
          console.log = (...args) => {
            if (typeof args[0] === "string" && args[0].startsWith("BANC "))
              window.marquesBanc[args[0].slice(5)] = performance.now();
            journal.apply(console, args);
          };
          window.traitementsBanc = new Map();
          window.programmesBanc = [];
          // Isoler le chargement de la carte du téléchargement et du décompte.
          let debutChargement;
          const observer = new MutationObserver(() => {
            if (document.getElementById("ggk-chargement")) {
              debutChargement ??= performance.now();
            } else if (debutChargement != null) {
              window.chargementBanc = performance.now() - debutChargement;
              observer.disconnect();
            }
          });
          observer.observe(document, {childList:true, subtree:true});
          window.liaisonsBanc = [];
          let imageCourante = null;
          const rafNatif = window.requestAnimationFrame.bind(window);
          window.requestAnimationFrame = callback => rafNatif(t => {
            const debut = performance.now();
            imageCourante = t;
            try { callback(t); }
            finally {
              const duree = performance.now() - debut;
              window.traitementsBanc.set(t, (window.traitementsBanc.get(t) || 0) + duree);
              imageCourante = null;
            }
          });
          for (const nom of ["linkProgram","getProgramParameter","getShaderParameter"]) {
            const originale = WebGL2RenderingContext.prototype[nom];
            WebGL2RenderingContext.prototype[nom] = function(...args) {
              const debut = performance.now();
              const retour = originale.apply(this, args);
              const duree = performance.now() - debut;
              if (nom === "linkProgram") window.liaisonsBanc.push(debut);
              if (duree > 5) window.programmesBanc.push({t:debut, image:imageCourante, nom, duree});
              return retour;
            };
          }
          function relever(t) {
            window.horodatagesBanc.push(t);
            requestAnimationFrame(relever);
          }
          requestAnimationFrame(relever);
        });
        let ralentissement;
        const rate = Number(options["cpu-jeu"] || options["cpu-lent"]);
        if (rate > 1) {
          const cdp = await page.context().newCDPSession(page);
          const ralentir = () => cdp.send("Emulation.setCPUThrottlingRate", {rate});
          if (options["cpu-jeu"]) {
            ralentissement = page.waitForEvent("console", {predicate:m=>m.text()==="BANC_JEU_DEBUT", timeout:90000})
              .then(ralentir);
          } else await ralentir();
        }
        page.on("pageerror", e => console.error("Erreur navigateur", e.message));
        page.on("console", m => {
          if (/Using Device:|OpenGL API|SCRIPT ERROR|WebGL.*unavailable/i.test(m.text()))
            console.error(m.text());
        });
        let capture;
        if (options.captures) {
          fs.mkdirSync(options.captures, {recursive:true});
          capture = page.waitForEvent("console", {predicate:m=>m.text()==="BANC_JEU_DEBUT", timeout:90000})
            .then(() => page.locator("#ggk-chargement").waitFor({state:"detached"}))
            .then(() => page.screenshot({path:path.join(options.captures, arene+".png")}));
        }
        if (options.profil) {
          // Profil CPU (JS + WebAssembly) de 15 s, 5 s après l'entrée en partie.
          const cdp = await page.context().newCDPSession(page);
          page.waitForEvent("console", {predicate:m=>m.text()==="BANC_JEU_DEBUT", timeout:300000}).then(async () => {
            await new Promise(r => setTimeout(r, 5000));
            await cdp.send("Profiler.enable");
            await cdp.send("Profiler.setSamplingInterval", {interval:200});
            await cdp.send("Profiler.start");
            await new Promise(r => setTimeout(r, 15000));
            const {profile} = await cdp.send("Profiler.stop");
            fs.writeFileSync(options.profil.replace(/(\.cpuprofile)?$/, "-"+arene+".cpuprofile"), JSON.stringify(profile));
          }).catch(e => console.error("Profil impossible", e.message));
        }
        const salon = options.grille && page.waitForEvent("console", {predicate:m=>m.text()==="BANC jouable", timeout:90000});
        const resultat = options.selection
          ? page.waitForEvent("console", {predicate:m=>m.text()==="BANC precharge_fin", timeout:90000})
          : page.waitForEvent("console", {predicate:m=>m.text().startsWith("BANC_JEU "),
          timeout:(Number(secondes)+90)*1000});
        // Le pilote Dummy natif fait échouer le démarrage du moteur WebAssembly.
        const moteurWeb = moteur.filter((argument, index) =>
          !(argument === "--audio-driver" && moteur[index + 1] === "Dummy") &&
          !(argument === "Dummy" && moteur[index - 1] === "--audio-driver"));
        await page.goto("http://127.0.0.1:"+serveur.address().port+"/index.html?args="+encodeURIComponent(JSON.stringify([...moteurWeb, "--", ...args])));
        if (salon) {
          await salon;
          await page.waitForTimeout(500);
          for (const touche of ["Tab", "Tab", "e"]) {
            await page.keyboard.press(touche, {delay:80});
            await page.waitForTimeout(360);
          }
        }
        const [message] = await Promise.all([resultat, capture, ralentissement]);
        ligne = message.text();
        const passages = [];
        if (options.selection) {
          await page.mouse.click(largeur * .22, hauteur * .51);
          for (let i = 0; i < 3; i++) {
            await page.waitForTimeout(1000);
            const pret = page.waitForEvent("console", {predicate:m=>m.text()==="BANC pilotes", timeout:10000});
            const debut = await page.evaluate(() => window.horodatagesBanc.length - 1);
            await page.keyboard.press("Enter");
            await pret;
            // Inclure l’intervalle de compilation même s’il dépasse toute la fenêtre.
            await page.evaluate(() => new Promise(ok => requestAnimationFrame(() => requestAnimationFrame(ok))));
            await page.waitForTimeout(Number(secondes)*1000);
            passages.push(await page.evaluate(i => window.horodatagesBanc.slice(i), debut));
            await page.keyboard.press("Escape");
          }
          ligne = "BANC_JEU " + JSON.stringify({arene});
        }
        raf = await page.evaluate(({duree, passages, grille}) => {
          const gl = document.querySelector("canvas")?.getContext("webgl2");
          const info = gl?.getExtension("WEBGL_debug_renderer_info");
          const renderer = info && gl.getParameter(info.UNMASKED_RENDERER_WEBGL);
          const limite = grille ? window.marquesBanc.jouable : (passages[0]?.[0] ?? (performance.now() - 1000*duree));
          const lots = passages.length ? passages : [window.horodatagesBanc.filter(x => x >= limite)];
          const t = lots.flat();
          const actifs = t.map(x=>window.traitementsBanc.get(x) || 0).sort((a,b)=>a-b);
          const mesure = x => lots.some(lot => x >= lot[0] && x <= lot.at(-1));
          const blocages = window.programmesBanc.filter(x=>mesure(x.t));
          const programmesParImage = new Map();
          for (const appel of blocages) {
            programmesParImage.set(appel.image, (programmesParImage.get(appel.image) || 0) + appel.duree);
          }
          const intervalles = lots.flatMap((lot, passage) => lot.slice(0, -1).map((image, i) => ({
            passage:passage+1,
            s:(image-limite)/1000, ms:lot[i+1]-image,
            actif:window.traitementsBanc.get(image) || 0,
            programmes:programmesParImage.get(image) || 0,
          }))).sort((a,b)=>b.ms-a.ms);
          const accrocs = intervalles.filter(x=>x.ms>33).slice(0, 20);
          const dt = intervalles.map(x=>x.ms).reverse();
          const seuils = {};
          for (const seuil of [33,50,100,250]) {
            const longues = dt.filter(x=>x>seuil);
            seuils["sup"+seuil] = longues.length;
            seuils["cumul"+seuil+"_ms"] = longues.reduce((a,b)=>a+b,0);
          }
          return {renderer, chargement_ms:window.chargementBanc,
            liaisons:window.liaisonsBanc.filter(mesure).length,
            marques:window.marquesBanc,
            pics_ms:lots.map(lot => lot.reduce((pic,t,i)=>i ? Math.max(pic,t-lot[i-1]) : pic,0)),
            traitement_moy:actifs.reduce((a,b)=>a+b,0)/actifs.length,
            traitement_p50:actifs[Math.ceil(.5*actifs.length)-1],
            traitement_p95:actifs[Math.ceil(.95*actifs.length)-1],
            traitement_p99:actifs[Math.ceil(.99*actifs.length)-1],
            traitement_max:actifs.at(-1), blocages_programmes:blocages, accrocs, n:dt.length, p95:dt[Math.ceil(.95*dt.length)-1],
            p99:dt[Math.ceil(.99*dt.length)-1], max:dt.at(-1),
            ...seuils};
        }, {duree:Number(secondes), passages, grille:options.grille});
        if (options.gpu && (!raf.renderer || /swiftshader|llvmpipe|software/i.test(raf.renderer)))
          throw Error("GPU matériel indisponible : " + raf.renderer);
        await page.close();
      } else {
        const {stdout, stderr} = await executer("godot", ["--path",projet,
          "--display-driver","x11","--disable-vsync","--resolution",largeur+"x"+hauteur,"--max-fps",options["max-fps"] ?? "60","--audio-driver","Dummy",...moteur,"--",...args],
          {timeout:(Number(secondes)+60)*1000,maxBuffer:4*1024*1024});
        const erreurs = stderr.split("\n").filter(l=>/SCRIPT ERROR|^ERROR:/.test(l));
        for (const e of erreurs) {
          if (!/^ERROR: \d+ resources still in use at exit/.test(e)) throw Error(stderr);
          console.error(e);
        }
        ligne = stdout.split("\n").find(l=>l.startsWith("BANC_JEU "));
      }
      console.log(JSON.stringify({mode,options,raf,...JSON.parse(ligne.slice(9))}));
    }
  } finally {
    if (navigateur) await navigateur.close();
    if (serveur) serveur.close();
  }
}
mesure().catch(e=>{ console.error(e); process.exitCode=1; });
