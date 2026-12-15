//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Runs inside Safari when a page is shared to Laterwise
// (NSExtensionJavaScriptPreprocessingFile). The result arrives in the share
// extension under NSExtensionJavaScriptPreprocessingResultsKey and is parsed by
// `PageCapture(dictionary:)` — keep the keys in sync with Safari/Resources/content.js.
var NextmarkPageCapture = function () {};

NextmarkPageCapture.prototype = {
  run: function (args) {
    var result;
    var started = Date.now();
    try {
      result = nextmarkCapturePage();
    } catch (error) {
      // An unusual page must not leave the share sheet waiting: send what's certain.
      result = { url: document.URL, title: document.title };
    }
    // Text Safari can pass on: a page's words cut in the middle of a character made of two
    // halves (math letters, emoji) or holding control characters would leave nothing.
    try {
      result = nextmarkWellFormed(result, 0);
    } catch (error) {
      result = { url: document.URL, title: document.title };
    }
    // How long it took, for the share sheet's diagnostics: a page Safari shares without
    // these results is told from one this script was slow on.
    result["laterwise:ms"] = String(Date.now() - started);
    args.completionFunction(result);
  },
  finalize: function (args) {}
};

function nextmarkWellFormed(value, depth) {
  if (typeof value === "string") {
    var text = typeof value.toWellFormed === "function" ? value.toWellFormed()
      : value.replace(/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/g, "\uFFFD").replace(/(^|[^\uD800-\uDBFF])[\uDC00-\uDFFF]/g, "$1\uFFFD");
    return text.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFE\uFFFF]/g, "");
  }
  if (!value || typeof value !== "object" || depth > 8) return value;
  // Nothing that isn't text, a number, a list or a dictionary: Safari passes the results
  // on as a property list, which has no null, and may drop them all for one.
  function kept(item) {
    return item !== null && item !== undefined && typeof item !== "function" && !(typeof item === "number" && !isFinite(item));
  }
  if (Array.isArray(value)) {
    return value.filter(kept).map(function (item) { return nextmarkWellFormed(item, depth + 1); });
  }
  var clean = {};
  Object.keys(value).forEach(function (key) {
    if (kept(value[key])) clean[key] = nextmarkWellFormed(value[key], depth + 1);
  });
  return clean;
}

var NEXTMARK_MAX_EXACT = 2000;
var NEXTMARK_CONTEXT_LENGTH = 48;

// Text just before or after the selection, in whole words, for a text-fragment link.
function nextmarkTextAround(selection, before) {
  if (!selection.rangeCount) return null;
  var range = selection.getRangeAt(0);
  var node = before ? range.startContainer : range.endContainer;
  // Offsets count characters only in text nodes; in an element they count children.
  if (node.nodeType !== Node.TEXT_NODE) return null;
  var text = node.data;
  var snippet;
  if (before) {
    var start = Math.max(0, range.startOffset - NEXTMARK_CONTEXT_LENGTH);
    snippet = text.slice(start, range.startOffset);
    // Text fragments match whole words: drop one cut in half.
    if (start > 0 && /\S/.test(text[start - 1])) snippet = snippet.replace(/^\S*/, "");
  } else {
    var end = range.endOffset + NEXTMARK_CONTEXT_LENGTH;
    snippet = text.slice(range.endOffset, end);
    if (end < text.length && /\S/.test(text[end])) snippet = snippet.replace(/\S*$/, "");
  }
  snippet = snippet.trim();
  return snippet.length ? snippet : null;
}

// Open Graph and product tags, and a price shown with schema.org microdata: what a
// shop page says about the product as the person saw it.
var NEXTMARK_META_KEYS = [
  "og:title", "og:description", "og:image", "og:site_name", "og:type", "description", "twitter:description",
  "product:price:amount", "product:price:currency", "og:price:amount", "og:price:currency",
  "product:brand", "product:availability",
  // A paper's or a story's (ArticleTags.swift): its authors are joined in "citation_authors".
  "citation_title", "citation_journal_title", "citation_conference_title", "citation_publication_date",
  "citation_date", "citation_online_date", "citation_doi", "citation_abstract", "citation_arxiv_id",
  "citation_publisher", "dc.title", "dc.creator", "dc.date", "prism.publicationname", "article:published_time", "og:article:author", "author"
];

// The price the page shows: kept the same as Extensions/Shared/ProductPrice.js.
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

