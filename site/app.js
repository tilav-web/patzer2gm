// Yuklab olish havolalari. Bo'sh bo'lsa, tugma o'rnida "Tez orada" chiqadi.
// Ilova do'konda ochilgach, izohdagi manzilni qo'yish kifoya.
const LINKS = {
  windows: "", // https://github.com/tilav-web/patzer2gm/releases/latest/download/Patzer2GM-Setup.exe
  android: "", // https://play.google.com/store/apps/details?id=com.patzer2gm.app
  ios: "", // https://apps.apple.com/app/id6852717569
};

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
  drawBoard();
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
  if (/iPhone|iPad/.test(agent)) return "ios";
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
}

// ---------- Mashq ----------
// Stockfish bilan tekshirilgan: Ne7+ (+8) eng kuchli yurish, o'yindagi Nxd6
// esa otni boy beradi. O'zgartirsangiz, qayta tekshiring.

const START = "r4rk1/pb3pp1/1pqp3p/2p2N2/2P5/5P2/PP2Q1PP/R3R1K1";
const BEST = ["f5", "e7"];
const PLAYED = ["f5", "d6"];

const board = $("#board");
let pieces; // { e7: "wN", ... }
let selected;
let say; // sarlavha va matn kaliti
let solved;

function reset() {
  pieces = {};
  START.split("/").forEach((row, r) => {
    let file = 0;
    for (const char of row) {
      if (/\d/.test(char)) file += Number(char);
      else pieces["abcdefgh"[file++] + (8 - r)] = (char < "a" ? "w" : "b") + char.toUpperCase();
    }
  });
  selected = null;
  solved = false;
  say = ["puzzleTitle", "puzzleText"];
}

/** Oq dona bora oladigan kataklar. Bu pozitsiyada shoh va bog'lanish cheklamaydi. */
function targets(from) {
  const kind = pieces[from][1];
  const [x, y] = ["abcdefgh".indexOf(from[0]), Number(from[1])];
  const at = (dx, dy) => {
    const [file, rank] = ["abcdefgh"[x + dx], y + dy];
    return file && rank >= 1 && rank <= 8 ? file + rank : null;
  };
  const found = [];
  if (kind === "P") {
    if (!pieces[at(0, 1)]) {
      found.push(at(0, 1));
      if (y === 2 && !pieces[at(0, 2)]) found.push(at(0, 2));
    }
    for (const dx of [-1, 1]) if (pieces[at(dx, 1)]?.[0] === "b") found.push(at(dx, 1));
    return found;
  }
  const straight = [[1, 0], [-1, 0], [0, 1], [0, -1]];
  const diagonal = [[1, 1], [1, -1], [-1, 1], [-1, -1]];
  const jumps = [[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]];
  const ways = { N: jumps, B: diagonal, R: straight, Q: [...straight, ...diagonal], K: [...straight, ...diagonal] }[kind];
  for (const [dx, dy] of ways) {
    for (let step = 1; step <= ("NK".includes(kind) ? 1 : 7); step++) {
      const square = at(dx * step, dy * step);
      if (!square || pieces[square]?.[0] === "w") break;
      found.push(square);
      if (pieces[square]) break;
    }
  }
  return found;
}

function play(from, to) {
  selected = null;
  if (from === BEST[0] && to === BEST[1]) return solve("solvedTitle");
  const wasPlayed = from === PLAYED[0] && to === PLAYED[1];
  say = ["puzzleTitle", wasPlayed ? "gameMove" : "weaker"];
  drawBoard();
}

function solve(title) {
  pieces[BEST[1]] = pieces[BEST[0]];
  delete pieces[BEST[0]];
  selected = null;
  solved = true;
  say = [title, "solvedText"];
  drawBoard();
}

const center = (square) => ["abcdefgh".indexOf(square[0]) + 0.5, 8.5 - Number(square[1])];

