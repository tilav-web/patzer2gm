// Sahifa tilini tanlash, hamma sahifada bir xil.
const CODES = ["uz", "ru", "en"];

/** Havoladagi til, oldin tanlangani, qurilmaniki, bo'lmasa o'zbekcha. */
export function firstLanguage() {
  let saved = null;
  try { saved = localStorage.getItem("lang"); } catch { /* yopiq bo'lishi mumkin */ }
  const wanted = [new URLSearchParams(location.search).get("lang"), saved, navigator.language.slice(0, 2)];
  return wanted.find((code) => CODES.includes(code)) ?? "uz";
}

/** Til tugmalari bosilganda `show` ni chaqiradi va tanlovni eslab qoladi. */
export function chooseLanguage(show) {
  for (const button of document.querySelectorAll("[data-lang]")) {
    button.addEventListener("click", () => {
      const code = button.dataset.lang;
      try { localStorage.setItem("lang", code); } catch { /* saqlanmasa ham ishlaydi */ }
      history.replaceState(null, "", code === "uz" ? location.pathname : `?lang=${code}`);
      show(code);
    });
  }
}