// BEGIN laterwisePrice
function laterwisePrice() {
  var money = /(US\$|C\$|A\$|HK\$|S\$|NT\$|R\$|\$|€|£|¥|￥|₩|₹|RMB|CNY|USD|EUR|GBP|JPY)\s?\d[\d.,\s]*\d|\d[\d.,]*\s?(€|元|円|USD|EUR|kr|zł)|\d[\d.,]*\d/;
  var selectors = [
    // Amazon (desktop and mobile)
    "#corePriceDisplay_desktop_feature_div .a-price .a-offscreen",
    "#corePrice_feature_div .a-price .a-offscreen",
    "#corePrice_desktop .a-price .a-offscreen",
    "#corePrice_mobile_feature_div .a-price .a-offscreen",
    "#apex_desktop .a-price .a-offscreen",
    "#apex_offerDisplay_mobile .a-price .a-offscreen",
    "#priceblock_dealprice", "#priceblock_ourprice", "#price_inside_buybox", "#newBuyBoxPrice", "#kindle-price",
    // Target
    "[data-test='product-price']",
    // Shein
    ".productPrice .from", "#productMainPriceId", "[class*='productPrice__main']", ".product-intro__head-mainprice .original",
    ".product-intro__head-mainprice",
    "[class*='productPrice'] [class*='sale']", "[class*='product-intro__head-price']",
    // eBay, Walmart, Best Buy, AliExpress, Taobao and Tmall, JD, Zara, Uniqlo
    ".x-price-primary", "[data-testid='price-wrap'] [itemprop='price']", ".priceView-customer-price > span",
    ".product-price-current", "[class*='price--current']", "[class*='Price--priceText']", ".tm-price",
    ".summary-price .p-price", ".p-price .price", ".money-amount__main", ".fr-ec-price-text",
    // Apple Store
    ".rc-prices-fullprice", "[data-autom='price']",
    // Japan: Mercari, Yodobashi, Bic Camera, Yahoo! Shopping, Rakuten, ZOZOTOWN
    "[data-testid='price']", "#js_scl_unitPrice", ".productOwnPrice", ".bcs_price", ".elPriceNumber", ".price2",
    ".p-goods-information__price",
    // Microdata, anywhere
    "[itemprop='price']"
  ];
  function clean(text) {
    return (text || "").replace(/\s+/g, " ").trim();
  }
  // Digits a shop draws as pictures or in its own font read as "?" (JD's "¥2??89"):
  // not a price that can be read.
  var masked = /[?？\uFFFD]/;
  function priced(element) {
    if (!element) return null;
    var text = clean(element.getAttribute("content") || element.textContent);
    return text.length <= 40 && /\d/.test(text) && money.test(text) && !masked.test(text) && !isRange(text) ? text : null;
  }
  // A price range ("$24.00 - $36.00", a product's variants' together) isn't one price.
  function isRange(text) {
    var found = text.match(/(?:US\$|C\$|A\$|HK\$|S\$|NT\$|R\$|\$|€|£|¥|￥|₩|₹|RMB)\s?\d(?:[\d.,]*\d)?|\d(?:[\d.,]*\d)?\s?(?:€|元|円)/g);
    if (!found) return false;
    for (var r = 1; r < found.length; r++) {
      if (found[r].replace(/\s/g, "") !== found[0].replace(/\s/g, "")) return true;
    }
    return false;
  }
  function currency() {
    var tag = document.querySelector("meta[property='product:price:currency'], meta[property='og:price:currency'], [itemprop='priceCurrency']");
    return tag ? clean(tag.getAttribute("content") || tag.textContent) || null : null;
  }
  // A shop's price box holding the old price and the one paid now (Temu's #goods_price,
  // whose class names are made up anew with each build): the amount in the largest
  // type, not struck through (the old price, though the line may be drawn by a box
  // around it).
  var boxes = ["#goods_price"];
  // The one amount a text holds, said once or twice (Temu adds a copy for screen
  // readers: "$29.96$29.96"); null for none, or for two different ones.
  var eachAmount = /(?:US\$|C\$|A\$|HK\$|S\$|NT\$|R\$|\$|€|£|¥|￥|₩|₹|RMB)\s?\d(?:[\d.,]*\d)?|\d(?:[\d.,]*\d)?\s?(?:€|元|円)/g;
  function soleAmount(text) {
    var found = text.match(eachAmount);
    if (!found) return null;
    for (var a = 1; a < found.length; a++) {
      if (found[a].replace(/\s/g, "") !== found[0].replace(/\s/g, "")) return null;
    }
    return found[0];
  }
  function struck(element, box) {
    for (var node = element; node && node !== box.parentElement; node = node.parentElement) {
      var line = window.getComputedStyle(node);
      if ((line.textDecorationLine || line.textDecoration || "").indexOf("line-through") >= 0) return true;
    }
    return false;
  }
  for (var b = 0; b < boxes.length; b++) {
    var box = document.querySelector(boxes[b]);
    if (!box) continue;
    var shown = null;
    var shownSize = 0;
    var parts = box.querySelectorAll("*");
    for (var p = 0; p < parts.length && p < 300; p++) {
      var amount = priced(parts[p]);
      amount = amount && soleAmount(amount);
      if (!amount || struck(parts[p], box)) continue;
      var partSize = parseFloat(window.getComputedStyle(parts[p]).fontSize) || 0;
      for (var q = 0; q < parts[p].children.length; q++) {
        partSize = Math.max(partSize, parseFloat(window.getComputedStyle(parts[p].children[q]).fontSize) || 0);
      }
      if (partSize > shownSize) {
        shownSize = partSize;
        shown = amount;
      }
    }
    if (shown) return { price: shown, currency: currency(), source: "selector" };
  }
  // A price in parts: Costco's whole dollars (Text_single-price-whole-value) with its
  // sign and cents in elements beside it, taken together; its old price, when it's
  // reduced, is Text_promo-original-price.
  var wholes = ["[data-testid*='single-price-whole-value']", "[class*='single-price-whole-value']"];
  for (var w = 0; w < wholes.length; w++) {
    var whole = document.querySelector(wholes[w]);
    if (!whole || !/\d/.test(whole.textContent || "")) continue;
    var holder = whole;
    for (var up = 0, parent = whole.parentElement; parent && up < 3; up++, parent = parent.parentElement) {
      var said = clean(parent.textContent);
      if (said.length > 24 || !soleAmount(said)) break;
      holder = parent;
    }
    var read = priced(holder);
    if (read) return { price: read, currency: currency(), source: "selector" };
  }
  // A price block that says its amount with words or twice over (Best Buy's
  // price-block-customer-price, "$179.99Your price for this item is $179.99"): its
  // first amount. Its old price is price-block-regular-price.
  var blocks = ["[data-testid='price-block-customer-price']", "[data-testid='customer-price']"];
  for (var l = 0; l < blocks.length; l++) {
    var block = document.querySelector(blocks[l]);
    var blockText = block ? clean(block.textContent) : "";
    var first = blockText && !masked.test(blockText) ? blockText.match(eachAmount) : null;
    if (first) return { price: first[0], currency: currency(), source: "selector" };
  }
  for (var i = 0; i < selectors.length; i++) {
    var found = priced(document.querySelector(selectors[i]));
    if (found) return { price: found, currency: currency(), source: "selector" };
  }
  // The shop's own data in the page's scripts: Target, Shein and Walmart put the price
  // there before (or without) showing it. Kept the same as ProductPage.embeddedPatterns.
  // Quotes may be escaped: Target's data is JSON inside a JSON string.
  var embedded = [
    { host: /(^|\.)target\.com$/, pattern: /\\?"formatted_current_price\\?"\s*:\s*\\?"((?:[^"\\]|\\u[0-9a-fA-F]{4}){1,40})/, code: "USD" },
    { host: /(^|\.)target\.com$/, pattern: /\\?"current_retail\\?"\s*:\s*([\d.]{1,12})/, code: "USD" },
    { host: /(^|\.)shein\./, pattern: /\\?"salePrice\\?"\s*:\s*\{[^{}]{0,400}?\\?"amountWithSymbol\\?"\s*:\s*\\?"((?:[^"\\]|\\u[0-9a-fA-F]{4}){1,40})/, code: null },
    { host: /(^|\.)walmart\./, pattern: /\\?"currentPrice\\?"\s*:\s*\{[^{}]{0,400}?\\?"priceString\\?"\s*:\s*\\?"((?:[^"\\]|\\u[0-9a-fA-F]{4}){1,40})/, code: null }
  ];

  var scripts = document.querySelectorAll("script:not([src])");
  for (var k = 0; k < embedded.length; k++) {
    if (!embedded[k].host.test(location.hostname)) continue;
    for (var m = 0; m < scripts.length && m < 400; m++) {
      var match = embedded[k].pattern.exec(scripts[m].textContent || "");
      if (!match) continue;
      var value = clean(match[1].replace(/\\u([0-9a-fA-F]{4})/g, function (all, hex) {
        return String.fromCharCode(parseInt(hex, 16));
      }));
      if (/\d/.test(value)) return { price: value, currency: embedded[k].code || currency(), source: "selector" };
    }
  }
  // Otherwise the price a person would see: a currency amount near the top of the
  // page in the largest type, not struck through (that's the old price). Shops set the
  // currency sign and the cents small and the rest large, each in its own element
  // (JD, Taobao): an amount counts at the size of its largest part. A discount or a
  // coupon ("Save $5", "领券减¥1") isn't the price.
  var discount = /券|减|返|省|红包|满|补贴|\boff\b|\bsave\b|coupon|クーポン|割引|還元|相当/i;
  // The price everyone pays now, before what depends on the person: an amount labelled
  // after a subsidy or a coupon, or for members or new customers, counts for less, so a
  // plain price on the same page wins (and is still taken when it's the only one).
  // A Japanese shop's price before tax ("税抜", "税別", "本体価格") is shown beside the one paid.
  var conditional = /补贴后|券后|会员价|plus价|新人价|首单|预估|member price|with coupon|subscribe|税抜|税別|本体価格/i;
  var promotion = /福利包|抽奖|抽PLUS|年卡|赠品/i;
  // A monthly payment, or anything in a finance offer's box, isn't the price ("$45.00/mo").
  var monthly = /\/\s?mo\b|\/\s?month|per month|a month|monthly|每月|\/月|分期|月々|分割/i;
  var finance = "[data-testid*='finance'], [class*='finance'], [class*='Finance'], [class*='installment'], [class*='Installment']," +
    " [class*='klarna'], [class*='affirm'], [class*='afterpay']";
  var priceFont = /JDZH/i;
  var heading = document.querySelector("h1");
  var headingTop = heading ? heading.getBoundingClientRect().top + window.scrollY : 0;
  var symbol = /(US\$|C\$|A\$|HK\$|S\$|\$|€|£|¥|￥|₩|₹|RMB)\s?\d|\d\s?(€|元|円)/;
  // The page's text is walked once, from each currency sign up to the few small elements
  // around it: reading every element's text is slow on a page as big as a shop's.
  var sign = /[$€£¥￥₩₹]|RMB|元|円/;
  var tags = /^(SPAN|DIV|P|STRONG|B|INS|BDI|EM|I|H2|H3)$/;
  var seen = typeof WeakSet === "function" ? new WeakSet() : null;
  var walker = document.createTreeWalker(document.body || document.documentElement, NodeFilter.SHOW_TEXT, null);
  var best = null;
  var bestScore = 0;
  // A while at most: a page grown huge (an endless feed of prices) would take seconds,
  // and the product's own price is near its top, walked first.
  var started = Date.now();
  for (var n = 0, node = walker.nextNode(); node && n < 20000; n++, node = walker.nextNode()) {
    if ((n & 63) === 0 && Date.now() - started > 700) break;
    if (!sign.test(node.nodeValue || "")) continue;
    var element = node.parentElement;
    for (var depth = 0; element && depth < 3; depth++, element = element.parentElement) {
      if (seen) {
        if (seen.has(element)) break;
        seen.add(element);
      }
      if (element.children.length > 4) break;
      var text = clean(element.textContent);
      if (text.length > 24) break;
      if (!tags.test(element.tagName) || !symbol.test(text) || discount.test(text) || masked.test(text)) continue;
      if (monthly.test(text) || (element.closest && element.closest(finance))) continue;
      // One amount, not nothing: not a block with the old and new prices, or "￥0.00"
      // shipping.
      if (!/[1-9]/.test(text) || !soleAmount(text)) continue;
      var rect = element.getBoundingClientRect();
      if (rect.width === 0 || rect.height === 0) continue;
      var top = rect.top + window.scrollY;
      if (top > 2400) continue;
      var style = window.getComputedStyle(element);
      if (style.visibility === "hidden" || style.display === "none") continue;
      if ((style.textDecorationLine || style.textDecoration || "").indexOf("line-through") >= 0) continue;
      // A shop's own price font draws other digits than its text holds (JD's JDZH):
      // its text isn't the price.
      if (priceFont.test(style.fontFamily || "") || element.querySelector("[style*='JDZH']")) continue;
      var size = parseFloat(style.fontSize) || 0;
      var scrambled = false;
      for (var c = 0; c < element.children.length; c++) {
        var childStyle = window.getComputedStyle(element.children[c]);
        if (priceFont.test(childStyle.fontFamily || "")) scrambled = true;
        size = Math.max(size, parseFloat(childStyle.fontSize) || 0);
      }
      if (scrambled) continue;
      var score = size * (1 - Math.min(Math.abs(top - headingTop), 1600) / 3200) * (parseInt(style.fontWeight, 10) >= 600 ? 1.15 : 1);
      var label = element.parentElement ? clean(element.parentElement.textContent) : "";
      if (conditional.test(text) || (label.length <= 60 && conditional.test(label))) score *= 0.5;
      // A promotion's price isn't the product's ("1元福利包抽PLUS年卡！¥1.00").
      if (promotion.test(text) || (label.length <= 60 && promotion.test(label))) continue;
      // "$45.00" with "/mo" beside it, in an element of its own.
      var after = label.length <= 60 && label.indexOf(text) >= 0 ? label.slice(label.indexOf(text) + text.length) : "";
      if (/^\s*(\/\s?mo\b|\/\s?month|per month|a month|\/月)/i.test(after)) continue;
      if (score > bestScore) {
        bestScore = score;
        best = text;
      }
    }
  }
  return best ? { price: best, currency: currency(), source: "visible" } : null;
}
// END laterwisePrice

