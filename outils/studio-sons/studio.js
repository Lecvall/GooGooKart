"use strict";
const $ = selector => document.querySelector(selector);
const record = $("#record"), device = $("#device"), form = $("form"), field = $("#name");
const trim = $("#trim"), normalize = $("#normalize"), preview = $("form .listen");
const bars = Array.from({length: 60}, () => $("#meter").appendChild(document.createElement("i")));
const grant = $("#grant");
const session = new Set();
let context, stream, source, animation, node, chunks, length, samples, wav;
let mode = "ready", files = [], onlySession = false;
let player, playingButton;
const online = location.pathname.startsWith("/studio/");
if (online) $("small").lastChild.textContent = " Studio en ligne";

function error(message = "") {
  $("#error").textContent = message;
}

function display(next) {
  mode = next;
  const reviewing = mode === "review" || mode === "saving";
  const live = mode === "live";
  $(".console").classList.toggle("live", live);
  $("#state").textContent = {
    ready: grant.hidden ? "Prêt à enregistrer" : "Accès à autoriser",
    opening: "Accès au micro…", live: "Enregistrement…",
    stopping: "Traitement…", review: "Prise à nommer", saving: "Sauvegarde…"
  }[mode];
  record.hidden = reviewing;
  record.disabled = mode !== "ready" && !live;
  $("#record span").textContent = live ? "Arrêter" : "Enregistrer";
  form.hidden = !reviewing;
  grant.disabled = device.disabled = mode !== "ready";
  $("#off").disabled = mode !== "ready" && mode !== "review";
  for (const control of [...form.elements, trim, normalize]) control.disabled = mode === "saving";
}

function duration(seconds) {
  const two = n => String(Math.floor(n)).padStart(2, "0");
  $("#timer").innerHTML = two(seconds / 60) + ":" + two(seconds % 60)
    + "<span>," + two(seconds * 100 % 100) + "</span>";
}

function peakOf(data) {
  let peak = 0;
  for (const value of data) peak = Math.max(peak, Math.abs(value));
  return peak;
}

function meter(peak) {
  const level = 60 + 20 * Math.log10(peak);
  bars.forEach((bar, i) => bar.classList.toggle("on", i < level));
}

function encode(data, rate) {
  const peak = peakOf(data);
  if (trim.checked && peak > 0.01) {
    // Conserver 50 ms de marge de chaque côté des passages audibles.
    const audible = value => Math.abs(value) >= Math.max(0.01, peak * 0.025);
    data = data.subarray(Math.max(0, data.findIndex(audible) - rate / 20),
                         data.findLastIndex(audible) + rate / 20 + 1);
  }
  const gain = normalize.checked && peak > 0.001 ? 0.95 / peak : 1;
  const size = data.length * 2;
  const buffer = new ArrayBuffer(44 + size);
  const view = new DataView(buffer);
  let offset = 0;
  function tag(text) {
    for (const c of text) view.setUint8(offset++, c.charCodeAt(0));
  }
  function u32(n) { view.setUint32(offset, n, true); offset += 4; }
  function i16(n) { view.setInt16(offset, n, true); offset += 2; }

  tag("RIFF"); u32(36 + size); tag("WAVE");
  tag("fmt "); u32(16); i16(1); i16(1);
  u32(rate); u32(rate * 2); i16(2); i16(16);
  tag("data"); u32(size);
  for (const value of data) i16(Math.round(Math.min(1, Math.max(-1, value * gain)) * 32767));
  duration(data.length / rate);
  return new Blob([buffer], {type: "audio/wav"});
}

function microphoneError(cause) {
  const firefox = navigator.userAgent.includes("Firefox/");
  const browser = firefox ? "firefox" : "chromium";
  const snap = online ? "" : " Si tu utilises Snap, vérifie « snap connections " + browser +
    " ». Uniquement si audio-record est déconnecté, lance « sudo snap connect " + browser + ":audio-record ».";
  const allow = /iPhone|iPad/.test(navigator.userAgent)
    ? "Autorise le microphone dans les réglages du site dans Safari, puis recharge la page."
    : firefox
    ? "Dans Firefox, clique sur l’icône des permissions à gauche de l’adresse, efface le blocage du microphone puis réessaie."
    : "À gauche de l’adresse, ouvre les paramètres du site, autorise le microphone puis recharge la page.";
  switch (cause.name) {
    case "SecurityError":
      if (online) return "Ouvre le studio en HTTPS dans Safari ou Chrome pour utiliser le micro.";
      return "Ouvre http://localhost:8765 dans Firefox ou Chromium pour utiliser le micro.";
    case "NotAllowedError":
      return "Accès au micro refusé. " + allow + snap;
    case "OverconstrainedError":
    case "NotFoundError":
      return "Le navigateur ne trouve pas le micro. Vérifie le branchement et l’entrée dans Paramètres → Son, puis réessaie." + snap;
    case "AbortError":
    case "NotReadableError":
      return "Micro occupé ou inaccessible. Ferme les autres applications qui utilisent le micro et réessaie." + snap;
    default:
      return "Impossible de démarrer le son (" + cause.name + "). Essaie une version récente de Firefox ou Chromium.";
  }
}

