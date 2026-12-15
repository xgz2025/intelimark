//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Answers capture requests from background.js with the same keys as
// Share/Shared/PageCapture.js, so `PageCapture(dictionary:)` parses both.
// Next (PRD C7): a "Mark" button on selection and re-rendering saved highlights.
// The price the page shows: kept the same as Extensions/Shared/ProductPrice.js.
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

(() => {
  // Run once in a page: the toolbar button runs this script again in a page whose copy
  // didn't answer in time, and a second copy would draw a second bar and save twice.
  if (window.__laterwiseContentRunning) return;
  window.__laterwiseContentRunning = true;

  // Open Graph and product tags, and a price shown with schema.org microdata: what a
  // shop page says about the product as the person saw it. Same keys as PageCapture.js.
  const metaKeys = [
    "og:title", "og:description", "og:image", "og:site_name", "og:type", "description", "twitter:description",
    "product:price:amount", "product:price:currency", "og:price:amount", "og:price:currency",
    "product:brand", "product:availability",
    // A paper's or a story's (ArticleTags.swift): its authors are joined in "citation_authors".
    "citation_title", "citation_journal_title", "citation_conference_title", "citation_publication_date",
    "citation_date", "citation_online_date", "citation_doi", "citation_abstract", "citation_arxiv_id",
    "citation_publisher", "dc.title", "dc.creator", "dc.date", "prism.publicationname", "article:published_time", "og:article:author", "author"
  ];

  // A site that changes pages without loading them (dev.to's articles) may leave its
  // head as the first page had it, in whole or in part: it may give the new page its
  // title and description but keep the first article's canonical link, which would put
  // this page's words on that one. So each tag is told on its own: once the address has
  // changed, a tag still as it was when the page loaded is the first page's, and tells
  // nothing of this one.
  function metaValue(key) {
    const tag = document.querySelector(`meta[property="${key}"], meta[name="${key}"]`);
    return ((tag && tag.getAttribute("content")) || "").trim();
  }
  function canonicalHref() {
    const link = document.querySelector('link[rel="canonical"]');
    return (link && link.href) || "";
  }
  function authorNames() {
    return Array.from(document.querySelectorAll('meta[name="citation_author"]'))
      .map((tag) => (tag.getAttribute("content") || "").trim())
      .filter((name) => name);
  }
  function structuredData() {
    return Array.from(document.querySelectorAll('script[type="application/ld+json"]'), (script) => script.textContent || "");
  }
  const firstPage = (() => {
    const meta = {};
    for (const key of metaKeys) meta[key] = metaValue(key);
    return {
      url: document.URL.split("#")[0],
      title: document.title,
      canonical: canonicalHref(),
      meta: meta,
      authors: authorNames().join("; "),
      jsonLD: structuredData()
    };
  })();
  function hasMoved() {
    return document.URL.split("#")[0] !== firstPage.url;
  }
  // Tags every page of a site shares (its name, its kind) aren't left from another page.
  const siteWide = new Set(["og:site_name", "og:type"]);
  function isLeftOver(key, value) {
    return value !== "" && !siteWide.has(key) && hasMoved() && firstPage.meta[key] === value;
  }
  // The page's address without its query or fragment.
  function pathOf(address) {
    try {
      const url = new URL(address, document.URL);
      return url.host.toLowerCase().replace(/^www\./, "") + url.pathname.replace(/\/+$/, "");
    } catch (error) {
      return "";
    }
  }
  // Its canonical link, unless it's the first page's still naming another page: the same
  // article at another address (its comments' page, a "?page=2") keeps its own.
  function ownCanonical() {
    const href = canonicalHref();
    if (!href) return null;
    if (hasMoved() && href === firstPage.canonical && pathOf(href) !== pathOf(document.URL)) return null;
    return href;
  }

  // The headline the page shows its readers: its article's top heading. A site may title
  // the page otherwise for search engines (a Medium story's "SEO title"); Laterwise
  // prefers the headline where the two name the same story (`PageHeadline`).
  function shownHeadline() {
    const heading = document.querySelector("article h1, main h1, [role='main'] h1") || document.querySelector("h1");
    if (!heading) return null;
    // Its text as written: as shown would lay the whole page out first.
    const text = (heading.textContent || "").replace(/\s+/g, " ").trim();
    return text.length >= 4 && text.length <= 300 ? text : null;
  }

  // A paper's page (citation tags, arXiv's) isn't a product's: its name, picture and price
  // aren't looked for, which lays the whole page out (slow on a big one, all equations).
  function isPaperPage(meta) {
    return Boolean(meta["citation_title"] || meta["citation_arxiv_id"]) || /(^|\.)arxiv\.org$/i.test(location.hostname);
  }

  // The page's words, its first few thousand characters: as shown on a page of ordinary
  // size, else as written, scripts and styles left out, never more than a moment's work.
  function pageExcerpt() {
    if (!document.body) return null;
    if (document.getElementsByTagName("*").length < 5000) return document.body.innerText.slice(0, 4000);
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
      acceptNode: (node) => node.parentElement && /^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE)$/.test(node.parentElement.tagName)
        ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT
    });
    const parts = [];
    let length = 0;
    for (let node = walker.nextNode(), n = 0; node && length < 4000 && n < 20000; node = walker.nextNode(), n++) {
      const words = node.nodeValue.replace(/\s+/g, " ").trim();
      if (!words) continue;
      parts.push(words);
      length += words.length + 1;
    }
    return parts.join("\n").slice(0, 4000);
  }

  function pageMeta() {
    const meta = {};
    // A tag left from another page tells nothing of this one.
    for (const key of metaKeys) {
      const value = metaValue(key);
      if (value && !isLeftOver(key, value)) meta[key] = value.slice(0, key === "citation_abstract" ? 4000 : 1000);
    }
    try {
      const headline = shownHeadline();
      if (headline) meta["laterwise:headline"] = headline;
    } catch (error) {}
    let authors = authorNames();
    if (hasMoved() && authors.length && authors.join("; ") === firstPage.authors) authors = [];
    if (authors.length) meta["citation_authors"] = authors.slice(0, 60).join("; ").slice(0, 3000);
    const price = document.querySelector('[itemprop="price"]');
    const amount = price && (price.getAttribute("content") || price.textContent);
    if (amount) meta["itemprop:price"] = amount.trim().slice(0, 40);
    const currency = document.querySelector('[itemprop="priceCurrency"]');
    const code = currency && (currency.getAttribute("content") || currency.textContent);
    if (code) meta["itemprop:priceCurrency"] = code.trim().slice(0, 10);
    if (isPaperPage(meta)) return meta;
    try {
      const name = laterwiseShownName();
      if (name) meta["laterwise:name"] = name;
    } catch (error) {}
    try {
      const variant = laterwiseShownVariant();
      if (variant) meta["laterwise:variant"] = variant;
    } catch (error) {}
    // No picture in its tags (Amazon's pages), or only the shop's own (a logo): the one it shows.
    if (meta["og:image"] && !laterwiseIsProductPicture(meta["og:image"])) delete meta["og:image"];
    if (!meta["og:image"]) {
      try {
        const picture = laterwiseShownImage();
        if (picture) meta["laterwise:image"] = picture.slice(0, 1000);
      } catch (error) {}
    }
    try {
      const shown = laterwisePrice();
      if (shown) {
        meta["laterwise:price"] = shown.price.slice(0, 40);
        if (shown.currency) meta["laterwise:currency"] = shown.currency.slice(0, 10);
        meta["laterwise:priceSource"] = shown.source;
      }
    } catch (error) {}
    return meta;
  }

  // The page as shown, for its reading copy: its HTML without scripts, styles, frames or
  // forms, each picture at the address it was shown from (a lazy-loaded one's real one).
  // A <noscript> stays: some sites keep there the picture a script shows in place of a
  // placeholder, and Laterwise takes the picture from it when it's not yet shown.
  // Nothing past about 1 MB, nor from a page too big to copy in a moment, nor an arXiv
  // paper's (Laterwise makes its copy from arXiv, equations kept): the app fetches the
  // page instead.
  // A chart the page draws is kept as a picture (laterwiseDrawnFigures); without them if
  // they'd take the page past its size.
  function pageHTML() {
    if (!document.body || !/^https?:/i.test(document.URL)) return null;
    if (document.getElementsByTagName("*").length > 15000 || /(^|\.)arxiv\.org$/i.test(location.hostname)) return null;
    const shown = Array.from(document.images, (image) => image.currentSrc || "");
    const copy = (withDrawings) => {
      const root = document.documentElement.cloneNode(true);
      root.querySelectorAll("img").forEach((image, index) => {
        if (shown[index] && !/^(data|blob):/i.test(shown[index])) image.setAttribute("src", shown[index]);
      });
      if (withDrawings) {
        try {
          laterwiseDrawnFigures(root);
        } catch (error) {
          if (laterwiseDrawnReport) laterwiseDrawnReport.error = String((error && error.message) || error).slice(0, 80);
        }
      }
      root.querySelectorAll("script,style,template,iframe,object,embed,svg,canvas,video,audio,link,form,dialog")
        .forEach((element) => element.remove());
      return "<!DOCTYPE html>" + root.outerHTML;
    };
    laterwiseDrawnReport = null;
    let html = copy(true);
    if (html.length > 1000000 && html.includes("data-laterwise-drawing")) {
      html = copy(false);
      if (laterwiseDrawnReport) laterwiseDrawnReport.error = "page over 1 MB, sent without them";
    }
    return html.length <= 1000000 ? html : null;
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

  function capturePage(withHTML) {
    const selection = window.getSelection();
    let exact = laterwiseSelectionText(selection);
    // A long selection is cut at a word; the text after the cut isn't its suffix.
    const truncated = exact.length > maxExact;
    if (truncated) exact = exact.slice(0, maxExact).replace(/\s+\S*$/, "");
    const moved = hasMoved();
    // The page's own structured data: not what the first page left behind.
    const scripts = structuredData().filter((text) => !(moved && firstPage.jsonLD.includes(text)));
    const result = {
      url: document.URL,
      // A title still the first page's isn't this one's: Laterwise reads the page instead.
      title: moved && document.title === firstPage.title ? null : document.title,
      lang: document.documentElement.lang || null,
      canonical: ownCanonical(),
      excerpt: pageExcerpt(),
      jsonLD: scripts.slice(0, 5).map((text) => text.slice(0, 20000)),
      meta: pageMeta()
    };
    if (exact) {
      result.selection = {
        exact: exact,
        prefix: textAround(selection, true),
        suffix: truncated ? null : textAround(selection, false)
      };
    }
    if (withHTML) {
      try {
        result.html = pageHTML();
        // What became of the page's drawn figures, for a development build's log.
        const drawn = laterwiseDrawnSummary();
        if (drawn) result.drawnReport = drawn;
      } catch (error) {}
    }
    return result;
  }

  // The note's words in the person's language; the app is named as it is there.
  const notes = {
    en: ["Saved to Laterwise", "Couldn't save to Laterwise"],
    zh: ["已保存到“留一手”", "无法保存到“留一手”"],
    ja: ["「あとで使う」に保存しました", "「あとで使う」に保存できませんでした"],
    de: ["In Laterwise gesichert", "Konnte nicht in Laterwise sichern"],
    fr: ["Enregistré dans Laterwise", "Impossible d’enregistrer dans Laterwise"],
    es: ["Guardado en Laterwise", "No se pudo guardar en Laterwise"]
  };

  // A brief note in the corner of the page: saved, or not.
  function showResult(ok) {
    const words = notes[(navigator.language || "en").slice(0, 2).toLowerCase()] || notes.en;
    const note = document.createElement("div");
    note.textContent = ok ? words[0] : words[1];
    note.setAttribute("role", "status");
    note.style.cssText = "position:fixed;z-index:2147483647;right:16px;bottom:16px;padding:10px 14px;" +
      "border-radius:10px;font:600 13px -apple-system,system-ui,sans-serif;color:#fff;" +
      "background:" + (ok ? "rgba(30,30,30,.88)" : "rgba(190,40,40,.92)") + ";box-shadow:0 4px 16px rgba(0,0,0,.25)";
    (document.body || document.documentElement).appendChild(note);
    setTimeout(() => note.remove(), 2200);
  }

  // A page opened at a highlight (a link with a text fragment, as Open at Highlight
  // opens it): Safari may select the words itself. That's not the person's selection, so
  // until they touch the page, click or type, nothing selected is noted or offered the
  // bar. (Scripts don't see a link's text fragment, so it's known by this.)
  let hasTouchedPage = false;
  for (const kind of ["pointerdown", "keydown", "touchstart"]) {
    document.addEventListener(kind, () => {
      hasTouchedPage = true;
    }, { capture: true, passive: true });
  }
  function isPersonsSelection() {
    return hasTouchedPage;
  }

  // Safari on iPhone and iPad shares selected text ("Share…" in its menu) without the
  // page's link. The selection, once it settles, is noted with its page for the share
  // sheet to find; never in a private window.
  let noted = "";
  let settle = null;
  function noteSelection() {
    // Only on the page on screen: one Safari keeps a moment as the tab moves on isn't it.
    if (!isPersonsSelection() || document.visibilityState !== "visible") return;
    const selection = window.getSelection();
    let exact = laterwiseSelectionText(selection);
    if (!exact) {
      // Deselected: the page shared now (the Mac's Share button) isn't given these words.
      if (noted) browser.runtime.sendMessage({ type: "selection", url: document.URL, cleared: true }).catch(() => {});
      noted = "";
      return;
    }
    if (exact === noted) return;
    noted = exact;
    const truncated = exact.length > maxExact;
    if (truncated) exact = exact.slice(0, maxExact).replace(/\s+\S*$/, "");
    const message = {
      type: "selection",
      url: document.URL,
      title: document.title,
      selection: {
        exact: exact,
        prefix: textAround(selection, true),
        suffix: truncated ? null : textAround(selection, false)
      }
    };
    // Not kept (the extension still starting): sent once more, if still selected.
    browser.runtime.sendMessage(message).then((reply) => {
      if (reply && reply.ok === false && !reply.wrongPage) {
        setTimeout(() => {
          if (noted !== message.selection.exact && !(truncated && noted.startsWith(message.selection.exact))) return;
          if (document.URL !== message.url || document.visibilityState !== "visible") return;
          browser.runtime.sendMessage(message).catch(() => {});
        }, 2000);
      }
    }).catch(() => {});
  }
  if (!(browser.extension && browser.extension.inIncognitoContext)) {
    document.addEventListener("selectionchange", () => {
      clearTimeout(settle);
      settle = setTimeout(() => {
        try {
          noteSelection();
        } catch (error) {}
        try {
          updateMarkBar();
        } catch (error) {}
        // Not known yet whether the bar shows here (or the page moved on): asked now.
        try {
          if (!marksOnPage || marksAnsweredFor !== document.URL.split("#")[0]) askForMarks();
        } catch (error) {}
      }, 400);
    });
  }

  // Safari on iPad may share a page as its words alone, with no link (its share script
  // ran in another page, or not in time on a big shop's page). The page on screen is
  // noted, its link, title and description, for the share sheet to find: the top page
  // only, as it's shown or shown again; the latest only; never in a private window.
  // `loaded`: the page has just loaded, so nothing selected on it before still is.
  let pageNotedAt = 0;

  // What the page shows that only it can tell, for a share Safari sends without its page
  // script's results (a busy page, still loading or running its own scripts): its headline,
  // and a product's shown variant, picture and price. Looked for on a product's page alone
  // (it lays the page out), once a minute at most for the same address; a product's whose
  // price isn't shown yet (still loading) again when it's next noted.
  let detailsNoted = { url: null, until: 0, details: {} };
  function shownDetails(name) {
    if (detailsNoted.url === document.URL && Date.now() < detailsNoted.until) return detailsNoted.details;
    const details = {};
    let product = false;
    const headline = shownHeadline();
    if (headline) details["laterwise:headline"] = headline;
    if (name) details["laterwise:name"] = name;
    if (looksLikeProduct()) {
      product = true;
      try {
        const variant = laterwiseShownVariant();
        if (variant) details["laterwise:variant"] = variant;
      } catch (error) {}
      const tagged = metaValue("og:image");
      if (!tagged || !laterwiseIsProductPicture(tagged)) {
        try {
          const picture = laterwiseShownImage();
          if (picture) details["laterwise:image"] = picture.slice(0, 1000);
        } catch (error) {}
      }
      try {
        const shown = laterwisePrice();
        if (shown) {
          details["laterwise:price"] = shown.price.slice(0, 40);
          if (shown.currency) details["laterwise:currency"] = shown.currency.slice(0, 10);
          details["laterwise:priceSource"] = shown.source;
        }
      } catch (error) {}
    }
    const settled = !product || details["laterwise:price"];
    detailsNoted = { url: document.URL, until: Date.now() + (settled ? 60000 : 2000), details: details };
    return details;
  }

  // A product's page, by what's quick to read: its tags, its structured data, or a shop
  // whose pages say neither. Never a paper's.
  function looksLikeProduct() {
    if (/(^|\.)arxiv\.org$/i.test(location.hostname) || metaValue("citation_title")) return false;
    if ((metaValue("og:type") || "").toLowerCase().includes("product")) return true;
    if (metaValue("product:price:amount") || metaValue("og:price:amount")) return true;
    if (document.querySelector('[itemprop="price"], [itemtype*="schema.org/Product"]')) return true;
    for (const script of document.querySelectorAll('script[type="application/ld+json"]')) {
      if (/"@type"\s*:\s*\[?\s*"Product(Group)?"/.test(script.textContent.slice(0, 50000))) return true;
    }
    return /(^|\.)(taobao|tmall|jd|yangkeduo|pinduoduo)\.com$|(^|\.)amazon\./.test(location.hostname);
  }

  function notePage(loaded) {
    if (window.top !== window || !/^https?:/i.test(document.URL)) return true;
    // A PDF Safari shows: the background script notes its tab, as for every tab.
    if (document.contentType === "application/pdf") return true;
    if (document.visibilityState !== "visible") {
      if (loaded) browser.runtime.sendMessage({ type: "selection", url: document.URL, cleared: true }).catch(() => {});
      return true;
    }
    const description = ["og:description", "description"].map((key) => [key, metaValue(key)])
      .filter(([key, value]) => value && !isLeftOver(key, value)).map(([, value]) => value)[0] || "";
    let name = null;
    try {
      name = laterwiseShownName();
    } catch (error) {}
    pageNotedAt = Date.now();
    let details = {};
    try {
      details = shownDetails(name);
    } catch (error) {}
    const message = {
      type: "page",
      url: document.URL,
      title: document.title,
      description: description.slice(0, 500),
      name: name || "",
      details: details,
      loaded: Boolean(loaded)
    };
    sendPageNote(message, 0);
    return Boolean(name);
  }

  // The share sheet finds the page by this note when Safari shares it without its link,
  // so a note Laterwise didn't keep (the extension still starting, on a new tab or the
  // first page after it's installed) is sent again, a few times, while the page is shown.
  function sendPageNote(message, attempt) {
    browser.runtime.sendMessage(message).then((reply) => {
      if (reply && reply.ok === true) return;
      retryPageNote(message, attempt, reply && reply.wrongPage);
    }).catch(() => retryPageNote(message, attempt, false));
  }

  function retryPageNote(message, attempt, wrongPage) {
    // Not the page Safari shows (a script left from the page before): never again.
    if (wrongPage || attempt >= 3) {
      pageNotedAt = 0;
      return;
    }
    setTimeout(() => {
      if (document.URL !== message.url || document.visibilityState !== "visible") return;
      // Its title as it is now (a page may set it a moment after it loads).
      sendPageNote(Object.assign({}, message, { title: document.title }), attempt + 1);
    }, 1500 * (attempt + 1));
  }
  if (!(browser.extension && browser.extension.inIncognitoContext)) {
    // Run on a page open before (the extension was updated or allowed since, and its
    // button ran it now): what's selected there still is, and is noted.
    let selectedNow = false;
    try {
      const selection = window.getSelection();
      selectedNow = Boolean(selection && selection.toString().trim());
      if (selectedNow) noteSelection();
    } catch (error) {}
    try {
      // A shop's page may draw its product's name a moment after it loads: noted again then.
      if (!notePage(!selectedNow) && /(^|\.)(taobao|tmall|jd|yangkeduo|pinduoduo)\.com$|(^|\.)amazon\./.test(location.hostname)) {
        setTimeout(() => {
          try {
            notePage();
          } catch (error) {}
        }, 2500);
      }
    } catch (error) {}
    document.addEventListener("visibilitychange", () => {
      try {
        notePage();
      } catch (error) {}
    });
    // A page that changes its address without loading (a shop's, a feed's), or comes back
    // from the back-forward cache, is noted again: the share sheet then finds the page on
    // screen, not the one before it.
    // And when it's used (touched, scrolled, typed in), at most every 20 seconds: Safari
    // on iPhone may not say a tab is shown again, and it sometimes shares a page without
    // running its share script, so without its link; the share sheet then finds this
    // note, which is the page just used.
    if (window.top === window) {
      for (const kind of ["touchstart", "pointerdown", "keydown", "scroll"]) {
        document.addEventListener(kind, () => {
          if (document.visibilityState !== "visible" || Date.now() - pageNotedAt < 20000) return;
          try {
            notePage();
          } catch (error) {}
        }, { capture: true, passive: true });
      }
    }
    // Its title too, which such a page sets a moment after its address (and only then: a
    // title that keeps changing, a chat's unread count or a clock, isn't noted each time).
    if (window.top === window) {
      let notedURL = document.URL;
      let notedTitle = document.title;
      let movedAt = Date.now();
      window.addEventListener("pageshow", (event) => {
        if (!event.persisted) return;
        notedURL = document.URL;
        notedTitle = document.title;
        movedAt = Date.now();
        try {
          notePage();
        } catch (error) {}
      });
      setInterval(() => {
        if (document.visibilityState !== "visible") return;
        const moved = document.URL !== notedURL;
        const retitled = document.title !== notedTitle && Date.now() - movedAt < 5000;
        if (!moved && !retitled) return;
        if (moved) movedAt = Date.now();
        notedURL = document.URL;
        notedTitle = document.title;
        try {
          notePage(moved);
        } catch (error) {}
        // Another page's highlights, and the bar, for the page now on screen.
        if (moved) {
          try {
            askForMarks();
          } catch (error) {}
        }
      }, 1000);
    }
  }

  // On the page (Pro; Docs/highlights.md): the highlights saved on it drawn again, each
  // in its colour, and a bar of colours under a selection that saves it as a highlight
  // in the one chosen. Never in a private window; never on Free.
  const colorNames = {
    en: { yellow: "Highlight in yellow", green: "Highlight in green", blue: "Highlight in blue", pink: "Highlight in pink", purple: "Highlight in purple" },
    zh: { yellow: "黄色高亮", green: "绿色高亮", blue: "蓝色高亮", pink: "粉色高亮", purple: "紫色高亮" },
    ja: { yellow: "イエローでハイライト", green: "グリーンでハイライト", blue: "ブルーでハイライト", pink: "ピンクでハイライト", purple: "パープルでハイライト" },
    de: { yellow: "Gelb markieren", green: "Grün markieren", blue: "Blau markieren", pink: "Rosa markieren", purple: "Lila markieren" },
    fr: { yellow: "Surligner en jaune", green: "Surligner en vert", blue: "Surligner en bleu", pink: "Surligner en rose", purple: "Surligner en violet" },
    es: { yellow: "Resaltar en amarillo", green: "Resaltar en verde", blue: "Resaltar en azul", pink: "Resaltar en rosa", purple: "Resaltar en morado" }
  };
  let marksOnPage = false;
  // The bar of colours under a selection: a setting in Laterwise, on by default.
  let colorBar = false;



  // Safari marks the words a link's text fragment names in its own yellow: over a
  // highlight drawn in its colour, that colour would look yellow. Once Laterwise has drawn
  // the page's highlights, Safari's mark is cleared (and the selection it made, if any).
  function hideFragmentHighlight() {
    if (!document.querySelector("mark[data-laterwise-highlight]")) return;
    if (!document.querySelector("style[data-laterwise-ui]")) {
      const style = document.createElement("style");
      style.setAttribute("data-laterwise-ui", "");
      style.textContent = "::target-text { background-color: transparent !important; color: inherit !important; }";
      (document.head || document.documentElement).appendChild(style);
    }
    if (!hasTouchedPage) {
      const selection = window.getSelection();
      if (selection && selection.rangeCount) selection.removeAllRanges();
    }
  }


  // The bar of colours, in a shadow root so the page's styles don't reach it.
  let markBar = null;
  let markShown = false;
  // The selection the bar is for, as it was when the bar was shown.
  let markQuote = null;
  function makeMarkBar() {
    const host = document.createElement("div");
    host.setAttribute("data-laterwise-ui", "");
    host.style.cssText = "position:absolute;z-index:2147483647;top:0;left:0;display:none;";
    const root = host.attachShadow({ mode: "open" });
    const bar = document.createElement("div");
    bar.style.cssText = "display:flex;gap:6px;padding:6px 8px;border-radius:999px;background:rgba(30,30,30,.9);" +
      "box-shadow:0 4px 16px rgba(0,0,0,.25);-webkit-user-select:none;user-select:none;";
    const names = colorNames[(navigator.language || "en").slice(0, 2).toLowerCase()] || colorNames.en;
    for (const color of Object.keys(highlightColors)) {
      const dot = document.createElement("button");
      dot.type = "button";
      dot.title = names[color];
      dot.setAttribute("aria-label", names[color]);
      dot.style.cssText = "width:22px;height:22px;border-radius:50%;border:2px solid rgba(255,255,255,.85);padding:0;margin:0;" +
        "cursor:pointer;background:" + highlightColors[color].replace(/[\d.]+\)$/, "1)") + ";";
      // Pressed, the selection stays (a press elsewhere would end it); saved only on a
      // whole click or tap, not on a press that slides off.
      dot.addEventListener("pointerdown", (event) => {
        event.preventDefault();
        event.stopPropagation();
      });
      dot.addEventListener("click", (event) => {
        event.preventDefault();
        event.stopPropagation();
        markSelection(color);
      });
      bar.appendChild(dot);
    }
    root.appendChild(bar);
    (document.body || document.documentElement).appendChild(host);
    return host;
  }

  function hideMarkBar() {
    if (markBar) markBar.style.display = "none";
    markShown = false;
    markQuote = null;
  }

  function updateMarkBar() {
    if (!marksOnPage || !colorBar || !isPersonsSelection()) return hideMarkBar();
    const selection = window.getSelection();
    const exact = laterwiseSelectionText(selection);
    if (!exact || exact.length < 2 || !selection.rangeCount) return hideMarkBar();
    const range = selection.getRangeAt(0);
    const container = range.commonAncestorContainer.nodeType === Node.ELEMENT_NODE
      ? range.commonAncestorContainer : range.commonAncestorContainer.parentElement;
    // Not in a field being typed in, nor on the bar itself.
    if (!container || container.closest("input, textarea, [contenteditable=''], [contenteditable='true'], [data-laterwise-ui]")) {
      return hideMarkBar();
    }
    const rect = range.getBoundingClientRect();
    if (!rect.width && !rect.height) return hideMarkBar();
    let quote = exact;
    const truncated = quote.length > maxExact;
    if (truncated) quote = quote.slice(0, maxExact).replace(/\s+\S*$/, "");
    markQuote = { exact: quote, prefix: textAround(selection, true), suffix: truncated ? null : textAround(selection, false) };
    markBar = markBar || makeMarkBar();
    markShown = true;
    markBar.style.display = "block";
    const width = 160;
    const left = Math.min(Math.max(rect.left + rect.width / 2 - width / 2, 8), document.documentElement.clientWidth - width - 8);
    markBar.style.left = left + window.scrollX + "px";
    markBar.style.top = rect.bottom + window.scrollY + 10 + "px";
  }

  // Saves the selection as a highlight in this colour, drawn on the page at once.
  function markSelection(color) {
    if (!markShown || !markQuote) return;
    const quote = markQuote;
    let page;
    // The page as shown goes with the first highlight saved from it, so that an article
    // saved without its copy gets one; not again with each highlight after it, which would
    // send the whole page each time. Again once the page has drawn more figures than the
    // copy sent held (charts drawn as they're scrolled to, after the page was saved).
    const url = document.URL.split("#")[0];
    let drawings = 0;
    try {
      drawings = laterwiseDrawableCount();
    } catch (error) {}
    const withCopy = copySentFor !== url || drawings > copyDrawingsSent;
    try {
      page = capturePage(withCopy);
    } catch (error) {
      page = { url: document.URL, title: document.title };
    }
    // The words the bar was shown for, even if a tap ended the selection meanwhile.
    page.selection = quote;
    // Never no word back: a message the extension doesn't answer in time says it couldn't
    // be saved (marking again saves it), as one it refuses does.
    let answered = false;
    const late = setTimeout(() => {
      if (!answered) showResult(false);
    }, 25000);
    if (withCopy && page.html) {
      copyPendingFor = url;
      copyPendingAt = Date.now();
      copyDrawingsPending = drawings;
    }
    browser.runtime.sendMessage({ type: "mark", color: color, page: page }).then(() => {
      answered = true;
      clearTimeout(late);
    }, () => {
      answered = true;
      clearTimeout(late);
      showResult(false);
    });
    hideMarkBar();
    const marked = { id: "new-" + Date.now(), exact: quote.exact, prefix: quote.prefix, suffix: quote.suffix, color: color };
    lastMarked = marked;
    try {
      drawHighlights([marked]);
      hideFragmentHighlight();
    } catch (error) {}
    const selection = window.getSelection();
    if (selection) selection.removeAllRanges();
  }

  // When Laterwise was last asked, the page it last answered for, and when it said this
  // isn't Pro (`askForMarks`).
  let marksAskedAt = 0;
  let marksAnsweredFor = null;
  let notProAt = 0;
  let lastMarked = null;
  let askAgainTimer = null;
  // The page whose copy went with a highlight Laterwise saved, and the one sent with the
  // highlight being saved now.
  let copySentFor = null;
  // How many drawn figures the page had when its copy was sent.
  let copyDrawingsSent = 0;
  let copyDrawingsPending = 0;
  let copyPendingFor = null;
  let copyPendingAt = 0;

  // How many figures the page has drawn; 0 where that can't be told.
  function drawnCount() {
    try {
      return laterwiseDrawableCount();
    } catch (error) {
      return 0;
    }
  }

  // A page saved with its copy that has drawn more figures since (charts a page draws
  // as they're scrolled to, after it was saved): its copy sent again once scrolling
  // stops, so that the Reader has them. Only the copy: Laterwise adds nothing for it and
  // brings nothing back, and lets it go for a page that isn't saved. A few times a page.
  let copyUpdateTimer = null;
  let copyUpdating = false;
  let copyUpdatesLeft = 6;

  function scheduleCopyUpdate() {
    if (!copySentFor || copyUpdating || copyUpdatesLeft <= 0) return;
    clearTimeout(copyUpdateTimer);
    copyUpdateTimer = setTimeout(updateCopy, 2000);
  }

  function updateCopy() {
    const url = document.URL.split("#")[0];
    if (copySentFor !== url || copyUpdating || copyUpdatesLeft <= 0) return;
    // A save on its way carries the page already.
    if (copyPendingFor && Date.now() - copyPendingAt < 30000) return;
    const drawings = drawnCount();
    if (drawings <= copyDrawingsSent) return;
    let page;
    try {
      page = capturePage(true);
    } catch (error) {
      return;
    }
    if (!page || !page.html) return;
    delete page.selection;
    copyUpdating = true;
    copyUpdatesLeft -= 1;
    browser.runtime.sendMessage({ type: "pageUpdate", page: page }).then((reply) => {
      if (reply && reply.ok && copySentFor === url) copyDrawingsSent = Math.max(copyDrawingsSent, drawings);
    }, () => {}).then(() => {
      copyUpdating = false;
    });
  }

  if (window.top === window) window.addEventListener("scroll", scheduleCopyUpdate, { passive: true });

  // The page's highlights as Laterwise last gave them, kept by the extension (never the
  // page: its scripts can't read it), so a reload draws them at once, before Laterwise
  // answers, or if it doesn't. Only with Pro; a page without highlights keeps nothing.
  function marksKey(url) {
    return "marks:" + (url || document.URL).split("#")[0];
  }
  function canRemember() {
    return Boolean(browser.storage && browser.storage.local) && !(browser.extension && browser.extension.inIncognitoContext);
  }
  function rememberMarks(change, url) {
    if (!canRemember()) return;
    const key = marksKey(url);
    browser.storage.local.get(key).then((stored) => {
      const before = stored && stored[key] && Array.isArray(stored[key].highlights) ? stored[key].highlights : [];
      const after = change(before).filter((highlight) => highlight && highlight.exact).slice(-500);
      if (after.length) {
        return browser.storage.local.set({ [key]: { highlights: after, bar: colorBar !== false, at: Date.now() } });
      }
      return browser.storage.local.remove(key);
    }).catch(() => {});
  }
  function drawRemembered() {
    if (!canRemember()) return;
    const key = marksKey();
    browser.storage.local.get(key).then((stored) => {
      const kept = stored && stored[key];
      // Laterwise answered first: its list is the one drawn.
      if (!kept || !Array.isArray(kept.highlights) || marksAnsweredFor || notProAt) return;
      marksOnPage = true;
      colorBar = kept.bar !== false;
      // Safari's own marks (a link from Open Page) stay until Laterwise answers: this copy
      // may lack a highlight made since in Laterwise, which only Safari's marks show.
      try {
        drawHighlights(kept.highlights);
      } catch (error) {}
      setTimeout(() => {
        if (marksAnsweredFor) return;
        try {
          drawHighlights(kept.highlights);
        } catch (error) {}
      }, 2500);
    }).catch(() => {});
  }

  if (!(browser.extension && browser.extension.inIncognitoContext) && window.top === window && /^https?:/i.test(document.URL)) {
    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape") hideMarkBar();
    });
    window.addEventListener("resize", hideMarkBar);
    drawRemembered();
    askForMarks();
    // Not answered as the page loaded (Safari still starting the extension, on a new tab,
    // a page opened from another app, the first page after it's installed): asked again,
    // less and less often, for a minute; each time a no-op once answered.
    for (const seconds of [3, 6, 10, 15, 22, 30, 45, 60]) setTimeout(askForMarks, seconds * 1000);
    // And when the page is shown again (Safari back in front, its tab chosen, as Open Page
    // in Laterwise does when the page is open already), asked again even if answered: a
    // highlight may have been added, recoloured or deleted in Laterwise meanwhile.
    document.addEventListener("visibilitychange", () => {
      if (document.visibilityState === "visible") askForMarks(true);
    });
    window.addEventListener("pageshow", () => askForMarks(true));
  }

  // Whether this page draws highlights and offers the colour bar (Pro), with the page's
  // saved highlights: asked of Laterwise as the page loads, and again (at most every few
  // seconds) until it answers, and when words are selected, so that the bar shows even
  // if Safari didn't pass the first question on. Asked for the page now on screen: one
  // that changed its address without loading has highlights of its own.
  function askForMarks(again) {
    if (browser.extension && browser.extension.inIncognitoContext) return;
    if (window.top !== window || !/^https?:/i.test(document.URL)) return;
    const url = document.URL;
    if (!again && marksAnsweredFor === url.split("#")[0]) return;
    const now = Date.now();
    // Not Pro when last asked: asked again now and then, in case that changed.
    if (notProAt && now - notProAt < 15000) return;
    if (now - marksAskedAt < 2500) {
      // Asked a moment ago: asked again once that moment has passed, not lost.
      if (again && !askAgainTimer) {
        askAgainTimer = setTimeout(() => {
          askAgainTimer = null;
          askForMarks(true);
        }, 2500 - (now - marksAskedAt) + 50);
      }
      return;
    }
    marksAskedAt = now;
    browser.runtime.sendMessage({ type: "highlights", url: url }).then((reply) => {
      // No answer from Laterwise (the extension wasn't ready): asked again later.
      if (!reply || reply.ok !== true) return;
      if (!reply.pro) {
        notProAt = Date.now();
        marksOnPage = false;
        // No highlights drawn without Pro: none from before, none kept.
        try {
          eraseHighlights({});
        } catch (error) {}
        rememberMarks(() => [], url);
        return;
      }
      if (document.URL !== url) return;
      notProAt = 0;
      marksAnsweredFor = url.split("#")[0];
      marksOnPage = true;
      colorBar = reply.bar !== false;
      // Words selected while waiting: the bar for them now.
      try {
        updateMarkBar();
      } catch (error) {}
      const highlights = reply.highlights || [];
      // Kept for the next reload: Laterwise's list, with any just marked it hasn't saved.
      rememberMarks((before) => highlights.concat(before.filter((kept) =>
        String(kept.id).startsWith("new-") &&
        !highlights.some((highlight) => lettersOf(highlight.exact).toLowerCase() === lettersOf(kept.exact).toLowerCase()) &&
        Date.now() - Number(String(kept.id).slice(4)) < 10 * 60 * 1000)), url);
      try {
        applyHighlights(highlights);
        if (highlights.length) hideFragmentHighlight();
      } catch (error) {}
      if (!highlights.length) return;
      // A page may draw its article a moment after it loads: what wasn't found yet, then.
      setTimeout(() => {
        try {
          drawHighlights(highlights);
          hideFragmentHighlight();
        } catch (error) {}
      }, 2500);
    }).catch(() => {});
  }

  // The page and its selection, for the toolbar button and the menu: asked by a message,
  // or, where Safari doesn't carry the message here or the answer back, directly
  // (background.js `readDirectly`, in this script's own world, which pages can't reach).
  // A page that can't be read gives its address and why, never nothing.
  window.__laterwiseCapture = () => {
    try {
      const page = capturePage(true);
      // Its copy goes with this save: kept as sent once Laterwise says it's saved.
      if (page && page.html) {
        copyPendingFor = document.URL.split("#")[0];
        copyPendingAt = Date.now();
        copyDrawingsPending = drawnCount();
      }
      return page;
    } catch (error) {
      return { url: document.URL, title: document.title, captureError: String((error && error.message) || error).slice(0, 200) };
    }
  };

  // How a save went, told by a message or, where Safari doesn't carry one here,
  // directly (background.js `showSaveResult`).
  window.__laterwiseSaved = (ok) => {
    showResult(ok);
    // Its copy kept: the next highlight on this page goes without it.
    if (ok && copyPendingFor) {
      copyDrawingsSent = copySentFor === copyPendingFor ? Math.max(copyDrawingsSent, copyDrawingsPending) : copyDrawingsPending;
      copySentFor = copyPendingFor;
      // Drawn more while it was saved: sent again once scrolling stops.
      scheduleCopyUpdate();
    }
    copyPendingFor = null;
    // Saved: drawn again on a reload even if Laterwise doesn't answer then.
    if (ok && lastMarked) {
      rememberMarks((list) => list.concat([lastMarked]));
      lastMarked = null;
    }
  };

  browser.runtime.onMessage.addListener((message, sender, sendResponse) => {
    if (!message) return;
    if (message.type === "capture") {
      sendResponse(window.__laterwiseCapture());
    } else if (message.type === "saved") {
      window.__laterwiseSaved(Boolean(message.ok));
    }
  });
})();