// BEGIN laterwiseShownName
// The product's name as its page shows it, for a page titled with its shop's name
// alone: Amazon's phone pages ("Amazon.com"), Taobao's, Tmall's, JD's and
// Pinduoduo's ("商品详情"). The elements and the rules are ShopPage.productName's.
function laterwiseShownName() {
  var host = location.hostname;
  var marketplace = /(^|\.)(taobao|tmall|jd|yangkeduo|pinduoduo)\.com$/.test(host);
  var selectors = ["#productTitle"];
  if (/(^|\.)amazon\./.test(host)) {
    selectors = ["#productTitle", "#title"];
  } else if (marketplace) {
    selectors = [".sku-title-name", ".sku-title", "[class*='mainTitle']", "[class*='MainTitle']", "h1", "span.enable-select",
      "[class*='goods-name']", "[class*='goodsName']", "[class*='goods_name']",
      "[class*='goods-title']", "[class*='goodsTitle']", "[class*='item-title']", "[class*='itemTitle']",
      "[class*='ItemTitle']", "[class*='product-name']", "[class*='productName']"];
  }
  var shopOnly = /^(拼多多|拼多多商城|淘宝|淘宝网|手机淘宝|天猫|京东|商品详情页?|宝贝详情|登录)$/;
  // A price or a payment plan isn't a name ("￥10.80 x 3期"), nor a tab's label with its
  // count ("用户评价·600+").
  var priceLike = /[¥￥$€£]\s*\d|[x×*]\s*\d+\s*期/;
  var tabLike = /[·•]\s*\d+\+?$|^(用户)?(评价|评论|问大家)/;
  // The element's words, if they can be a name, shown and near the top of the page.
  function said(node, shortest, longest, lowest) {
    if (node.children.length > 6) return null;
    var box = node.getBoundingClientRect();
    if (box.width === 0 || box.height === 0 || box.top + window.scrollY > lowest) return null;
    var text = (node.getAttribute("title") || node.textContent || "").replace(/\s+/g, " ").trim();
    return text.length >= shortest && text.length <= longest && !shopOnly.test(text) && !priceLike.test(text)
      && !tabLike.test(text) ? text : null;
  }
  for (var i = 0; i < selectors.length; i++) {
    var nodes = document.querySelectorAll(selectors[i]);
    for (var j = 0; j < nodes.length && j < 10; j++) {
      var text = said(nodes[j], 6, 400, Infinity);
      if (text) return text;
    }
  }
  if (!marketplace) return null;
  // A marketplace's phone page whose classes change with each build: the longest words
  // set as a title near the top. Its other titles are short ("商品详情", the shop's
  // name, "评价"); the product's name is the long one.
  var best = null;
  var titled = document.querySelectorAll("[class*='title' i], h1, h2, [role='heading']");
  for (var k = 0; k < titled.length && k < 400; k++) {
    var candidate = said(titled[k], 8, 160, 1400);
    if (candidate && (!best || candidate.length > best.length)) best = candidate;
  }
  return best;
}
// END laterwiseShownName