function arrow(from, to, color) {
  const [x1, y1] = center(from);
  const [x2, y2] = center(to);
  const length = Math.hypot(x2 - x1, y2 - y1);
  const [ux, uy] = [(x2 - x1) / length, (y2 - y1) / length];
  const [bx, by] = [x2 - ux * 0.42, y2 - uy * 0.42];
  const head = [[x2, y2], [bx - uy * 0.24, by + ux * 0.24], [bx + uy * 0.24, by - ux * 0.24]];
  return `<g opacity=".85" fill="${color}" stroke="${color}"><line x1="${x1 + ux * 0.3}" y1="${y1 + uy * 0.3}" x2="${bx}" y2="${by}" stroke-width=".17"/><polygon stroke="none" points="${head.join(" ")}"/></g>`;
}

function badge(square, sign, fill, ink) {
  const [x, y] = center(square);
  return `<circle cx="${x + 0.32}" cy="${y - 0.32}" r=".24" fill="${fill}"/><text class="badge" x="${x + 0.32}" y="${y - 0.17}" style="font-size:.42px" fill="${ink}">${sign}</text>`;
}

function drawBoard() {
  const focused = document.activeElement?.dataset.square;
  const open = selected ? targets(selected) : [];
  const names = t("pieces");
  let html = "";
  for (let rank = 8; rank >= 1; rank--) {
    for (const file of "abcdefgh") {
      const square = file + rank;
      const piece = pieces[square];
      const style = [
        ("abcdefgh".indexOf(file) + rank) % 2 ? "dark" : "",
        square === selected || (solved && BEST.includes(square)) ? "from" : "",
        !solved && piece?.[0] === "w" ? "mine" : "",
        open.includes(square) ? "target" : "",
        piece ? "taken" : "",
      ].join(" ");
      const label = piece ? `${square}, ${names[piece[0]]} ${names[piece[1]]}` : square;
      html += `<button type="button" class="${style}" data-square="${square}" aria-label="${label}">${piece ? `<img src="pieces/${piece}.webp" alt="" draggable="false">` : ""}</button>`;
    }
  }
  const drawing = solved
    ? arrow("e7", "g8", "#2f7d3f") + arrow("e7", "c6", "#2f7d3f") + badge("e7", "!", "#f2b632", "#0f3a2b")
    : arrow(...PLAYED, "#dd6a1f") + badge(PLAYED[1], "?", "#c24a0a", "#fff");
  board.innerHTML = `${html}<svg viewBox="0 0 8 8" aria-hidden="true">${drawing}</svg>`;
  if (focused) board.querySelector(`[data-square="${focused}"]`).focus({ preventScroll: true });

  board.setAttribute("aria-label", t("boardLabel"));
  $("#say-title").textContent = t(say[0]);
  $("#say-text").textContent = t(say[1]);
  $("#answer").textContent = t(solved ? "again" : "answer");
  $("#hint").disabled = solved;
  $("#hint").style.visibility = solved ? "hidden" : "";
  $(".puzzle").classList.toggle("solved", solved);
}

const squareAt = (event) =>
  document.elementFromPoint(event.clientX, event.clientY)?.closest("[data-square]")?.dataset.square;

function tap(square) {
  if (solved) return;
  if (selected && targets(selected).includes(square)) return play(selected, square);
  selected = pieces[square]?.[0] === "w" && square !== selected ? square : null;
  drawBoard();
}

board.setAttribute("role", "group");
board.addEventListener("click", (event) => {
  const square = event.target.closest("[data-square]")?.dataset.square;
  if (square) tap(square);
});

// Donani sudrab qo'yish ham ishlaydi.
let dragged = null;
board.addEventListener("pointerdown", (event) => { dragged = squareAt(event); });
board.addEventListener("pointercancel", () => { dragged = null; });
board.addEventListener("pointerup", (event) => {
  const [from, to] = [dragged, squareAt(event)];
  dragged = null;
  if (solved || !from || !to || from === to || pieces[from]?.[0] !== "w") return;
  if (targets(from).includes(to)) play(from, to);
});

$("#hint").addEventListener("click", () => {
  selected = BEST[0];
  say = ["puzzleTitle", "hintText"];
  drawBoard();
});
$("#answer").addEventListener("click", () => {
  if (!solved) return solve("shownTitle");
  reset();
  drawBoard();
});

reset();
setLanguage(language);
