//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// The price a product page shows, read from the page as rendered: shops like Amazon,
// Target and Shein put it in the page only with scripts, and in none of the tags a
// plain page request sees. Used by the app's own WebKit page (Check Price), and copied
// verbatim into Share/Shared/PageCapture.js and Safari/Resources/content.js between the
// BEGIN and END lines (a package test keeps the three the same).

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
