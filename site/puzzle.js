// Birinchi ekrandagi doska. Donani ushlab surish ham, bosib yurish ham mumkin.
// To'g'ri yo'ldan chiqqan odam bemalol o'ynayveradi: raqib opponent.js da.
import { Chess } from "./lib/chess.js";
import { reply } from "./opponent.js";
import { PUZZLES } from "./puzzles.js";

const $ = (selector) => document.querySelector(selector);
const board = $("#board");
const REPLY_DELAY = 450;

let t = () => "";
let language = "uz";

let index = 0;
let puzzle;
let line; // ["f5e7", ...]
let me; // "w" yoki "b"
let chess;
let selected = null;
let hinted = false;
let solved = null; // null, "found" yoki "shown"
let capturedMine = false; // raqib oxirgi javobida donamizni oldi
let timer = 0; // raqib o'ylayapti
const done = new Set();

// ---------- Holat ----------

const played = () => chess.history({ verbose: true }).map((move) => move.from + move.to);
const onLine = () => played().every((move, i) => move === line[i]);
const myTurn = () => !solved && !timer && !chess.isGameOver() && chess.turn() === me;
const targets = (from) => new Set(chess.moves({ square: from, verbose: true }).map((move) => move.to));

function open(next) {
  clearTimeout(timer);
  timer = 0;
  index = (next + PUZZLES.length) % PUZZLES.length;
  puzzle = PUZZLES[index];
  line = puzzle.line.split(" ");
  chess = new Chess(puzzle.fen);
  me = chess.turn();
  selected = null;
  hinted = false;
  solved = null;
  capturedMine = false;
  squares.forEach((button, i) => {
    const [x, y] = [i % 8, i >> 3];
    button.dataset.square = me === "w" ? "abcdefgh"[x] + (8 - y) : "hgfedcba"[x] + (y + 1);
  });
}

function finish(how) {
  solved = how;
  if (how === "found") done.add(index);
  try { localStorage.setItem("puzzle", (index + 1) % PUZZLES.length); } catch { /* saqlanmasa ham ishlaydi */ }
}

function play(from, to) {
  chess.move({ from, to, promotion: "q" });
  selected = null;
  hinted = false;
  capturedMine = false;
  if (chess.isCheckmate() || (onLine() && played().length === line.length)) finish("found");
  else if (!chess.isGameOver()) timer = setTimeout(answerMove, REPLY_DELAY);
  draw();
}

function answerMove() {
  const next = onLine() ? line[played().length] : null;
  const move = chess.move(next ? { from: next.slice(0, 2), to: next.slice(2) } : { ...reply(chess), promotion: "q" });
  capturedMine = Boolean(move.captured);
  timer = 0;
  draw();
}

/** Oxirgi yurishimizni raqibning javobi bilan birga qaytaradi. */
function takeBack() {
  clearTimeout(timer);
  timer = 0;
  do chess.undo(); while (chess.turn() !== me);
  capturedMine = false;
  selected = null;
  draw();
}

function showAnswer() {
  open(index);
  draw();
  const step = () => {
    const move = line[played().length];
    chess.move({ from: move.slice(0, 2), to: move.slice(2) });
    timer = 0;
    if (played().length === line.length) finish("shown");
    else timer = setTimeout(step, REPLY_DELAY + 250);
    draw();
  };
  timer = setTimeout(step, REPLY_DELAY);
}

// ---------- Chizish ----------

// Kataklar bir marta yasaladi: qayta yasalsa, barmoq bilan surish uzilib qoladi.
const squares = Array.from({ length: 64 }, (_, i) => {
  const button = document.createElement("button");
  button.type = "button";
  if ((i + (i >> 3)) % 2) button.classList.add("dark");
  return button;
});
const drawing = document.createElementNS("http://www.w3.org/2000/svg", "svg");
drawing.setAttribute("viewBox", "0 0 8 8");
drawing.setAttribute("aria-hidden", "true");
board.setAttribute("role", "group");
board.replaceChildren(...squares, drawing);

