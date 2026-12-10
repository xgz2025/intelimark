//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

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
// between them, in any language.
function letterIndex() {
  const letters = [];
  const nodeOf = [];
  const offsetOf = [];
  const nodes = [];
  const skipped = /^(SCRIPT|STYLE|NOSCRIPT|TEXTAREA|INPUT|SELECT|OPTION|TEMPLATE|SVG)$/i;
  const walker = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT, {
    acceptNode(node) {
      const parent = node.parentElement;
      if (!parent || skipped.test(parent.tagName) || parent.closest("[data-laterwise-ui]")) return NodeFilter.FILTER_REJECT;
      return NodeFilter.FILTER_ACCEPT;
    }
  });
  for (let node = walker.nextNode(); node && letters.length < 2000000; node = walker.nextNode()) {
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
  return { text: letters.join(""), nodeOf, offsetOf, nodes };
}

function lettersOf(text) {
  return (text || "").replace(/\s+/g, "");
}

// Where a highlight's words are: the place whose letters before and after are most like
// the ones saved with it, else the first.
function findHighlight(index, highlight) {
  const exact = lettersOf(highlight.exact);
  if (!exact) return null;
  const prefix = lettersOf(highlight.prefix);
  const suffix = lettersOf(highlight.suffix);
  let best = -1;
  let bestScore = -1;
  for (let at = index.text.indexOf(exact), tries = 0; at >= 0 && tries < 50; at = index.text.indexOf(exact, at + 1), tries++) {
    let score = 0;
    if (prefix) {
      const before = index.text.slice(Math.max(0, at - prefix.length), at);
      while (score < before.length && before[before.length - 1 - score] === prefix[prefix.length - 1 - score]) score++;
    }
    if (suffix) {
      const after = index.text.slice(at + exact.length, at + exact.length + suffix.length);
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

function markStyle(color) {
  return "background-color:" + (highlightColors[color] || highlightColors.yellow) + " !important;color:inherit !important;" +
    "border-radius:2px !important;padding:0 !important;margin:0 !important;box-shadow:none !important;";
}

// Wraps the letters from `start` to `end` (the index's) in marks, one per text node.
function wrap(index, start, end, id, color) {
  const first = index.nodeOf[start];
  const last = index.nodeOf[end];
  for (let n = last; n >= first; n--) {
    const node = index.nodes[n];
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
  let exact = selection ? selection.toString().trim() : "";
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
    fresh[id].text += mark.textContent;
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