// BEGIN laterwiseShownVariant
// The variant chosen on the page, as the page shows it beside each choice: Amazon's
// "Style: Acai Mango", "Size: 0.7 Ounce". AmazonVariant reads its HTML the same way.
// Its values joined with " · ", or null.
function laterwiseShownVariant() {
  if (!/(^|\.)amazon\./.test(location.hostname)) return null;
  var values = [];
  var seen = {};
  function add(dimension, node) {
    if (!node || seen[dimension]) return;
    var text = (node.textContent || "").replace(/\s+/g, " ").trim();
    if (!text || text.length > 60 || /^(select|choose)/i.test(text)) return;
    seen[dimension] = true;
    values.push(text);
  }
  var inline = document.querySelectorAll("[id^='inline-twister-expanded-dimension-text-']");
  for (var i = 0; i < inline.length && i < 12; i++) {
    add(inline[i].id.replace("inline-twister-expanded-dimension-text-", ""), inline[i]);
  }
  var rows = document.querySelectorAll("[id^='variation_']");
  for (var j = 0; j < rows.length && j < 12; j++) {
    add(rows[j].id.replace("variation_", ""), rows[j].querySelector(".selection"));
  }
  return values.length ? values.join(" · ").slice(0, 120) : null;
}
// END laterwiseShownVariant

