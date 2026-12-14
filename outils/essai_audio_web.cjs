// Exécuter sur les deux exports locaux de confiance, avant et après optimiser_web.
// node outils/essai_audio_web.cjs /tmp/avant/index.js /tmp/apres/index-<empreinte>.js
const fs = require("node:fs");
const { chromium } = require("playwright");

function methodes(fichier) {
  const js = fs.readFileSync(fichier, "utf8");
  function extraire(debut, fin) {
    const i = js.indexOf(debut), j = js.indexOf(fin, i);
    if (i < 0 || j < 0) throw Error("Gabarit non reconnu dans " + fichier);
    return js.slice(i, j);
  }
  return [extraire("setVolume(volume){", "clear(){"), extraire("_syncPlaybackRate(){", "_restart(){")];
}

async function verifier() {
  const sources = process.argv.slice(2).map(methodes);
  if (sources.length !== 2) throw Error("Indiquer les deux fichiers JS du moteur.");
  const navigateur = await chromium.launch({executablePath:process.env.DOCKS_CHROMIUM});
  try {
    const page = await navigateur.newPage();
    const bilans = await page.evaluate(sources => {
      const contexte = new OfflineAudioContext(2, 44100, 44100);
      // Indices du gabarit 4.7.2, dont un canal absent du tableau de huit valeurs.
      const canaux = ["L", "R", "SL", "SR", "C", "LFE"], indices = [0, 1, 7, 8, 3, 4];
      const audio = {MAX_VOLUME_CHANNELS:8,
        GodotChannel:Object.fromEntries(canaux.map((c, i) => ["CHANNEL_" + c, indices[i]]))};
      const valeur = Object.getOwnPropertyDescriptor(AudioParam.prototype, "value");
      return sources.map(([volume, vitesse]) => {
        const voix = new Function("GodotAudio", "return ({" + volume + "," + vitesse + "})")(audio);
        const gains = canaux.map(c => voix["_" + c.toLowerCase()] = contexte.createGain());
        let erreurs = 0, ecritures = 0;
        Object.defineProperty(AudioParam.prototype, "value", {...valeur,
          set(x) { valeur.set.call(this, x); ecritures++; }});
        voix.getPitchScale = () => 1.37;
        for (let t = 0; t < 4096; t++) {
          if (t % 113 === 0) voix._source = contexte.createBufferSource();
          voix.getPlaybackRate = () => Math.fround(0.75 + (t >> 2) % 8 / 12);
          const v = Float32Array.from([Math.sin(t), Math.cos(t), 0, 0, t % 201 === 0 ? 0.1 : 0, 0, 0, 0]);
          voix.setVolume(v);
          voix._syncPlaybackRate();
          for (const [i, gain] of gains.entries())
            if ((v[indices[i]] ?? 0) !== gain.gain.value) erreurs++;
          if (voix._source.playbackRate.value !== Math.fround(voix.getPlaybackRate() * voix.getPitchScale())) erreurs++;
        }
        Object.defineProperty(AudioParam.prototype, "value", valeur);
        return {erreurs, ecritures};
      });
    }, sources);
    console.table(bilans);
    if (bilans.some(b => b.erreurs) || bilans[0].ecritures <= bilans[1].ecritures) process.exitCode = 1;
  } finally {
    await navigateur.close();
  }
}
verifier().catch(e => { console.error(e); process.exitCode = 1; });
