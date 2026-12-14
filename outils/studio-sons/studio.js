"use strict";
const $ = selector => document.querySelector(selector);
const record = $("#record"), device = $("#device"), form = $("form"), field = $("#name");
const trim = $("#trim"), normalize = $("#normalize"), preview = $("form .listen");
const bars = Array.from({length: 60}, () => $("#meter").appendChild(document.createElement("i")));
const session = new Set();
let context, stream, node, chunks, length, samples, wav;
let mode = "ready", files = [], onlySession = false;
let player, playingButton;

function error(message = "") {
  $("#error").textContent = message;
}

function display(next) {
  mode = next;
  const reviewing = mode === "review" || mode === "saving";
  const live = mode === "live";
  $(".console").classList.toggle("live", live);
  $("#state").textContent = {
    ready: "Prêt à enregistrer", opening: "Accès au micro…", live: "Enregistrement…",
    stopping: "Traitement…", review: "Prise à nommer", saving: "Sauvegarde…"
  }[mode];
  record.hidden = reviewing;
  record.disabled = mode !== "ready" && !live;
  $("#record span").textContent = live ? "Arrêter" : "Enregistrer";
  form.hidden = !reviewing;
  device.disabled = mode !== "ready";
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

async function microphones() {
  const selected = device.value;
  const devices = await navigator.mediaDevices.enumerateDevices();
  device.replaceChildren(new Option("Micro par défaut", ""));
  if (!devices.some(input => input.kind === "audioinput" && input.label)) {
    device.add(new Option("Autoriser et choisir un micro…", "permission"));
  }
  for (const input of devices) {
    if (input.kind === "audioinput" && input.deviceId && input.deviceId !== "default") {
      device.add(new Option(input.label || "Micro " + device.length, input.deviceId));
      if (input.deviceId === selected) device.value = selected;
    }
  }
}

device.onchange = async () => {
  if (device.value !== "permission") {
    record.focus();
    return;
  }
  device.value = "";
  error();
  display("opening");
  try {
    const probe = await navigator.mediaDevices.getUserMedia({audio:true});
    try {
      await microphones();
    } finally {
      probe.getTracks().forEach(track => track.stop());
    }
  } catch {
    error("Autorise l’accès au micro pour afficher les entrées disponibles.");
  } finally {
    display("ready");
    device.focus();
  }
};

function release() {
  stream?.getTracks().forEach(track => track.stop());
  if (node) node.port.onmessage = null;
  node?.disconnect();
  stream = node = null;
  meter(0);
}

function reset() {
  silence();
  release();
  field.value = "";
  samples = chunks = wav = null;
  duration(0);
  display("ready");
  record.focus({preventScroll:true});
}

function receive({data}) {
  if (data === null) {
    release();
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
  meter(peakOf(data));
  if (length >= context.sampleRate * 120) stop();
}

function stop() {
  if (mode !== "live") return;
  display("stopping");
  node.port.postMessage("stop");
}

async function toggle() {
  if (mode === "live") return stop();
  if (mode !== "ready") return;
  error();
  silence();
  display("opening");
  try {
    if (!context) {
      context = new AudioContext({sampleRate:48000});
      await context.audioWorklet.addModule("/micro.js");
    }
    await context.resume();
    stream = await navigator.mediaDevices.getUserMedia({audio: {
      deviceId: device.value ? {exact:device.value} : undefined,
      channelCount:1, echoCancellation:false, noiseSuppression:false, autoGainControl:false
    }});
    microphones().catch(() => {});
    chunks = [];
    length = 0;
    node = new AudioWorkletNode(context, "micro", {channelCount:1, channelCountMode:"explicit"});
    node.port.onmessage = receive;
    stream.getAudioTracks()[0].onended = stop;
    context.createMediaStreamSource(stream).connect(node).connect(context.destination);
    display("live");
  } catch {
    reset();
    error("Micro indisponible. Autorise son accès sur localhost et vérifie l’entrée sélectionnée.");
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
    const data = await request("/sons");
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
    const result = await request((rename ? "/renommer?" : "/supprimer?") + params, null);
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
    listen.onclick = () => play(listen, "/audio?nom=" + encodeURIComponent(name));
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
    const result = await request("/enregistrer?nom=" + encodeURIComponent(field.value), wav);
    session.add(result);
    reset();
    await refresh();
  } catch (e) {
    display("review");
    field.focus();
    error(e.message);
  }
};

record.onclick = toggle;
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
      (mode === "live" || (mode === "ready" && !event.target.matches("input")))) {
    event.preventDefault();
    if (!event.repeat) toggle();
  }
};
navigator.mediaDevices?.addEventListener("devicechange", () => microphones().catch(() => {}));
navigator.mediaDevices && microphones().catch(() => {});
refresh();