// BEGIN laterwiseShownImage
// The product's picture as its page shows it, for a page whose tags name none
// (Amazon's): Amazon's main picture in its largest size (its "data-a-dynamic-image"
// lists them), else the largest picture near the top. ShopPage.productImage reads it
// the same way. An absolute web address, or null.
//
// Amazon keeps its products' pictures under /images/I/ and its own logos and badges
// (Prime's, a deal's) under /images/G/: on an Amazon page only the first are the
// product's. Its main picture is looked for by name, most specific first, not by
// whichever matching element comes first on the page.
function laterwiseIsProductPicture(address) {
  if (!address) return false;
  if (!/(^|\.)amazon\.[a-z.]+$/.test(location.hostname)) return true;
  return /\/images\/I\//.test(address);
}
function laterwiseShownImage() {
  function absolute(source) {
    if (!source || /^data:/i.test(source)) return null;
    try {
      var address = new URL(source, location.href).href;
      return /^https?:/.test(address) && laterwiseIsProductPicture(address) ? address : null;
    } catch (error) { return null; }
  }
  var names = ["#landingImage", "#imgBlkFront", "#ebooksImgBlkFront", "#main-image", "#imgTagWrapperId img",
    "#main-image-container img[data-a-dynamic-image]", "#imageBlock img[data-a-dynamic-image]", "img[data-a-dynamic-image]"];
  for (var n = 0; n < names.length; n++) {
    var main = document.querySelector(names[n]);
    if (!main) continue;
    var largest = null;
    var largestArea = 0;
    try {
      var sizes = JSON.parse(main.getAttribute("data-a-dynamic-image") || "null") || {};
      for (var address in sizes) {
        var size = sizes[address];
        var area = size && size.length === 2 ? size[0] * size[1] : 0;
        if (area > largestArea && absolute(address)) {
          largestArea = area;
          largest = address;
        }
      }
    } catch (error) {}
    var found = absolute(main.getAttribute("data-old-hires")) || absolute(largest) || absolute(main.currentSrc || main.src);
    if (found) return found;
  }
  var best = null;
  var bestArea = 0;
  for (var i = 0; i < document.images.length && i < 400; i++) {
    var image = document.images[i];
    var box = image.getBoundingClientRect();
    if (box.top + window.scrollY > 1400 || box.width < 160 || box.height < 160) continue;
    var shape = box.width / box.height;
    if (shape > 2.2 || shape < 0.45) continue;
    var source = absolute(image.currentSrc || image.src);
    if (source && box.width * box.height > bestArea) {
      bestArea = box.width * box.height;
      best = source;
    }
  }
  return best;
}
// END laterwiseShownImage

// A site that changes pages without loading them (dev.to's articles) may leave the
// head as the page it loaded had it: its link, title tags and description are that
// page's. Known when the address has changed since the page loaded and the head's own
// address (og:url, or its canonical link) is still the one it loaded at.
function nextmarkHeadIsStale() {
  var entries = performance && performance.getEntriesByType ? performance.getEntriesByType("navigation") : [];
  if (!entries.length || !entries[0].name) return false;
  function page(address) {
    try {
      var link = new URL(address, document.URL);
      return link.host.replace(/^www\./, "") + link.pathname.replace(/\/$/, "") + link.search;
    } catch (error) {
      return null;
    }
  }
  var loaded = page(entries[0].name);
  if (!loaded || loaded === page(document.URL)) return false;
  var tags = [document.querySelector('meta[property="og:url"]'), document.querySelector('link[rel="canonical"]')];
  return tags.some(function (tag) {
    var address = tag && (tag.getAttribute("content") || tag.getAttribute("href"));
    return Boolean(address) && page(address) === loaded;
  });
}

// What the share sheet waits for: the page's link and title, its tags and structured
// data, at once; its shown name, picture and price, and its words, only while less than
// this much time has gone by. A page grown huge (an endless feed, a shop's page left open)
// takes seconds to search, and Safari doesn't wait for a script that long: the page
// would come without its results, and so without its link.
var NEXTMARK_BUDGET_MS = 800;