async function microphones(track) {
  const devices = await navigator.mediaDevices.enumerateDevices();
  if (track !== stream?.getAudioTracks()[0]) return;
  const inputs = devices.filter(d => d.kind === "audioinput" && d.deviceId);
  const selected = track.getSettings().deviceId;
  device.replaceChildren(new Option("Micro par défaut", ""));
  for (const input of inputs) {
    if (input.deviceId === "default") {
      device.options[0].text = input.label || track.label || "Micro par défaut";
    } else {
      device.add(new Option(input.label || "Micro " + device.length, input.deviceId));
      if (input.deviceId === selected) device.value = selected;
    }
  }
  if (!device.value && track.label && track.label !== "Par défaut") {
    device.options[0].text = track.label;
  }
  device.title = device.selectedOptions[0].text;
}

function monitor() {
  const analyser = context.createAnalyser();
  analyser.fftSize = 1024;
  source.connect(analyser);
  const data = new Float32Array(analyser.fftSize);
  function update() {
    analyser.getFloatTimeDomainData(data);
    meter(peakOf(data));
    animation = requestAnimationFrame(update);
  }
  update();
}

function closeMicrophone() {
  cancelAnimationFrame(animation);
  stream?.getTracks().forEach(track => track.stop());
  source?.disconnect();
  source = stream = null;
  meter(0);
  grant.hidden = false;
  device.parentElement.hidden = $("#off").hidden = true;
  device.value = "";
  if (mode === "ready") display("ready");
}

device.onchange = () => toggle(true);
grant.onclick = () => toggle(true);
$("#off").onclick = closeMicrophone;
window.addEventListener("pagehide", closeMicrophone);

function detachRecorder() {
  if (!node) return;
  node.port.onmessage = null;
  if (mode === "live") node.port.postMessage("stop");
  source?.disconnect(node);
  node.disconnect();
  node = null;
}

function reset() {
  silence();
  detachRecorder();
  field.value = "";
  samples = chunks = wav = null;
  duration(0);
  display("ready");
  record.focus({preventScroll:true});
}

function receive({data}) {
  if (data === null) {
    detachRecorder();
    if (!length) {
      reset();
      error("Aucun signal reçu. Vérifie le micro et réessaie.");
      return;
    }
    samples = new Float32Array(length);
    let offset = 0;
    for (const part of chunks) {
      samples.set(part, offset);
      offset += part.length;
    }
    chunks = null;
    display("review");
    prepare();
    field.focus();
    return;
  }
  chunks.push(data);
  length += data.length;
  duration(length / context.sampleRate);
  if (length >= context.sampleRate * 120) stop();
}

function stop() {
  if (mode !== "live") return;
  display("stopping");
  node.port.postMessage("stop");
}

async function openMicrophone() {
  if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia) {
    throw new DOMException("Micro indisponible", "SecurityError");
  }
  const audio = device.value ? {deviceId:{exact:device.value}} : true;
  if (stream) closeMicrophone();
  // Demander l’accès pendant le geste utilisateur, avant toute énumération.
  // Sur iOS, activer le contexte audio tant que le geste tactile est en cours.
  const initialize = !context;
  if (!context) context = new AudioContext({sampleRate:48000});
  const permission = navigator.mediaDevices.getUserMedia({audio});
  const resume = context.resume();
  stream = await permission;
  const track = stream.getAudioTracks()[0];
  await microphones(track);
  await track.applyConstraints({
    channelCount:1, echoCancellation:false, noiseSuppression:false, autoGainControl:false
  });
  await resume;
  if (initialize) await context.audioWorklet.addModule("micro.js", {credentials:"same-origin"});
  if (track.readyState === "ended") throw new DOMException("Micro débranché", "NotFoundError");
  track.onended = () => {
    if (mode === "live") stop();
    closeMicrophone();
    error("Micro déconnecté. Rebranche-le puis clique sur « Autoriser le micro ».");
  };
  source = context.createMediaStreamSource(stream);
  monitor();
  grant.hidden = true;
  device.parentElement.hidden = $("#off").hidden = false;
}

async function toggle(authorizeOnly = false) {
  if (mode === "live") return stop();
  if (mode !== "ready") return;
  error();
  silence();
  display("opening");
  try {
    if (authorizeOnly || !stream) await openMicrophone();
    if (authorizeOnly) {
      display("ready");
      record.focus();
      return;
    }
    chunks = [];
    length = 0;
    node = new AudioWorkletNode(context, "micro", {channelCount:1, channelCountMode:"explicit"});
    node.port.onmessage = receive;
    source.connect(node).connect(context.destination);
    display("live");
  } catch (cause) {
    reset();
    closeMicrophone();
    context?.close();
    context = null;
    error(microphoneError(cause));
  }
}

function icon(button, name) {
  button.innerHTML = '<svg><use href="#' + name + '"/></svg>';
}

