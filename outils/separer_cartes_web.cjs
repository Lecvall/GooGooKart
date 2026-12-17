// Répartit les entrées de l'export Godot après l'import des textures, scènes et scripts.
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

function lirePack(brut) {
  const entier = position => Number(brut.readBigUInt64LE(position));
  if (brut.toString("ascii", 0, 4) !== "GDPC" || brut.readUInt32LE(4) !== 4 || brut.readUInt32LE(20) !== 2)
    throw Error("Format PCK Web inattendu.");
  const base = entier(24);
  let position = entier(32);
  const compte = brut.readUInt32LE(position);
  position += 4;
  const entrees = new Map();
  for (let i = 0; i < compte; i++) {
    const longueur = brut.readUInt32LE(position);
    const nom = brut.toString("utf8", position + 4, position + 4 + longueur).replace(/\0+$/, "").replace(/^res:\/\//, "");
    const table = position + 4 + longueur;
    const debut = base + entier(table), taille = entier(table + 8);
    if (brut.readUInt32LE(table + 32) !== 0 || debut + taille > brut.length) throw Error("Entrée PCK inattendue : " + nom);
    entrees.set(nom, { octets: brut.subarray(debut, debut + taille), table: brut.subarray(position, table + 36) });
    position = table + 36;
  }
  return { entete: brut.subarray(0, base), entrees };
}

function ecrirePack(entete, entrees) {
  const blocs = [Buffer.from(entete)];
  const index = Buffer.alloc(4);
  index.writeUInt32LE(entrees.size);
  const fiches = [];
  let position = 0;
  for (const entree of entrees.values()) {
    const fiche = Buffer.from(entree.table);
    fiche.writeBigUInt64LE(BigInt(position), 4 + fiche.readUInt32LE(0));
    const bourrage = (16 - entree.octets.length % 16) % 16;
    blocs.push(entree.octets, Buffer.alloc(bourrage));
    position += entree.octets.length + bourrage;
    fiches.push(fiche);
  }
  blocs[0].writeBigUInt64LE(BigInt(entete.length + position), 32);
  return Buffer.concat([...blocs, index, ...fiches]);
}

function recenser(projet, noms) {
  const temporaire = fs.mkdtempSync(path.join(os.tmpdir(), "ggk-dependances-"));
  const entree = path.join(temporaire, "entree.json"), sortie = path.join(temporaire, "sortie.json");
  try {
    fs.writeFileSync(entree, JSON.stringify([...noms]));
    execFileSync("godot", ["--headless", "--audio-driver", "Dummy", "--path", projet,
      "--script", path.join(__dirname, "dependances_web.gd"), "--", entree, sortie], { stdio: "inherit" });
    return JSON.parse(fs.readFileSync(sortie, "utf8"));
  } finally {
    fs.rmSync(temporaire, { recursive: true, force: true });
  }
}

module.exports = function separerCartes(dossier, projet) {
  const principal = path.join(dossier, "index.pck");
  const { entete, entrees } = lirePack(fs.readFileSync(principal));
  const appartenances = new Map();
  const sources = new Set();
  for (const [nom, { octets }] of entrees) {
    if (nom.endsWith(".import") || nom.endsWith(".remap")) {
      const source = nom.replace(/\.(import|remap)$/, "");
      appartenances.set(nom, source);
      for (const m of octets.toString("utf8").matchAll(/^path(?:\.[a-z_0-9]+)?="res:\/\/([^"]+)"/gm))
        appartenances.set(m[1], source);
    }
  }
  for (const nom of entrees.keys()) sources.add(appartenances.get(nom) || nom);
  const chemins = [];
  for (const racine of ["arenes", "modes/course"]) {
    for (const entree of fs.readdirSync(path.join(projet, racine), { withFileTypes: true })) {
      if (!entree.isDirectory()) continue;
      const nom = `${racine}/${entree.name}/${entree.name}.tscn`;
      if (!fs.existsSync(path.join(projet, nom))) continue;
      if (!sources.has(nom)) throw Error("Carte absente de l’export : " + nom);
      chemins.push(nom);
    }
  }
  const proprietaire = new Map();
  for (const scene of chemins) {
    const dossierCarte = path.posix.dirname(scene) + "/";
    for (const source of sources) {
      if (source.startsWith(dossierCarte) || (scene.startsWith("arenes/") && source.startsWith("assets/" + dossierCarte)))
        proprietaire.set(source, scene);
    }
  }
  const { dependances, classes } = recenser(projet, sources);
  const usages = new Map();
  const commun = "";
  function visiter(source, carte) {
    if (!usages.has(source)) usages.set(source, new Set());
    const groupes = usages.get(source);
    if (groupes.has(carte)) return;
    groupes.add(carte);
    for (const cible of dependances[source]) {
      if (sources.has(cible)) visiter(cible, carte);
      else if (carte) throw Error(`${carte} : dépendance ${cible} absente de l'export (depuis ${source}).`);
    }
  }
  for (const [source, carte] of proprietaire) visiter(source, carte);
  for (const source of sources) if (!proprietaire.has(source)) visiter(source, commun);
  for (const source of classes) visiter(source, commun);
  const groupes = new Map([[commun, new Map()]]);
  // Trier par chemin, pour que l'ordre de parcours de l'export ne change pas les empreintes des cartes.
  for (const nom of [...entrees.keys()].sort()) {
    const utilisateurs = usages.get(appartenances.get(nom) || nom);
    const carte = utilisateurs?.size === 1 ? [...utilisateurs][0] : commun;
    if (!groupes.has(carte)) groupes.set(carte, new Map());
    groupes.get(carte).set(nom, entrees.get(nom));
  }
  const fichiers = new Map();
  for (const [carte, groupe] of groupes) {
    if (!carte) continue;
    const nom = "carte-" + carte.replace(/\//g, "-").replace(/\.tscn$/, ".pck");
    const pack = ecrirePack(entete, groupe);
    fs.writeFileSync(path.join(dossier, nom), pack);
    fichiers.set("res://" + carte, { nom, taille: pack.length });
  }
  // Conserver l'ordre de l'export dans le pack principal pour favoriser la compression.
  const communs = new Map([...entrees].filter(([nom]) => groupes.get(commun).has(nom)));
  fs.writeFileSync(principal, ecrirePack(entete, communs));
  return fichiers;
};