// The headline the page shows its readers: its article's top heading. A site may title
// the page otherwise for search engines (a Medium story's "SEO title"); Laterwise
// prefers the headline where the two name the same story (`PageHeadline`).
function nextmarkHeadline() {
  var heading = document.querySelector("article h1, main h1, [role='main'] h1") || document.querySelector("h1");
  if (!heading) return null;
  // Its text as written: reading it as shown would lay the whole page out first, which on
  // a big page (an arXiv paper's, all equations) takes longer than Safari waits.
  var text = (heading.textContent || "").replace(/\s+/g, " ").trim();
  return text.length >= 4 && text.length <= 300 ? text : null;
}

function nextmarkMeta(stale, inTime) {
  var meta = {};
  try {
    var headline = nextmarkHeadline();
    if (headline) meta["laterwise:headline"] = headline;
  } catch (error) {}
  // A head left from another page tells nothing of this one.
  (stale ? [] : NEXTMARK_META_KEYS).forEach(function (key) {
    var tag = document.querySelector('meta[property="' + key + '"], meta[name="' + key + '"]');
    var value = tag && tag.getAttribute("content");
    if (value) meta[key] = value.trim().slice(0, key === "citation_abstract" ? 4000 : 1000);
  });
  var authors = Array.prototype.map.call(stale ? [] : document.querySelectorAll('meta[name="citation_author"]'), function (tag) {
    return (tag.getAttribute("content") || "").trim();
  }).filter(function (name) { return name; });
  if (authors.length) meta["citation_authors"] = authors.slice(0, 60).join("; ").slice(0, 3000);
  var price = document.querySelector('[itemprop="price"]');
  if (price) {
    var amount = price.getAttribute("content") || price.textContent;
    if (amount) meta["itemprop:price"] = amount.trim().slice(0, 40);
  }
  var currency = document.querySelector('[itemprop="priceCurrency"]');
  if (currency) {
    var code = currency.getAttribute("content") || currency.textContent;
    if (code) meta["itemprop:priceCurrency"] = code.trim().slice(0, 10);
  }
  if (!inTime()) return meta;
  // A paper's page isn't a product's: its name, picture and price aren't looked for,
  // which lays the whole page out (slow on a big one, an arXiv paper's, all equations).
  // Not by "og:type": shops' product pages may call themselves articles.
  if (meta["citation_title"] || meta["citation_arxiv_id"] || /(^|\.)arxiv\.org$/i.test(location.hostname)) return meta;
  try {
    var name = laterwiseShownName();
    if (name) meta["laterwise:name"] = name;
  } catch (error) {}
  try {
    var variant = laterwiseShownVariant();
    if (variant) meta["laterwise:variant"] = variant;
  } catch (error) {}
  // No picture in its tags (Amazon's pages), or only the shop's own (a logo): the one it shows.
  if (meta["og:image"] && !laterwiseIsProductPicture(meta["og:image"])) delete meta["og:image"];
  if (!meta["og:image"] && inTime()) {
    try {
      var picture = laterwiseShownImage();
      if (picture) meta["laterwise:image"] = picture.slice(0, 1000);
    } catch (error) {}
  }
  if (!inTime()) return meta;
  try {
    var shown = laterwisePrice();
    if (shown) {
      meta["laterwise:price"] = shown.price.slice(0, 40);
      if (shown.currency) meta["laterwise:currency"] = shown.currency.slice(0, 10);
      meta["laterwise:priceSource"] = shown.source;
    }
  } catch (error) {}
  return meta;
}

// The page's words, its first few thousand characters: as shown (innerText) on a page of
// ordinary size, else its text as written, scripts and styles left out. Reading a page as
// shown lays it all out first, which on a big one (an arXiv paper's, all equations) takes
// longer than Safari waits.
function nextmarkExcerpt(inTime) {
  if (!document.body) return null;
  if (inTime() && document.getElementsByTagName("*").length < 5000) return document.body.innerText.slice(0, 4000);
  var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
    acceptNode: function (node) {
      var parent = node.parentElement;
      return parent && /^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE)$/.test(parent.tagName) ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT;
    }
  });
  var parts = [];
  var length = 0;
  for (var node = walker.nextNode(), n = 0; node && length < 4000 && n < 20000; node = walker.nextNode(), n++) {
    var words = node.nodeValue.replace(/\s+/g, " ").trim();
    if (!words) continue;
    parts.push(words);
    length += words.length + 1;
  }
  return parts.join("\n").slice(0, 4000);
}

// The page as shown, for its reading copy: its HTML without scripts, styles, frames or
// forms, each picture at the address it was shown from (a lazy-loaded one's real one).
// Only for a page of ordinary size, and nothing past about 1 MB: copying a huge page
// takes Safari longer than it waits for this script, and a large result may not reach
// the share sheet at all; either way the page would come without its link. The app
// fetches the page instead.
var NEXTMARK_MAX_HTML = 1000000;
var NEXTMARK_MAX_ELEMENTS = 15000;

