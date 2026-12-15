//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// BEGIN laterwiseMathText
// A formula (MathML) written on one line, as it reads: "n = O(H²/ϵ² (Δ + log 1/δ))", not
// one symbol per line as Safari copies it. The same in the Safari extension, the share
// sheet and the Reader; the Reader's copy writes its text alike (MathLine.swift), so a
// highlight's words are found again in it.
var laterwiseSuperscripts = {
  "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
  "+": "⁺", "−": "⁻", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", "*": "*", "∗": "*", "′": "′", "⊤": "ᵀ",
  "a": "ᵃ", "b": "ᵇ", "c": "ᶜ", "d": "ᵈ", "e": "ᵉ", "f": "ᶠ", "g": "ᵍ", "h": "ʰ", "i": "ⁱ", "j": "ʲ", "k": "ᵏ",
  "l": "ˡ", "m": "ᵐ", "n": "ⁿ", "o": "ᵒ", "p": "ᵖ", "r": "ʳ", "s": "ˢ", "t": "ᵗ", "u": "ᵘ", "v": "ᵛ", "w": "ʷ",
  "x": "ˣ", "y": "ʸ", "z": "ᶻ", "A": "ᴬ", "B": "ᴮ", "D": "ᴰ", "E": "ᴱ", "G": "ᴳ", "H": "ᴴ", "I": "ᴵ", "J": "ᴶ",
  "K": "ᴷ", "L": "ᴸ", "M": "ᴹ", "N": "ᴺ", "O": "ᴼ", "P": "ᴾ", "R": "ᴿ", "T": "ᵀ", "U": "ᵁ", "V": "ⱽ", "W": "ᵂ"
};
var laterwiseSubscripts = {
  "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
  "+": "₊", "−": "₋", "-": "₋", "=": "₌", "(": "₍", ")": "₎",
  "a": "ₐ", "e": "ₑ", "h": "ₕ", "i": "ᵢ", "j": "ⱼ", "k": "ₖ", "l": "ₗ", "m": "ₘ", "n": "ₙ", "o": "ₒ", "p": "ₚ",
  "r": "ᵣ", "s": "ₛ", "t": "ₜ", "u": "ᵤ", "v": "ᵥ", "x": "ₓ"
};
var laterwiseAccents = {
  "^": "̂", "ˆ": "̂", "~": "̃", "˜": "̃", "¯": "̄", "‾": "̄", "˙": "̇",
  "¨": "̈", "→": "⃗", "⃗": "⃗"
};
var laterwiseRelations = "=≠<>≤≥≈∼≃≅≡∝≪≫∈∉∋⊂⊆⊃⊇→←⇒⇐⇔↔↦⟶≺≻⪯⪰∣";
var laterwiseBinaries = "+−-±∓×·÷∗⋆∘⊕⊗⊙∪∩∧∨∖";

function laterwiseChars(text) {
  return text.match(/[\uD800-\uDBFF][\uDC00-\uDFFF]|[\s\S]/g) || [];
}

function laterwiseMathName(node) {
  return String(node.localName || node.nodeName || "").toLowerCase();
}

function laterwiseMathChildren(node) {
  var children = [];
  for (var i = 0; i < node.childNodes.length; i++) {
    if (node.childNodes[i].nodeType === 1) children.push(node.childNodes[i]);
  }
  return children;
}

function laterwiseMathRaw(node) {
  if (node.nodeType === 3) return node.data;
  var text = "";
  for (var i = 0; i < node.childNodes.length; i++) text += laterwiseMathRaw(node.childNodes[i]);
  return text;
}

// A symbol's text: without the invisible operators MathML puts between symbols.
function laterwiseMathToken(node) {
  return laterwiseMathRaw(node).replace(/[⁡-⁤​]/g, "").replace(/\s+/g, " ");
}

function laterwiseTrim(text) {
  return text.replace(/^\s+|\s+$/g, "");
}

