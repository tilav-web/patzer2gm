import { chooseLanguage, firstLanguage } from "./language.js";

function show(code) {
  document.documentElement.lang = code;
  for (const article of document.querySelectorAll("article")) article.hidden = article.lang !== code;
  document.title = `Patzer2GM: ${document.querySelector("article:not([hidden]) h1").textContent}`;
  for (const button of document.querySelectorAll("[data-lang]")) button.setAttribute("aria-pressed", button.dataset.lang === code);
}

chooseLanguage(show);
show(firstLanguage());