function silence() {
  if (!player) return;
  player.pause();
  if (player.src.startsWith("blob:")) URL.revokeObjectURL(player.src);
  icon(playingButton, "play");
  player = playingButton = null;
}

function play(button, source) {
  const same = playingButton === button;
  silence();
  if (same || mode === "live" || mode === "opening") return;
  const audio = new Audio(typeof source === "string" ? source : URL.createObjectURL(source));
  player = audio;
  playingButton = button;
  icon(button, "pause");
  audio.onended = () => { if (audio === player) silence(); };
  audio.play().catch(() => {
    if (audio === player) {
      silence();
      error("Lecture impossible. Réessaie avec le bouton de lecture.");
    }
  });
}

function prepare() {
  if (mode !== "review") return;
  silence();
  wav = encode(samples, context.sampleRate);
  play(preview, wav);
}

async function request(path, body) {
  const response = await fetch(path, body === undefined ? {} :
    {method:"POST", headers:{"X-Studio":"1"}, body});
  const result = await response.json();
  if (!response.ok) throw Error(result);
  return result;
}

async function refresh() {
  try {
    const data = await request("sons");
    files = data.sons;
    const directory = $("footer span");
    directory.title = data.dossier;
    directory.textContent = data.dossier.split("/").slice(-3).join("/") + "/";
    render();
  } catch {
    error("Impossible de lire la liste des sons. Vérifie le serveur local.");
  }
}

async function change(name, rename) {
  const params = new URLSearchParams({nom:name});
  if (rename) {
    const next = prompt("Nouveau nom du son", name.slice(0,-4));
    if (!next || next === name.slice(0,-4)) return;
    params.set("nouveau", next);
  } else if (!confirm("Supprimer définitivement « " + name + " » ?")) return;
  silence();
  error();
  try {
    const result = await request((rename ? "renommer?" : "supprimer?") + params, null);
    if (session.delete(name) && result) session.add(result);
    await refresh();
  } catch (e) { error(e.message); }
}

function render() {
  const list = $("#files");
  list.replaceChildren();
  $("#all").setAttribute("aria-pressed", !onlySession);
  $("#session").setAttribute("aria-pressed", onlySession);
  const visible = files.filter(name => !onlySession || session.has(name));
  $("#count").textContent = visible.length;
  if (!visible.length) {
    list.innerHTML = '<p class="empty"><svg viewBox="0 0 32 32"><rect x="2" y="6" width="28" height="20" rx="4" fill="#c6b7ff"/><rect x="6" y="10" width="20" height="8" rx="4" fill="white"/><circle cx="10" cy="14" r="1.5"/><circle cx="22" cy="14" r="1.5"/><path d="M8 26l2-4h12l2 4"/></svg>Aucun son pour le moment</p>';
  }
  for (const name of visible) {
    const row = list.appendChild(document.createElement("div"));
    row.className = "row";
    function button(symbol, label) {
      const b = row.appendChild(document.createElement("button"));
      b.title = label + " " + name;
      b.setAttribute("aria-label", b.title);
      icon(b, symbol);
      return b;
    }
    const listen = button("play", "Écouter");
    listen.className = "listen";
    listen.onclick = () => play(listen, "audio?nom=" + encodeURIComponent(name));
    row.appendChild(document.createElement("span")).textContent = name;
    button("edit", "Renommer").onclick = () => change(name, true);
    button("trash", "Supprimer").onclick = () => change(name, false);
  }
}

form.onsubmit = async event => {
  event.preventDefault();
  if (mode !== "review") return;
  display("saving");
  error();
  try {
    const result = await request("enregistrer?nom=" + encodeURIComponent(field.value), wav);
    session.add(result);
    reset();
    await refresh();
  } catch (e) {
    display("review");
    field.focus();
    error(e.message);
  }
};

record.onclick = () => toggle();
preview.onclick = () => play(preview, wav);
trim.onchange = normalize.onchange = () => {
  prepare();
  if (mode === "review") field.focus();
  if (mode === "ready") record.focus();
};
$("#discard").onclick = () => { error(); reset(); };
$("#all").onclick = () => { onlySession = false; refresh(); };
$("#session").onclick = () => { onlySession = true; refresh(); };
document.onkeydown = event => {
  if (event.altKey || event.ctrlKey || event.metaKey || event.isComposing) return;
  if (event.key === "Escape" && (mode === "review" || mode === "live")) {
    error();
    reset();
  }
  if (event.code === "Space" && event.target !== field && event.target !== device &&
      event.target !== grant && event.target !== $("#off") &&
      (mode === "live" || (mode === "ready" && !event.target.matches("input")))) {
    event.preventDefault();
    if (!event.repeat) toggle();
  }
};
navigator.mediaDevices?.addEventListener("devicechange", () => {
  if (stream && !grant.hidden) {
    microphones(stream.getAudioTracks()[0]).catch(cause => error(microphoneError(cause)));
  }
});
if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia) {
  error(microphoneError({name:"SecurityError"}));
}
refresh();