function nextmarkPageHTML() {
  if (!document.body || !/^https?:/i.test(document.URL)) return null;
  if (document.getElementsByTagName("*").length > NEXTMARK_MAX_ELEMENTS) return null;
  // An arXiv paper's copy is made by Laterwise from arXiv itself (its equations kept).
  if (/(^|\.)arxiv\.org$/i.test(location.hostname)) return null;
  var shown = Array.prototype.map.call(document.images, function (image) { return image.currentSrc || ""; });
  function copy(withDrawings) {
    var root = document.documentElement.cloneNode(true);
    Array.prototype.forEach.call(root.querySelectorAll("img"), function (image, index) {
      if (shown[index] && !/^(data|blob):/i.test(shown[index])) image.setAttribute("src", shown[index]);
    });
    // A chart the page draws is kept as a picture.
    if (withDrawings) {
      try {
        laterwiseDrawnFigures(root);
      } catch (error) {
        if (laterwiseDrawnReport) laterwiseDrawnReport.error = String((error && error.message) || error).slice(0, 80);
      }
    }
    // A <noscript> stays: it may hold the picture a script shows in place of a placeholder.
    Array.prototype.forEach.call(
      root.querySelectorAll("script,style,template,iframe,object,embed,svg,canvas,video,audio,link,form,dialog"),
      function (element) { element.parentNode.removeChild(element); }
    );
    return "<!DOCTYPE html>" + root.outerHTML;
  }
  var html = copy(true);
  // Without its drawings, if they'd take the page past its size.
  if (html.length > NEXTMARK_MAX_HTML && html.indexOf("data-laterwise-drawing") >= 0) html = copy(false);
  return html.length <= NEXTMARK_MAX_HTML ? html : null;
}

// A figure the page draws itself (a chart as <svg> or <canvas>, which pageHTML drops):
// kept in the copy as a picture, with the colours and type the page gave it. Only one
// in a figure or a chart's frame, the size of a figure; a few, within a share of the
// page's size, and only while there's time.
var LATERWISE_DRAWN_MAX_BYTES = 700000;
var LATERWISE_DRAWN_MAX = 12;
var LATERWISE_DRAWN_MS = 250;
var LATERWISE_DRAWN_STYLES = ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-opacity", "stroke-dasharray",
  "opacity", "color", "font-family", "font-size", "font-weight", "font-style", "text-anchor", "dominant-baseline",
  "visibility", "display"];

function laterwiseDrawnFigures(root) {
  var started = Date.now();
  var report = { svg: 0, nested: 0, unframed: 0, control: 0, small: 0, large: 0, failed: 0, missing: 0, made: 0, error: "" };
  laterwiseDrawnReport = report;
  var live = document.querySelectorAll("svg,canvas");
  report.svg = live.length;
  var used = 0;
  for (var i = 0; i < live.length && report.made < LATERWISE_DRAWN_MAX; i++) {
    if (Date.now() - started > LATERWISE_DRAWN_MS) {
      report.error = report.error || "out of time";
      break;
    }
    var element = live[i];
    var found = laterwiseDrawableWhy(element);
    if (!found.box) {
      report[found.why] += 1;
      continue;
    }
    var box = found.box;
    // Its place in the copy, by where it is in the page: the copy was taken a moment ago.
    var path = laterwiseNodePath(element);
    var copy = path ? laterwiseNodeAt(root, path) : null;
    if (!copy || !copy.parentNode || copy.nodeName.toLowerCase() !== element.nodeName.toLowerCase()) {
      report.missing += 1;
      continue;
    }
    var address = null;
    try {
      address = element.tagName.toLowerCase() === "canvas" ? element.toDataURL("image/png")
        : laterwiseDrawingAddress(element, box);
    } catch (error) {
      report.error = report.error || String((error && error.message) || error).slice(0, 80);
      address = null;
    }
    if (!address) {
      report.failed += 1;
      continue;
    }
    if (used + address.length > LATERWISE_DRAWN_MAX_BYTES) {
      report.large += 1;
      continue;
    }
    used += address.length;
    report.made += 1;
    var picture = root.ownerDocument.createElement("img");
    picture.setAttribute("src", address);
    picture.setAttribute("width", String(Math.round(box.width)));
    picture.setAttribute("height", String(Math.round(box.height)));
    picture.setAttribute("alt", element.getAttribute("aria-label") || "");
    picture.setAttribute("data-laterwise-drawing", "");
    copy.parentNode.replaceChild(picture, copy);
  }
  report.ms = Date.now() - started;
  report.bytes = used;
}

// What the last copy of the page found of its drawn figures, for a development build's log.
var laterwiseDrawnReport = null;

function laterwiseDrawnSummary() {
  var r = laterwiseDrawnReport;
  if (!r) return "";
  var parts = ["svg " + r.svg];
  ["nested", "unframed", "control", "small", "missing", "failed", "large"].forEach(function (key) {
    if (r[key]) parts.push(key + " " + r[key]);
  });
  parts.push("made " + r.made + " (" + Math.round((r.bytes || 0) / 1024) + " KB, " + (r.ms || 0) + " ms)");
  if (r.error) parts.push(r.error);
  return "drawings: " + parts.join(", ");
}

// Where a node is under the document's root, as the index of each node on the way; null
// for one in a shadow tree or no longer in the page.
function laterwiseNodePath(node) {
  var path = [];
  var root = document.documentElement;
  while (node && node !== root) {
    var parent = node.parentNode;
    if (!parent || parent.nodeType !== 1) return null;
    path.push(Array.prototype.indexOf.call(parent.childNodes, node));
    node = parent;
  }
  return node === root ? path.reverse() : null;
}

function laterwiseNodeAt(root, path) {
  var node = root;
  for (var i = 0; node && i < path.length; i++) node = node.childNodes[path[i]];
  return node || null;
}

