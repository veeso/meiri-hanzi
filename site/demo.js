// SPDX-License-Identifier: MPL-2.0

const element = id => document.getElementById(id);
let samples = [];
let index = 0;
let timer;

function showLesson(position) {
  clearInterval(timer);
  window.speechSynthesis?.cancel();
  index = (position + samples.length) % samples.length;
  const { character, pinyin, meanings, strokes } = samples[index];
  element("fallback").hidden = true;
  element("glyph").replaceChildren(...strokes.map(outline => {
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    path.setAttribute("d", outline);
    return path;
  }));
  document.querySelector(".paper").setAttribute("aria-label", character);
  element("pinyin").textContent = pinyin;
  element("gloss").textContent = meanings.join("; ");
  element("count").textContent = `${index + 1} / ${samples.length}`;
  element("message").textContent = "";
  element("write").querySelector("span").textContent = `${strokes.length} strokes`;
}

function play() {
  clearInterval(timer);
  const paths = Array.from(element("glyph").children);
  const label = element("write").querySelector("span");
  let step = 0;
  function advance() {
    paths.forEach((path, i) => {
      path.style.fill = i < step ? "" : i === step ? "var(--red)" : "#ebe6df";
    });
    if (step === paths.length) {
      clearInterval(timer);
      label.textContent = "Replay";
    } else {
      label.textContent = `${++step} of ${paths.length}`;
    }
  }
  advance();
  timer = setInterval(advance, 600);
}

function speak() {
  const unavailable = () => { element("message").textContent = "Mandarin voice unavailable."; };
  if (!window.speechSynthesis) return unavailable();
  speechSynthesis.cancel();
  const audio = new SpeechSynthesisUtterance(samples[index].character);
  audio.lang = "zh-CN";
  audio.rate = 0.8;
  audio.onerror = event => {
    if (!["interrupted", "canceled"].includes(event.error)) unavailable();
  };
  speechSynthesis.speak(audio);
}

async function start() {
  const response = await fetch("assets/samples.json");
  if (!response.ok) throw new Error("Missing samples");
  samples = (await response.json()).samples;
  showLesson(0);
  element("previous").onclick = () => showLesson(index - 1);
  element("next").onclick = () => showLesson(index + 1);
  element("speak").onclick = speak;
  element("write").onclick = play;
  element("try").onclick = () => {
    element("demo").scrollIntoView({ block: "nearest" });
    play();
  };
}

start().catch(() => {
  element("message").textContent = "Demo unavailable. Reload to retry.";
  document.querySelectorAll("button").forEach(button => { button.disabled = true; });
});
