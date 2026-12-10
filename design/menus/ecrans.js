const ecran = new URLSearchParams(location.search).get("ecran") || "accueil";
const variantes = {"piste-libre": 0, "turbo-nocturne": 1, "grille-depart": 2};
const variante = variantes[document.body.className];
const kart = (numero, classe) => `<img class="${classe}" src="../decors/kart-${numero}.png" alt="">`;
const cadenas = '<i class="cadenas" aria-label="Protégé"></i>';
const touche = (lettre, texte) => `<span><kbd>${lettre}</kbd> ${texte}</span>`;
const logo = '<h1 aria-label="GooGooKart"><span>GooGoo</span><em>Kart</em></h1>';
const serveurs = [
  ["Chez Knacki", 3, 8, 24, false],
  ["Sous le grand arbre", 5, 8, 38, true],
  ["Les Cornichons", 2, 6, 46, false],
  ["Parking du goûter", 4, 8, 57, true]
];
const acteurs = `<div class="action"><i class="ombre"></i>${kart(variante,"pilote")}</div>`;
const decor = '<div class="monde"></div><div class="piste"></div><div class="balises"></div>';
const nomServeur = ecran === "secret" ? 1 : 0;
function accueil() {
  return `${logo}${acteurs}<div class="menu"><div class="choix indispo"><b>Solo</b><small>${cadenas} Bientôt</small></div><div class="choix selection"><b>Multijoueur</b><span>»</span></div></div>`;
}
function liste() {
  const lignes = serveurs.map(([nom, effectif, max, ping, protege], i) =>
    `<div class="ligne ${i === nomServeur ? "selection" : ""}"><b>${nom} ${protege ? cadenas : ""}</b><span>Bataille</span><strong>${effectif}/${max}</strong><small>${ping} ms</small></div>`).join("");
  return `<h2>Liste des serveurs</h2><div class="terrain">${acteurs}<div class="lieu">Arène d’essai</div></div><article><div class="pseudo">Pseudo <b>Cornichon</b></div><div class="ligne entete"><span>Serveur</span><span>Mode</span><span>Joueurs</span><span>Ping</span></div>${lignes}</article>`;
}
function creer() {
  const sieges = Array.from({length:8}, (_,i) => `<i class="siege ${i>5?"vide":""}"></i>`).join("");
  return `<h2>Créer un serveur</h2><div class="terrain">${acteurs}<div class="lieu">Arène d’essai</div></div><article class="reglages">
    <div class="regle"><span>Nom du serveur</span><b>Chez Knacki</b></div>
    <div class="regle"><span>Mot de passe <small>facultatif</small></span><b>Aucun</b></div>
    <div class="regle"><span>Mode de jeu</span><b>Bataille</b></div>
    <div class="verrous">${cadenas} Course &nbsp; ${cadenas} Embrouilles</div>
    <div class="regle"><span>Arène</span><b>Arène d’essai</b></div>
    <div class="regle selection"><span>Joueurs max</span><b>‹ &nbsp;6 / 8&nbsp; ›</b></div>
    <div class="places">${sieges}<small>2 à 8 places</small></div></article>`;
}
function secret() {
  return '<div class="voile"><div class="fenetre"><small>SOUS LE GRAND ARBRE</small><h2>Mot de passe</h2><div class="saisie selection">••••▏</div><div class="commandes">'+touche("B","Annuler")+touche("A","Rejoindre")+'</div></div></div>';
}
const home = ecran === "accueil";
const creation = ecran === "creer";
const commandes = home ? touche("✚","Choisir")+touche("A","Valider") :
  creation ? touche("B","Annuler")+touche("A","Créer") :
  touche("B","Retour")+touche("Y","Actualiser")+touche("X","Créer un serveur")+touche("A","Rejoindre");
document.querySelector("main").className = home ? "accueil" : "interieur";
document.querySelector("main").innerHTML = decor+(home?accueil():creation?creer():liste())+
  `<footer>${commandes}</footer>`+(ecran==="secret"?secret():"");