function laterwiseGrouped(text) {
  return laterwiseChars(text).length > 1 && /[ +−\-·×\/=]/.test(text) ? "(" + text + ")" : text;
}

// Raised or lowered where Unicode has every character of it, else "^(…)" or "_(…)".
function laterwiseScript(text, up) {
  text = text.replace(/\s+/g, "");
  if (!text) return "";
  var table = up ? laterwiseSuperscripts : laterwiseSubscripts;
  var chars = laterwiseChars(text);
  var mapped = "";
  for (var i = 0; i < chars.length; i++) {
    if (!Object.prototype.hasOwnProperty.call(table, chars[i])) {
      mapped = null;
      break;
    }
    mapped += table[chars[i]];
  }
  if (mapped !== null) return mapped;
  if (up && /^[′″]+$/.test(text)) return text;
  return (up ? "^" : "_") + (chars.length === 1 ? text : "(" + text + ")");
}

function laterwiseMathAttribute(node, name) {
  return node.getAttribute ? String(node.getAttribute(name) || "").toLowerCase() : "";
}

// A sum, an integral or a limit, with its limits: what follows it is spaced from it.
function laterwiseLimitsKind(base) {
  if (base.kind === "fn") return "fn";
  return /^[∑∏∐∫∬∭∮⋃⋂⨁⨂⋁⋀]$/.test(base.text) ? "spaced" : "";
}

// A part of a formula: its text, and what it is to the parts beside it.
function laterwiseMathPart(node) {
  var none = { text: "", kind: "" };
  if (!node || node.nodeType !== 1) return none;
  var name = laterwiseMathName(node);
  var kids = laterwiseMathChildren(node);
  var part = function (index) { return kids[index] ? laterwiseMathPart(kids[index]) : none; };
  var token;
  switch (name) {
    case "annotation": case "annotation-xml": case "mphantom": case "mprescripts": case "none":
      return none;
    case "semantics":
      return part(0);
    case "mi":
      token = laterwiseTrim(laterwiseMathToken(node));
      return { text: token, kind: /^[A-Za-z]{2,}$/.test(token) ? "fn" : "" };
    case "mn": case "ms":
      return { text: laterwiseTrim(laterwiseMathToken(node)), kind: "" };
    case "mtext":
      return { text: laterwiseMathToken(node), kind: "" };
    case "mspace":
      return { text: " ", kind: "" };
    case "mo":
      token = laterwiseTrim(laterwiseMathToken(node));
      if (!token) return none;
      if (laterwiseChars(token).length === 1) {
        if (laterwiseRelations.indexOf(token) >= 0) return { text: token, kind: "rel" };
        if (laterwiseBinaries.indexOf(token) >= 0) return { text: token, kind: "bin" };
        if ("([{⟨⌊⌈".indexOf(token) >= 0) return { text: token, kind: "open" };
        if (")]}⟩⌋⌉".indexOf(token) >= 0) return { text: token, kind: "close" };
      }
      if (token === "," || token === ";") return { text: token, kind: "sep" };
      return { text: token, kind: "" };
    case "msup":
      return { text: part(0).text + laterwiseScript(part(1).text, true), kind: part(0).kind === "fn" ? "fn" : "" };
    case "msub":
      return { text: part(0).text + laterwiseScript(part(1).text, false), kind: part(0).kind === "fn" ? "fn" : "" };
    case "msubsup": case "munderover":
      return { text: part(0).text + laterwiseScript(part(1).text, false) + laterwiseScript(part(2).text, true), kind: laterwiseLimitsKind(part(0)) };
    case "munder":
      if (laterwiseMathAttribute(node, "accentunder") === "true") return { text: part(0).text, kind: "" };
      return { text: part(0).text + laterwiseScript(part(1).text, false), kind: laterwiseLimitsKind(part(0)) };
    case "mover":
      token = kids[1] ? laterwiseTrim(laterwiseMathToken(kids[1])) : "";
      if (laterwiseMathAttribute(node, "accent") === "true" || (kids[1] && laterwiseMathAttribute(kids[1], "accent") === "true") ||
          laterwiseChars(token).length === 1 && "ˆ˜¯‾˙¨^~".indexOf(token) >= 0) {
        var base = part(0).text;
        var mark = Object.prototype.hasOwnProperty.call(laterwiseAccents, token) ? laterwiseAccents[token] : "";
        return { text: mark && laterwiseChars(base).length === 1 ? base + mark : base, kind: "" };
      }
      return { text: part(0).text + laterwiseScript(part(1).text, true), kind: laterwiseLimitsKind(part(0)) };
    case "mfrac":
      return { text: laterwiseGrouped(laterwiseTrim(part(0).text)) + "/" + laterwiseGrouped(laterwiseTrim(part(1).text)), kind: "spaced" };
    case "msqrt":
      return { text: "√" + laterwiseGrouped(laterwiseTrim(laterwiseMathRow(kids).text)), kind: "" };
    case "mroot":
      return { text: "√" + laterwiseGrouped(laterwiseTrim(part(0).text)), kind: "" };
    case "mfenced":
      var open = node.getAttribute && node.getAttribute("open") !== null ? String(node.getAttribute("open")) : "(";
      var close = node.getAttribute && node.getAttribute("close") !== null ? String(node.getAttribute("close")) : ")";
      var pieces = [];
      for (var f = 0; f < kids.length; f++) pieces.push(laterwiseTrim(laterwiseMathPart(kids[f]).text));
      return { text: open + pieces.join(", ") + close, kind: "" };
    case "mtable": case "mtr": case "mlabeledtr":
      var cells = [];
      for (var c = name === "mlabeledtr" ? 1 : 0; c < kids.length; c++) {
        var cell = laterwiseTrim(laterwiseMathPart(kids[c]).text);
        if (cell) cells.push(cell);
      }
      return { text: cells.join(name === "mtable" ? "; " : " "), kind: "" };
    default:
      return laterwiseMathRow(kids);
  }
}