// A drawing that is a figure: in a figure or a chart's frame, not in a link or a
// control, the size of a figure on screen. Its box, else why not.
function laterwiseDrawableWhy(element) {
  if (element.parentElement && element.parentElement.closest("svg")) return { why: "nested" };
  if (!element.closest("figure,[class*='figure' i],[class*='chart' i],[class*='graph' i],[class*='plot' i]")) return { why: "unframed" };
  if (element.closest("a,button,nav,header,footer,aside,[role='button']")) return { why: "control" };
  var box = element.getBoundingClientRect();
  return box.width < 160 || box.height < 100 ? { why: "small" } : { box: box };
}

function laterwiseDrawable(element) {
  return laterwiseDrawableWhy(element).box || null;
}

// How many figures the page has drawn so far: a chart is often drawn only once it's
// scrolled to, after the page was saved.
function laterwiseDrawableCount() {
  var count = 0;
  var drawings = document.querySelectorAll("svg,canvas");
  for (var i = 0; i < drawings.length && count < LATERWISE_DRAWN_MAX; i++) {
    if (laterwiseDrawable(drawings[i])) count += 1;
  }
  return count;
}

function laterwiseDrawingAddress(svg, box) {
  var parts = svg.querySelectorAll("*");
  if (parts.length > 2500) return null;
  var drawing = svg.cloneNode(true);
  var copies = drawing.querySelectorAll("*");
  var styled = [[svg, drawing]];
  for (var i = 0; i < parts.length; i++) styled.push([parts[i], copies[i]]);
  styled.forEach(function (pair) {
    var computed = window.getComputedStyle(pair[0]);
    var style = LATERWISE_DRAWN_STYLES.map(function (name) {
      var value = computed.getPropertyValue(name);
      return value ? name + ":" + value : "";
    }).filter(Boolean).join(";");
    if (style) pair[1].setAttribute("style", style);
  });
  drawing.setAttribute("xmlns", "http://www.w3.org/2000/svg");
  drawing.setAttribute("width", String(Math.round(box.width)));
  drawing.setAttribute("height", String(Math.round(box.height)));
  if (!drawing.getAttribute("viewBox")) drawing.setAttribute("viewBox", "0 0 " + Math.round(box.width) + " " + Math.round(box.height));
  drawing.removeAttribute("class");
  Array.prototype.forEach.call(drawing.querySelectorAll("script,foreignObject,image,use"), function (part) {
    if (part.tagName.toLowerCase() !== "use" || !/^#/.test(part.getAttribute("href") || part.getAttribute("xlink:href") || "#")) {
      part.parentNode.removeChild(part);
    }
  });
  return "data:image/svg+xml;charset=utf-8," + encodeURIComponent(new XMLSerializer().serializeToString(drawing));
}


function nextmarkCapturePage() {
  var started = Date.now();
  function inTime() {
    return Date.now() - started < NEXTMARK_BUDGET_MS;
  }
  var selection = window.getSelection();
  var exact = laterwiseSelectionText(selection);
  // A long selection is cut at a word; the text after the cut isn't its suffix.
  var truncated = exact.length > NEXTMARK_MAX_EXACT;
  if (truncated) exact = exact.slice(0, NEXTMARK_MAX_EXACT).replace(/\s+\S*$/, "");
  var stale = false;
  try {
    stale = nextmarkHeadIsStale();
  } catch (error) {}
  var canonical = stale ? null : document.querySelector('link[rel="canonical"]');
  // The page's own structured data: in its body, where the head is another page's.
  var scripts = (stale ? document.body || document.createElement("div") : document)
    .querySelectorAll('script[type="application/ld+json"]');
  var result = {
    url: document.URL,
    title: document.title,
    lang: document.documentElement.lang || null,
    canonical: canonical ? canonical.href : null,
    excerpt: null,
    jsonLD: Array.prototype.slice
      .call(scripts, 0, 5)
      .map(function (script) { return script.textContent.slice(0, 20000); }),
    meta: nextmarkMeta(stale, inTime)
  };
  try {
    result.excerpt = nextmarkExcerpt(inTime);
  } catch (error) {}
  // Its HTML last, and only with most of the time still to spare: the link, title and
  // tags above are what the share sheet can't do without.
  // What became of it, for the share sheet's diagnostics (its size, or why it wasn't sent,
  // and what was found of the page's drawn figures).
  var pageNote;
  var copyFrom = Date.now() - started;
  if (copyFrom < NEXTMARK_BUDGET_MS * 0.4) {
    try {
      laterwiseDrawnReport = null;
      var html = nextmarkPageHTML();
      var took = Date.now() - started - copyFrom;
      // Copying it took too long: not sent, so that the rest arrives at once.
      if (html && Date.now() - started < NEXTMARK_BUDGET_MS * 1.25) {
        result.html = html;
        pageNote = "html " + Math.round(html.length / 1024) + " KB in " + took + " ms";
      } else {
        pageNote = html ? "no html: copy took " + took + " ms" : "no html: page not copied";
      }
    } catch (error) {
      pageNote = "no html: " + String((error && error.message) || error).slice(0, 80);
    }
  } else {
    pageNote = "no html: " + copyFrom + " ms gone before the copy";
  }
  var drawn = laterwiseDrawnSummary();
  result["laterwise:page"] = drawn ? pageNote + "; " + drawn : pageNote;
  if (exact) {
    result.selection = {
      exact: exact,
      prefix: nextmarkTextAround(selection, true),
      suffix: truncated ? null : nextmarkTextAround(selection, false)
    };
  }
  return result;
}

var ExtensionPreprocessingJS = new NextmarkPageCapture();