/** Katakning ekrandagi o'rni: chapdan va tepadan, 0..7. */
function place(square) {
  const [x, y] = ["abcdefgh".indexOf(square[0]), 8 - Number(square[1])];
  return me === "w" ? [x, y] : [7 - x, 7 - y];
}

const pieces = new Map(); // katak -> { name, image }

function moveImage(image, square) {
  const [x, y] = place(square);
  image.style.transform = `translate(${x * 100}%, ${y * 100}%)`;
}

/** Rasmlarni pozitsiyaga moslaydi. Joyi o'zgargan dona surilib boradi. */
function syncPieces() {
  const wanted = new Map();
  for (const piece of chess.board().flat()) if (piece) wanted.set(piece.square, piece.color + piece.type.toUpperCase());
  const spare = [];
  for (const [square, piece] of pieces) {
    if (wanted.get(square) === piece.name) continue;
    spare.push(piece);
    pieces.delete(square);
  }
  for (const [square, name] of wanted) {
    let piece = pieces.get(square);
    if (!piece) {
      const found = spare.findIndex((other) => other.name === name);
      if (found >= 0) [piece] = spare.splice(found, 1);
      else {
        piece = { name, image: new Image() };
        piece.image.src = `pieces/${name}.webp`;
        piece.image.alt = "";
        piece.image.draggable = false;
      }
      pieces.set(square, piece);
    }
    moveImage(piece.image, square);
    if (!piece.image.isConnected) board.insertBefore(piece.image, drawing);
  }
  for (const piece of spare) piece.image.remove();
}

function badge(square) {
  const [x, y] = place(square);
  const [cx, cy] = [Math.min(x + 0.82, 7.74), Math.max(y + 0.18, 0.26)];
  return `<circle cx="${cx}" cy="${cy}" r=".24" fill="#f2b632"/><text class="badge" x="${cx}" y="${cy + 0.15}" style="font-size:.42px" fill="#0f3a2b">!</text>`;
}

function message() {
  const side = t(me === "w" ? "whiteMoves" : "blackMoves");
  if (solved) return [t(solved === "found" ? "foundTitle" : "shownTitle"), onLine() ? puzzle.why[language] : t("otherMate")];
  const task = t(puzzle.goal === "mate" ? "taskMate" : "taskWin");
  if (chess.isGameOver()) return [t("overTitle"), t("overText")];
  if (hinted) return [task, puzzle.hint[language]];
  if (onLine()) return [task, played().length > 1 ? t("goOn") : `${side} ${t("howTo")}`];
  if (timer) return [t("offTitle"), t("thinking")];
  return [t("offTitle"), t(capturedMine ? "offCaptured" : "offText")];
}

function draw() {
  syncPieces();
  const active = myTurn();
  const open = active && selected ? targets(selected) : new Set();
  const last = chess.history({ verbose: true }).at(-1);
  const hintFrom = hinted ? line[played().length].slice(0, 2) : null;
  const mated = chess.isCheckmate() ? kingSquare() : null;
  const names = t("pieces");
  for (const button of squares) {
    const { square } = button.dataset;
    const piece = pieces.get(square)?.name;
    button.classList.toggle("mine", active && piece?.[0] === me);
    button.classList.toggle("from", [selected, hintFrom, last?.from, last?.to].includes(square));
    button.classList.toggle("target", open.has(square));
    button.classList.toggle("mated", square === mated);
    button.classList.toggle("taken", Boolean(piece));
    button.setAttribute("aria-label", piece ? `${square}, ${names[piece[0]]} ${names[piece[1]]}` : square);
  }
  board.setAttribute("aria-label", t("boardLabel"));
  drawing.innerHTML = solved ? badge(last.to) : "";

  const [title, text] = message();
  $("#say-title").textContent = title;
  $("#say-text").textContent = text;
  $("#say-side").src = `pieces/${me}K.webp`;
  $(".puzzle").classList.toggle("solved", Boolean(solved));

  const off = !solved && !onLine();
  $("#first").textContent = t(solved ? "again" : off ? "takeBack" : "answer");
  $("#second").textContent = t(solved ? "next" : off ? "answer" : "hint");
  $("#second").classList.toggle("gold", Boolean(solved));
  $("#second").classList.toggle("cream", !solved);
  $("#steps").querySelectorAll("button").forEach((button, i) => {
    button.setAttribute("aria-label", `${t("puzzleNumber")} ${i + 1}`);
    button.setAttribute("aria-current", i === index);
    button.classList.toggle("done", done.has(i));
  });
}