// Parts side by side, spaced as a formula is read: "a + b", "−b", "log n", "f(x)".
function laterwiseMathRow(kids) {
  var out = "";
  var previous = null;
  var shown = 0;
  var only = "";
  for (var i = 0; i < kids.length; i++) {
    var part = laterwiseMathPart(kids[i]);
    var text = part.text;
    if (!laterwiseTrim(text)) {
      if (text) out += " ";
      continue;
    }
    if (part.kind === "rel") {
      text = " " + text + " ";
    } else if (part.kind === "bin") {
      if (previous !== null && previous !== "rel" && previous !== "bin" && previous !== "open" && previous !== "sep") text = " " + text + " ";
    } else if (part.kind === "sep") {
      text = text + " ";
    }
    if ((previous === "fn" || previous === "spaced") && part.kind !== "rel" && part.kind !== "bin" && part.kind !== "sep" &&
        part.kind !== "close" && !(previous === "fn" && /^[(\[{⟨]/.test(text))) {
      out += " ";
    }
    out += text;
    previous = part.kind;
    shown++;
    only = part.kind;
  }
  return { text: out, kind: shown === 1 ? only : "" };
}

// The formula on one line.
function laterwiseMathLine(node) {
  return laterwiseTrim(laterwiseMathPart(node).text.replace(/\s+/g, " ")
    .replace(/([(\[{⟨⌊⌈]) /g, "$1").replace(/ ([)\]}⟩⌋⌉,;])/g, "$1"));
}

// The selected words as they read, each formula in them on one line (the whole formula,
// if only part of it is selected); else as Safari gives them.
function laterwiseSelectionText(selection) {
  if (!selection || !selection.rangeCount) return "";
  var plain = selection.toString();
  if (typeof document === "undefined" || !document.querySelector("math")) return laterwiseTrim(plain);
  var range = selection.getRangeAt(0);
  var root = range.commonAncestorContainer;
  var element = root.nodeType === 1 ? root : root.parentElement;
  if (!element) return laterwiseTrim(plain);
  var inside = element.closest("math");
  if (inside) return laterwiseMathLine(inside);
  var formulas = element.querySelectorAll("math");
  var touched = false;
  for (var m = 0; m < formulas.length && !touched; m++) touched = range.intersectsNode(formulas[m]);
  if (!touched) return laterwiseTrim(plain);
  var out = "";
  var walk = function (node) {
    if (!range.intersectsNode(node)) return;
    if (node.nodeType === 3) {
      // Text set invisible (arXiv's spacing letters) isn't part of what is read, as Safari's
      // own selection text and the Reader's copy leave it out.
      if (node.parentElement && window.getComputedStyle(node.parentElement).visibility === "hidden") return;
      var data = node.data;
      var end = node === range.endContainer ? range.endOffset : data.length;
      var start = node === range.startContainer ? range.startOffset : 0;
      out += data.slice(start, end).replace(/\s+/g, " ");
      return;
    }
    if (node.nodeType !== 1) return;
    var name = laterwiseMathName(node);
    if (/^(script|style|noscript|template|svg|textarea)$/.test(name) || node.hasAttribute("data-laterwise-ui")) return;
    if (name === "math") {
      out += " " + laterwiseMathLine(node) + " ";
      return;
    }
    if (name === "br") {
      out += "\n";
      return;
    }
    var display = window.getComputedStyle(node).display || "";
    if (display === "none") return;
    var block = display.indexOf("inline") !== 0 && display !== "contents";
    if (block) out += "\n";
    for (var i = 0; i < node.childNodes.length; i++) walk(node.childNodes[i]);
    if (block) out += "\n";
  };
  walk(element);
  var lines = out.split("\n");
  var kept = [];
  for (var l = 0; l < lines.length; l++) {
    var line = laterwiseTrim(lines[l].replace(/ +/g, " ").replace(/ ([,.;:!?)\]])/g, "$1").replace(/([(\[]) /g, "$1"));
    if (line) kept.push(line);
  }
  return kept.join("\n");
}
// END laterwiseMathText

// BEGIN laterwiseHighlights
// Finding and drawing highlights by their words (Docs/highlights.md): the same in the
// Safari extension (content.js) and the app's Reader (Extensions/Shared/Highlights.js).
var maxExact = 2000;
var contextLength = 48;

// Text just before or after the selection, in whole words, for a text-fragment link.
function textAround(selection, before) {
  if (!selection.rangeCount) return null;
  const range = selection.getRangeAt(0);
  const node = before ? range.startContainer : range.endContainer;
  // Offsets count characters only in text nodes; in an element they count children.
  if (node.nodeType !== Node.TEXT_NODE) return null;
  // In a formula, the symbols beside it aren't words around it.
  if (node.parentElement && node.parentElement.closest("math")) return null;
  const text = node.data;
  let snippet;
  if (before) {
    const start = Math.max(0, range.startOffset - contextLength);
    snippet = text.slice(start, range.startOffset);
    // Text fragments match whole words: drop one cut in half.
    if (start > 0 && /\S/.test(text[start - 1])) snippet = snippet.replace(/^\S*/, "");
  } else {
    const end = range.endOffset + contextLength;
    snippet = text.slice(range.endOffset, end);
    if (end < text.length && /\S/.test(text[end])) snippet = snippet.replace(/\S*$/, "");
  }
  snippet = snippet.trim();
  return snippet.length ? snippet : null;
}

var highlightColors = {
  yellow: "rgba(255, 204, 0, 0.42)", green: "rgba(52, 199, 89, 0.34)", blue: "rgba(10, 132, 255, 0.3)",
  pink: "rgba(255, 45, 85, 0.28)", purple: "rgba(175, 82, 222, 0.3)"
};

// The page's text without its spaces and line breaks, each letter with the text node and
// offset it's at: a highlight's words are found whatever spaces and blocks Safari put
// between them, in any language. A formula is read on one line (laterwiseMathLine), as a
// highlight's words have it, its letters all at the formula.
function letterIndex() {
  const letters = [];
  const nodeOf = [];
  const offsetOf = [];
  const nodes = [];
  const hasFormulas = Boolean(document.querySelector("math"));
  const formulas = new Set();
  const skipped = /^(SCRIPT|STYLE|NOSCRIPT|TEXTAREA|INPUT|SELECT|OPTION|TEMPLATE|SVG)$/i;
  // Text set invisible in the page's own style (arXiv's spacing letters) isn't read: the
  // selected words and the Reader's copy leave it out.
  let lastParent = null;
  let lastHidden = false;
  const hidden = (parent) => {
    if (parent !== lastParent) {
      lastParent = parent;
      lastHidden = Boolean(parent.closest('[style*="visibility" i]')) && window.getComputedStyle(parent).visibility === "hidden";
    }
    return lastHidden;
  };
  const walker = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT, {
    acceptNode(node) {
      const parent = node.parentElement;
      if (!parent || skipped.test(parent.tagName) || parent.closest("[data-laterwise-ui]") || hidden(parent)) return NodeFilter.FILTER_REJECT;
      return NodeFilter.FILTER_ACCEPT;
    }
  });
  for (let node = walker.nextNode(); node && letters.length < 2000000; node = walker.nextNode()) {
    const formula = hasFormulas ? node.parentElement.closest("math") : null;
    if (formula) {
      if (formulas.has(formula)) continue;
      formulas.add(formula);
      const line = laterwiseMathLine(formula);
      let shown = false;
      for (let i = 0; i < line.length; i++) {
        if (/\s/.test(line[i])) continue;
        if (!shown) {
          nodes.push(formula);
          shown = true;
        }
        letters.push(line[i]);
        nodeOf.push(nodes.length - 1);
        offsetOf.push(-1);
      }
      continue;
    }
    const data = node.data;
    let added = false;
    for (let i = 0; i < data.length; i++) {
      if (/\s/.test(data[i])) continue;
      if (!added) {
        nodes.push(node);
        added = true;
      }
      letters.push(data[i]);
      nodeOf.push(nodes.length - 1);
      offsetOf.push(i);
    }
  }
  return { text: letters.join(""), nodeOf, offsetOf, nodes, hasFormulas };
}

function lettersOf(text) {
  return (text || "").replace(/\s+/g, "");
}

// Where `exact` is in `text`: the place whose letters before and after are most like the
// ones saved with it, else the first.
function bestPlace(text, exact, prefix, suffix) {
  let best = -1;
  let bestScore = -1;
  for (let at = text.indexOf(exact), tries = 0; at >= 0 && tries < 50; at = text.indexOf(exact, at + 1), tries++) {
    let score = 0;
    if (prefix) {
      const before = text.slice(Math.max(0, at - prefix.length), at);
      while (score < before.length && before[before.length - 1 - score] === prefix[prefix.length - 1 - score]) score++;
    }
    if (suffix) {
      const after = text.slice(at + exact.length, at + exact.length + suffix.length);
      let same = 0;
      while (same < after.length && after[same] === suffix[same]) same++;
      score += same;
    }
    if (score > bestScore) {
      best = at;
      bestScore = score;
    }
  }
  return best < 0 ? null : { start: best, end: best + exact.length - 1 };
}

// Letters compared without a formula's brackets, slashes, roots, accents and raised or
// lowered characters: a highlight saved before formulas were read on one line has its
// symbols one by one ("H 2 ϵ 2"), the page now "H²/ϵ²".
var foldedAway = /[()\[\]{}\/^_√\u0300-\u036F\u20D0-\u20FFˆ˜¯‾˙¨\u2061-\u2064\u200B]/;
var unscripted = (function () {
  const table = {};
  for (const scripts of [laterwiseSuperscripts, laterwiseSubscripts]) {
    for (const key of Object.keys(scripts)) if (!table[scripts[key]]) table[scripts[key]] = key === "-" ? "−" : key;
  }
  return table;
})();

function folded(text) {
  const letters = [];
  const at = [];
  for (let i = 0; i < text.length; i++) {
    if (foldedAway.test(text[i])) continue;
    letters.push(unscripted[text[i]] || text[i]);
    at.push(i);
  }
  return { text: letters.join(""), at };
}

// Where a highlight's words are.
function findHighlight(index, highlight) {
  const exact = lettersOf(highlight.exact);
  if (!exact) return null;
  const prefix = lettersOf(highlight.prefix);
  const suffix = lettersOf(highlight.suffix);
  const place = findLetters(index, exact, prefix, suffix);
  if (place || exact.length < trimmedLetters + 1) return place;
  // A few letters at either end the page hasn't: a highlight saved with a hidden spacing
  // letter (arXiv's), which the selection now leaves out. Fewest letters left out first.
  for (let cut = 1; cut <= 2 * maxTrim; cut++) {
    for (let start = Math.min(cut, maxTrim); start >= cut - Math.min(cut, maxTrim); start--) {
      const part = exact.slice(start, exact.length - (cut - start));
      if (part.length < trimmedLetters) continue;
      const found = findLetters(index, part, prefix, suffix);
      if (found) return found;
    }
  }
  return null;
}
var maxTrim = 3;
var trimmedLetters = 16;

function findLetters(index, exact, prefix, suffix) {
  const place = bestPlace(index.text, exact, prefix, suffix);
  if (place || !index.hasFormulas) return place;
  index.folded = index.folded || folded(index.text);
  const foldedExact = folded(exact).text;
  if (!foldedExact) return null;
  const old = bestPlace(index.folded.text, foldedExact, folded(prefix).text, folded(suffix).text);
  return old ? { start: index.folded.at[old.start], end: index.folded.at[old.end] } : null;
}

function markStyle(color) {
  return "background-color:" + (highlightColors[color] || highlightColors.yellow) + " !important;color:inherit !important;" +
    "border-radius:2px !important;padding:0 !important;margin:0 !important;box-shadow:none !important;";
}

// A formula highlighted as a whole: a mark around it, not in its symbols.
function wrapFormula(formula, id, color) {
  const parent = formula.parentNode;
  if (!parent || (parent.nodeName === "MARK" && parent.getAttribute("data-laterwise-highlight") === id)) return;
  const mark = document.createElement("mark");
  mark.setAttribute("data-laterwise-highlight", id);
  mark.setAttribute("data-laterwise-color", color || "");
  const block = formula.getAttribute("display") === "block" || window.getComputedStyle(formula).display === "block";
  mark.style.cssText = markStyle(color) + (block ? "display:block !important;" : "");
  parent.insertBefore(mark, formula);
  mark.appendChild(formula);
}

// Wraps the letters from `start` to `end` (the index's) in marks, one per text node.
function wrap(index, start, end, id, color) {
  const first = index.nodeOf[start];
  const last = index.nodeOf[end];
  for (let n = last; n >= first; n--) {
    const node = index.nodes[n];
    if (node.nodeType === Node.ELEMENT_NODE) {
      wrapFormula(node, id, color);
      continue;
    }
    const from = n === first ? index.offsetOf[start] : 0;
    const to = n === last ? index.offsetOf[end] + 1 : node.data.length;
    if (to <= from || !node.parentNode || !/\S/.test(node.data.slice(from, to))) continue;
    if (to < node.data.length) node.splitText(to);
    const middle = from > 0 ? node.splitText(from) : node;
    const mark = document.createElement("mark");
    mark.setAttribute("data-laterwise-highlight", id);
    mark.setAttribute("data-laterwise-color", color || "");
    mark.style.cssText = markStyle(color);
    middle.parentNode.insertBefore(mark, middle);
    mark.appendChild(middle);
  }
}

function drawHighlights(highlights) {
  const waiting = (highlights || []).filter((highlight) => highlight && highlight.id &&
    !document.querySelector('mark[data-laterwise-highlight="' + CSS.escape(highlight.id) + '"]'));
  if (!waiting.length) return;
  // The page's text read once; each highlight found in it, then drawn from the last on
  // the page to the first: drawing one splits only text at and after it, so the places
  // found for those before it stay right.
  const index = letterIndex();
  const found = [];
  for (const highlight of waiting) {
    const place = findHighlight(index, highlight);
    if (place) found.push({ start: place.start, end: place.end, id: highlight.id, color: highlight.color });
  }
  found.sort((a, b) => b.start - a.start);
  for (const place of found) wrap(index, place.start, place.end, place.id, place.color);
}

// The words selected, with the words just before and after them: a highlight's quote.
function selectionQuote(selection) {
  let exact = laterwiseSelectionText(selection);
  if (!exact || !selection.rangeCount) return null;
  const truncated = exact.length > maxExact;
  if (truncated) exact = exact.slice(0, maxExact).replace(/\s+\S*$/, "");
  return { exact: exact, prefix: textAround(selection, true), suffix: truncated ? null : textAround(selection, false) };
}

// Takes away the marks drawn for highlights not in `keep` (their IDs), and those whose
// colour changed, leaving the page's text as it was.
function eraseHighlights(keep) {
  const kept = keep || {};
  const parents = new Set();
  for (const mark of document.querySelectorAll("mark[data-laterwise-highlight]")) {
    const id = mark.getAttribute("data-laterwise-highlight");
    if (Object.prototype.hasOwnProperty.call(kept, id) && (mark.getAttribute("data-laterwise-color") || "") === (kept[id] || "")) continue;
    const parent = mark.parentNode;
    if (!parent) continue;
    while (mark.firstChild) parent.insertBefore(mark.firstChild, mark);
    parent.removeChild(mark);
    parents.add(parent);
  }
  for (const parent of parents) parent.normalize();
}

// A mark's words as a highlight has them: a formula in it on one line.
function markedText(node) {
  if (node.nodeType === Node.TEXT_NODE) return node.data;
  if (node.nodeType !== Node.ELEMENT_NODE) return "";
  if (laterwiseMathName(node) === "math") return laterwiseMathLine(node);
  let text = "";
  for (const child of node.childNodes) text += markedText(child);
  return text;
}

// The page's highlights made what Laterwise says they are now: those deleted, or whose
// colour changed (in the app, the Reader, another device), taken away; those missing
// drawn. One just marked here and not in the list yet (Laterwise hasn't saved it) stays.
function applyHighlights(highlights) {
  const list = (highlights || []).filter((highlight) => highlight && highlight.id && highlight.exact);
  const saved = new Set(list.map((highlight) => lettersOf(highlight.exact).toLowerCase()));
  const keep = {};
  for (const highlight of list) keep[highlight.id] = highlight.color || "";
  const fresh = {};
  for (const mark of document.querySelectorAll("mark[data-laterwise-highlight]")) {
    const id = mark.getAttribute("data-laterwise-highlight") || "";
    if (!id.startsWith("new-")) continue;
    fresh[id] = fresh[id] || { text: "", color: mark.getAttribute("data-laterwise-color") || "" };
    fresh[id].text += markedText(mark);
  }
  for (const id of Object.keys(fresh)) {
    if (!saved.has(lettersOf(fresh[id].text).toLowerCase())) keep[id] = fresh[id].color;
  }
  eraseHighlights(keep);
  drawHighlights(list);
}

// Scrolls a highlight drawn on the page into the middle of the window; false if it isn't.
function revealHighlight(id) {
  const mark = document.querySelector('mark[data-laterwise-highlight="' + CSS.escape(id) + '"]');
  if (!mark) return false;
  mark.scrollIntoView({ block: "center" });
  return true;
}
// END laterwiseHighlights
