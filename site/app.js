import { showPuzzle } from "./puzzle.js";

// Yuklab olish havolalari. Bo'sh bo'lsa, tugma o'rnida "Tez orada" chiqadi.
// Ilova do'konda ochilgach, izohdagi manzilni qo'yish kifoya.
const LINKS = {
  windows: "", // https://github.com/tilav-web/patzer2gm/releases/latest/download/Patzer2GM-Setup.exe
  android: "", // https://play.google.com/store/apps/details?id=com.patzer2gm.app
  ios: "", // https://apps.apple.com/app/id6852717569
};

// TEXTS shu fayldan oldin yuklanadigan texts.js da.
const $ = (selector) => document.querySelector(selector);
const $$ = (selector) => document.querySelectorAll(selector);

// ---------- Til ----------

for (const node of $$("[data-t]")) TEXTS.uz[node.dataset.t] = node.textContent;

/** Havoladagi til, oldin tanlangani, qurilmaniki, bo'lmasa o'zbekcha. */
function firstLanguage() {
  let saved = null;
  try { saved = localStorage.getItem("lang"); } catch { /* yopiq bo'lishi mumkin */ }
  const wanted = [new URLSearchParams(location.search).get("lang"), saved, navigator.language.slice(0, 2)];
  return wanted.find((code) => Object.hasOwn(TEXTS, code)) ?? "uz";
}

let language = firstLanguage();
const t = (key) => TEXTS[language][key];

function setLanguage(code) {
  language = code;
  document.documentElement.lang = code;
  document.title = t("pageTitle");
  for (const node of $$("[data-t]")) node.textContent = t(node.dataset.t);
  for (const image of $$("[data-shot]")) image.src = `img/${image.dataset.shot}-${code}.webp`;
  for (const button of $$("[data-lang]")) button.setAttribute("aria-pressed", button.dataset.lang === code);
  showLinks();
  showPuzzle(t, code);
}

for (const button of $$("[data-lang]")) {
  button.addEventListener("click", () => {
    const code = button.dataset.lang;
    try { localStorage.setItem("lang", code); } catch { /* saqlanmasa ham ishlaydi */ }
    history.replaceState(null, "", code === "uz" ? location.pathname : `?lang=${code}`);
    setLanguage(code);
  });
}

// ---------- Yuklab olish ----------

function devicePlatform() {
  const agent = navigator.userAgent;
  if (/Android/.test(agent)) return "android";
  // iPad o'zini Mac deb tanishtiradi, lekin Mac'da sensorli ekran yo'q.
  if (/iPhone|iPad/.test(agent) || (/Macintosh/.test(agent) && navigator.maxTouchPoints > 1)) return "ios";
  return /Windows/.test(agent) ? "windows" : null;
}

function showLinks() {
  const mine = devicePlatform();
  for (const card of $$("[data-platform]")) {
    const platform = card.dataset.platform;
    const link = card.querySelector(".button");
    if (LINKS[platform]) link.href = LINKS[platform];
    else link.textContent = t("soon");
    card.classList.toggle("here", platform === mine);
  }
  $("#win-note").hidden = !LINKS.windows;

  // Asosiy tugma shu qurilmaning do'koniga olib boradi. Havola hali yo'q yoki
  // qurilma boshqa bo'lsa, pastdagi ro'yxatga tushiradi.
  const ready = Boolean(LINKS[mine]);
  $("#cta").href = ready ? LINKS[mine] : "#download";
  $("#cta").textContent = t(ready ? { windows: "winCta", android: "androidCta", ios: "iosCta" }[mine] : "cta");
}

// Windows'da fayl yuklanayotganda uni qanday ochish kerakligi ham ko'rinsin.
$("#cta").addEventListener("click", () => {
  if (LINKS.windows && devicePlatform() === "windows") $("#download").scrollIntoView();
});

setLanguage(language);