function kingSquare() {
  const loser = chess.turn();
  return chess.board().flat().find((piece) => piece?.type === "k" && piece.color === loser).square;
}

// ---------- Boshqarish ----------

const squareAt = (event) =>
  document.elementFromPoint(event.clientX, event.clientY)?.closest("#board [data-square]")?.dataset.square;
const isMine = (square) => pieces.get(square)?.name[0] === me;

let drag = null; // { from, x, y, moved, image, wasSelected }

function press(square) {
  if (!myTurn()) return false;
  if (selected && targets(selected).has(square)) {
    play(selected, square);
    return false;
  }
  selected = isMine(square) ? square : null;
  draw();
  return Boolean(selected);
}

board.addEventListener("pointerdown", (event) => {
  const square = squareAt(event);
  if (!square || event.button || drag) return;
  const wasSelected = selected === square;
  if (!press(square)) return;
  board.setPointerCapture(event.pointerId);
  drag = { from: square, x: event.clientX, y: event.clientY, moved: false, image: pieces.get(square).image, wasSelected };
});

board.addEventListener("pointermove", (event) => {
  if (!drag) return;
  if (!drag.moved && Math.hypot(event.clientX - drag.x, event.clientY - drag.y) < 5) return;
  drag.moved = true;
  drag.image.classList.add("held");
  const box = board.getBoundingClientRect();
  const size = box.width / 8;
  drag.image.style.transform = `translate(${event.clientX - box.left - size / 2}px, ${event.clientY - box.top - size / 2}px)`;
});

function drop(event) {
  if (!drag) return;
  const { from, moved, image, wasSelected } = drag;
  drag = null;
  image.classList.remove("held");
  const to = event.type === "pointerup" ? squareAt(event) : null;
  if (moved && to && targets(from).has(to)) return play(from, to);
  // Noto'g'ri joyga qo'yilgan dona o'z katagiga qaytadi, tanlangan qoladi.
  if (!moved && wasSelected) selected = null;
  draw();
}
board.addEventListener("pointerup", drop);
board.addEventListener("pointercancel", drop);

// Klaviatura: Enter va probel. Sichqoncha bosishi yuqorida hisoblangan.
board.addEventListener("click", (event) => {
  const square = event.target.closest("[data-square]")?.dataset.square;
  if (event.detail === 0 && square) press(square);
});

$("#first").addEventListener("click", () => {
  if (solved) { open(index); draw(); }
  else if (!onLine()) takeBack();
  else showAnswer();
});
$("#second").addEventListener("click", () => {
  if (solved) { open(index + 1); draw(); }
  else if (!onLine()) showAnswer();
  else if (myTurn()) {
    hinted = true;
    selected = line[played().length].slice(0, 2);
    draw();
  }
});
$("#steps").replaceChildren(...PUZZLES.map((_, i) => {
  const button = document.createElement("button");
  button.type = "button";
  button.addEventListener("click", () => { open(i); draw(); });
  return button;
}));

/** Til almashganda ham shu chaqiriladi, o'yin holati saqlanib qoladi. */
export function showPuzzle(texts, code) {
  t = texts;
  language = code;
  if (!puzzle) {
    let saved = 0;
    try { saved = Number(localStorage.getItem("puzzle")) || 0; } catch { /* yopiq bo'lishi mumkin */ }
    open(saved);
  }
  draw();
}
