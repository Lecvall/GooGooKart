// Les paquets sont lus à la demande. Seul le choix confirmé est prioritaire.
window.GGKCartes = (() => {
  const fiches = window.GGK_CARTES;
  const fichiers = new Map();
  let menu = false;
  let fond = "";
  let choix = "";
  let minuterie;
  const auRepos = window.requestIdleCallback || (rappel => setTimeout(rappel, 0));

  function annuler(scene) {
    const fichier = fichiers.get(scene);
    if (fichier?.etat !== "chargement") return;
    fichier.etat = "annule";
    fichier.controleur.abort();
    fichiers.delete(scene);
  }

  function programmer() {
    clearTimeout(minuterie);
    if (!menu || fond || navigator.connection?.saveData) return;
    minuterie = setTimeout(() => auRepos(() => {
      if (!menu || fond || navigator.connection?.saveData || fichiers.get(choix)?.etat === "chargement") return;
      fond = Object.keys(fiches).find(scene => !fichiers.has(scene)) || "";
      if (fond) telecharger(fond, "low");
    }), 4000);
  }

  function telecharger(scene, priorite) {
    const { nom, taille } = fiches[scene];
    const fichier = { nom, taille, lu: 0, etat: "chargement", controleur: new AbortController() };
    fichiers.set(scene, fichier);
    (async () => {
      try {
        const reponse = await fetch(new URL(nom, location.href), {
          signal: fichier.controleur.signal, priority: priorite,
        });
        if (!reponse.ok) throw Error(`HTTP ${reponse.status}`);
        const lecture = reponse.body.getReader();
        const donnees = new Uint8Array(taille);
        for (;;) {
          const { value, done } = await lecture.read();
          if (done) break;
          donnees.set(value, fichier.lu);
          fichier.lu += value.length;
        }
        if (fichier.lu !== taille) throw Error("Taille du pack incorrecte");
        fichier.donnees = donnees;
        fichier.etat = "pret";
      } catch (erreur) {
        if (fichier.etat !== "annule") {
          console.warn("Carte indisponible", scene, erreur.message);
          fichier.etat = "echec";
          fichier.controleur.abort();
        }
      } finally {
        if (fond === scene && fichiers.get(scene) === fichier) fond = "";
        programmer();
      }
    })();
    return fichier;
  }

  return {
    repos(actif) {
      menu = actif;
      if (!actif && fond) {
        annuler(fond);
        fond = "";
      }
      programmer();
    },
    prioriser(scene, retenter = false) {
      if (!fiches[scene]) return null;
      if (choix !== scene) annuler(choix);
      choix = scene;
      if (fond && fond !== scene) annuler(fond);
      fond = "";
      const fichier = fichiers.get(scene);
      if (fichier && (fichier.etat !== "echec" || !retenter)) return fichier;
      return telecharger(scene, "high");
    },
    liberer() {
      annuler(choix);
      choix = "";
      programmer();
    },
    monte(scene, ok) {
      const fichier = fichiers.get(scene);
      delete fichier.donnees;
      fichier.etat = ok ? "monte" : "echec";
      programmer();
    },
  };
})();
