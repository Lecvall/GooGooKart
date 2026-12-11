// Arguments : URL d'un export Web local, dossier des captures.
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

async function essayer(page, adresse, dossier) {
  const erreurs = [];
  const positions = [];
  const arrivants = [];
  let jouable = false;
  let scores = false;
  let accueils = 0;
  page.on("pageerror", e => erreurs.push(e.message));
  page.on("console", message => {
    const texte = message.text();
    if (texte.startsWith("SCRIPT ERROR")) erreurs.push(texte);
    if (texte === "BANC menu_revele") accueils++;
    if (texte.startsWith("Arrivée ")) arrivants.push(texte);
    if (texte.startsWith("MEMOIRE ") && texte.includes('"partie"')) jouable = true;
    if (texte.startsWith("Tableau final reçu")) scores = true;
    const position = /^POSITION Pilote tactile \S+ (\S+) \S+ (\S+)/.exec(texte);
    if (position) positions.push([Number(position[1]), Number(position[2])]);
  });
  const url = new URL(adresse);
  assert(["localhost", "127.0.0.1", "[::1]"].includes(url.hostname));
  await page.route("**/api/salons*", route => route.fulfill({ json: [] }));
  await page.route(cible => cible.origin === url.origin && cible.pathname === url.pathname, async route => {
    const reponse = await route.fetch();
    const html = (await reponse.text()).replace('"args":[]',
      '"args":["--","--journal","--banc","--bots","3","--duree","25"]');
    await route.fulfill({ response: reponse, body: html });
  });
  url.searchParams.set("diag_images", "1");
  await page.goto(url.href);
  await page.locator("#statut").waitFor({ state: "detached", timeout: 90000 });
  const capture = nom => page.screenshot({path: path.join(dossier, nom + ".png")});
  async function attendre(condition, libelle, secondes = 75) {
    for (let i = 0; i < secondes * 4; i++) {
      if (condition()) return;
      if (erreurs.length) throw Error(erreurs.join("\n"));
      await page.waitForTimeout(250);
    }
    throw Error(libelle);
  }
  async function toucherMenu(x, y) {
    const { width, height } = page.viewportSize();
    const k = Math.min(width/1152, height/648);
    await page.touchscreen.tap((width-1152*k)/2+x*k, (height-648*k)/2+y*k);
    await page.waitForTimeout(1100);
  }
  await capture("accueil-844x390");
  await toucherMenu(240, 460);
  await capture("salons-844x390");
  await toucherMenu(850, 175);
  const saisie = page.locator("input:focus");
  await saisie.fill("Pilote tactile");
  await saisie.press("Enter");
  await toucherMenu(108, 614);
  await toucherMenu(240, 382);
  await capture("arenes-844x390");
  await toucherMenu(150, 200);
  await page.setViewportSize({width: 932, height: 430});
  await page.waitForTimeout(750);
  await capture("pilotes-932x430");
  await page.setViewportSize({width: 390, height: 844});
  await page.locator("#orientation").waitFor({state: "visible"});
  await capture("orientation-portrait");
  await page.setViewportSize({width: 844, height: 390});
  await page.waitForTimeout(500);
  await toucherMenu(490, 230);
  await toucherMenu(960, 614);
  await attendre(() => jouable && positions.length > 3, "La partie locale ne démarre pas.");
  assert(arrivants.length >= 2, "Un bot au moins doit rejoindre le joueur.");
  const depart = positions.at(-1);
  const session = await page.context().newCDPSession(page);
  const doigts = [{ id: 1, x: 792, y: 349 }];
  const envoyer = type => session.send("Input.dispatchTouchEvent", { type, touchPoints: doigts });
  await envoyer("touchStart");
  await attendre(() => Math.hypot(positions.at(-1)[0]-depart[0], positions.at(-1)[1]-depart[1]) > 4,
    "Le kart ne répond pas à l'accélération.", 12);
  doigts.push({ id: 2, x: 70, y: 322 });
  await envoyer("touchStart");
  doigts[1].x += 28;
  await envoyer("touchMove");
  await page.waitForTimeout(150);
  doigts.push({ id: 3, x: 796, y: 286 });
  await envoyer("touchStart");
  await page.waitForTimeout(750);
  await capture("conduite-844x390");
  doigts.length = 0;
  await envoyer("touchEnd");
  const fin = positions.at(-1);
  const distance = Math.hypot(fin[0]-depart[0], fin[1]-depart[1]);
  await page.setViewportSize({width: 932, height: 430});
  await page.waitForTimeout(500);
  await capture("conduite-932x430");
  await page.setViewportSize({width: 1024, height: 768});
  await page.waitForTimeout(500);
  await capture("conduite-1024x768");
  await page.touchscreen.tap(748, 713);
  await page.waitForTimeout(450);
  await capture("pause-1024x768");
  const nombre = positions.length;
  await page.waitForTimeout(350);
  assert.equal(positions.length, nombre, "La simulation solo continue pendant la pause.");
  await page.touchscreen.tap(512, 360);
  await attendre(() => positions.length > nombre, "La partie ne reprend pas.");
  await attendre(() => scores, "Les résultats ne sont pas affichés.", 45);
  await capture("resultats-1024x768");
  await page.touchscreen.tap(748, 713);
  await page.waitForTimeout(250);
  await page.touchscreen.tap(512, 435);
  await attendre(() => accueils >= 2, "Le bouton Quitter doit ramener à l’accueil.");
  await capture("retour-accueil-1024x768");
  assert.deepEqual(erreurs, []);
  console.log(`Multitouch Web : ${distance.toFixed(2)} m, ${arrivants.length} pilotes, pause, reprise et résultats.`);
}

(async () => {
  const [adresse, dossier] = process.argv.slice(2);
  fs.mkdirSync(dossier, { recursive: true });
  const navigateur = await chromium.launch({ args: ["--enable-unsafe-swiftshader", "--use-gl=angle",
    "--use-angle=gl", "--ignore-gpu-blocklist"] });
  try {
    const page = await navigateur.newPage({ viewport: {width: 844, height: 390}, isMobile: true, hasTouch: true });
    await essayer(page, adresse, dossier);
  } finally { await navigateur.close(); }
})().catch(e => { console.error(e); process.exitCode = 1; });
