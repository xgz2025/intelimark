//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// "Save to Laterwise": the toolbar button (macOS, and the extensions menu on iPhone
// and iPad) and the right-click menu (macOS). Forwards the page capture from
// content.js to the native handler.
const MENU_ID = "nextmark-save";

// Inline images (data:, blob:) and browser pages (favorites:) can't be opened again later.
function isSavable(url) {
  return typeof url === "string" && /^(https?|file):/i.test(url);
}

// The site an address is on, without "www." or "m.": a page that changes its address
// without loading (pushState) stays on its site, whatever path it shows.
function siteOf(url) {
  try {
    return new URL(url).hostname.toLowerCase().replace(/^(www|m|mobile)\./, "");
  } catch (error) {
    return null;
  }
}

// Whether what a page says of itself is the page Safari shows in that tab. Its words
// and its address are only kept together when both name the same site: a script left
// running in the page before (Safari keeps one a moment as the tab moves on) would
// otherwise give the next page's words the page before's address. Where Safari doesn't
// say, the page is believed.
function isShownPage(url, sender) {
  const site = siteOf(url);
  if (!site) return false;
  for (const shown of [sender && sender.url, sender && sender.tab && sender.tab.url]) {
    if (typeof shown !== "string" || !/^https?:/i.test(shown)) continue;
    if (siteOf(shown) !== site) return false;
  }
  return true;
}

// Every message to Laterwise goes through here. Its text made well formed first: a page's
// words cut in the middle of a character made of two halves (math letters, emoji), or
// holding control characters, can't be passed on by Safari, and a message it can't pass
// must never be what stops the extension. Never waits forever: Laterwise's side may not
// answer (stopped by the system), and a question left open holds this script up.
const NATIVE_WAIT_MS = 10000;

function wellFormed(value, depth) {
  if (typeof value === "string") {
    let text = typeof value.toWellFormed === "function" ? value.toWellFormed()
      : value.replace(/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/g, "\uFFFD").replace(/(^|[^\uD800-\uDBFF])[\uDC00-\uDFFF]/g, "$1\uFFFD");
    return text.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFE\uFFFF]/g, "");
  }
  if (!value || typeof value !== "object" || (depth || 0) > 8) return value;
  if (Array.isArray(value)) return value.map((item) => wellFormed(item, (depth || 0) + 1));
  const clean = {};
  for (const key of Object.keys(value)) clean[key] = wellFormed(value[key], (depth || 0) + 1);
  return clean;
}

function native(message, ms) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => {
      const late = new Error("Laterwise didn't answer");
      late.unanswered = true;
      reject(late);
    }, ms || NATIVE_WAIT_MS);
    let sent;
    try {
      sent = browser.runtime.sendNativeMessage("application.id", wellFormed(message));
    } catch (error) {
      clearTimeout(timer);
      reject(error);
      return;
    }
    Promise.resolve(sent).then((reply) => {
      clearTimeout(timer);
      resolve(reply);
    }, (error) => {
      clearTimeout(timer);
      reject(error);
    });
  });
}

// Told to Laterwise each time Safari starts this script (development builds log it): a
// stretch with no start after the extension fell silent means Safari didn't start it again.
// Its answer says whether it's a development build: only then are the notes below sent,
// which nothing but its log reads.
let diagnosing = false;
native({ type: "started" }).then((reply) => {
  diagnosing = Boolean(reply && reply.debug);
}).catch(() => {});

// A note for a development build's log; none otherwise.
function diagnose(note) {
  if (diagnosing) native(note).catch(() => {});
}

// Saves through the native handler; tells the page how it went, where it can. Only what
// the page says: Laterwise itself fetches what a link leads to (a PDF's file).
async function save(tabID, payload) {
  let ok = false;
  // Laterwise not reached (the extension still starting, on a new tab): tried once more
  // a moment later. Not when it answered: a save it refused isn't sent twice.
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      const reply = await native(payload, 20000);
      ok = Boolean(reply && reply.ok);
      break;
    } catch (error) {
      ok = false;
      // Told to Laterwise, a small note that gets through where the save didn't
      // (development builds log why): a save that never arrives shows as failed, not missing.
      diagnose({ type: "save-failed", url: payload.url || "", reason: String((error && error.message) || error).slice(0, 200) });
      // Sent but not answered in time: it may have been saved, so it isn't sent twice.
      if (error && error.unanswered) break;
      if (attempt === 0) await new Promise((resolve) => setTimeout(resolve, 1000));
    }
  }
  await tellPage(tabID, ok);
}

// How a save went, shown on the page: by content.js, or where none answers (a page open
// before the extension could run on it, one Safari no longer answers) by a note of its own,
// so the button is never tapped without a word back. Where the extension can't reach the
// page at all, nothing can be shown on it.
async function tellPage(tabID, ok) {
  if (tabID === undefined) return;
  const told = await within(1500, browser.tabs.sendMessage(tabID, { type: "saved", ok }).then(() => true), false);
  if (told || !browser.scripting) return;
  await within(2000, browser.scripting.executeScript({
    target: { tabId: tabID },
    func: showSaveResult,
    args: [ok, navigator.language || "en"]
  }).then(() => true), false);
}

// Run in the page by `tellPage`: content.js told, as its message would have (in its own
// world, where this runs), else a note of its own, with its words.
function showSaveResult(ok, language) {
  if (typeof window.__laterwiseSaved === "function") {
    window.__laterwiseSaved(Boolean(ok));
    return;
  }
  const notes = {
    en: ["Saved to Laterwise", "Couldn't save to Laterwise"],
    zh: ["已保存到“留一手”", "无法保存到“留一手”"],
    ja: ["「あとで使う」に保存しました", "「あとで使う」に保存できませんでした"],
    de: ["In Laterwise gesichert", "Konnte nicht in Laterwise sichern"],
    fr: ["Enregistré dans Laterwise", "Impossible d’enregistrer dans Laterwise"],
    es: ["Guardado en Laterwise", "No se pudo guardar en Laterwise"]
  };
  const words = notes[String(language).slice(0, 2).toLowerCase()] || notes.en;
  const note = document.createElement("div");
  note.textContent = ok ? words[0] : words[1];
  note.setAttribute("role", "status");
  note.style.cssText = "position:fixed;z-index:2147483647;right:16px;bottom:16px;padding:10px 14px;" +
    "border-radius:10px;font:600 13px -apple-system,system-ui,sans-serif;color:#fff;" +
    "background:" + (ok ? "rgba(30,30,30,.88)" : "rgba(190,40,40,.92)") + ";box-shadow:0 4px 16px rgba(0,0,0,.25)";
  (document.body || document.documentElement).appendChild(note);
  setTimeout(() => note.remove(), 2200);
}

// The menu item in the person's language; the app is named as it is there.
const menuTitles = {
  en: "Save to Laterwise", zh: "保存到“留一手”", ja: "「あとで使う」に保存",
  de: "In Laterwise sichern", fr: "Enregistrer dans Laterwise", es: "Guardar en Laterwise"
};

browser.runtime.onInstalled.addListener(() => {
  if (!browser.contextMenus) return; // iOS Safari has no context menus API
  browser.contextMenus.create({
    id: MENU_ID,
    title: menuTitles[(navigator.language || "en").slice(0, 2).toLowerCase()] || menuTitles.en,
    contexts: ["page", "selection", "link", "image"]
  });
});

if (browser.contextMenus) {
  browser.contextMenus.onClicked.addListener(async (info, tab) => {
    if (info.menuItemId !== MENU_ID || !tab) return;
    // A right-clicked link or image is saved on its own: the page around it isn't
    // its context, and its title, text and structured data would be wrong for it.
    const target = [info.linkUrl, info.srcUrl].find(isSavable);
    if (target) {
      const label = info.linkText || undefined;
      await save(tab.id, { type: "save", url: target, title: label });
      return;
    }
    await savePage(tab, info.selectionText, "menu");
  });
}

// At most `ms` for `promise`, else `fallback`: Safari may leave a message to a tab that
// can't answer (a PDF, a page still loading) unanswered for minutes, and the save with it.
function within(ms, promise, fallback) {
  return Promise.race([
    promise.catch(() => fallback),
    new Promise((resolve) => setTimeout(() => resolve(fallback), ms))
  ]);
}

// The page as content.js reads it, with its selection; null where none can run (the
// start page, a PDF). A page open before the extension was updated, or allowed on its
// site, has no content.js running, or one Safari no longer answers: it's run there now,
// as this click allows, so the words selected are still saved with it. Never waits long:
// without the page's details the link is saved, and Laterwise reads the page itself.
async function capture(tab) {
  // Safari shows a PDF itself: no script runs in it, and asking only waits.
  if (isDocument(tab.url)) return { page: null, how: "document" };
  let page = await within(1500, browser.tabs.sendMessage(tab.id, { type: "capture" }), null);
  if (isRead(page)) return { page: page, how: "message" };
  let failed = page;
  if (!browser.scripting) return { page: failed, how: "no answer" };
  // Asked directly where the message or its answer didn't get through.
  page = await readDirectly(tab);
  if (isRead(page)) return { page: page, how: "asked directly" };
  failed = page || failed;
  const ran = await within(2000, browser.scripting.executeScript({ target: { tabId: tab.id }, files: ["content.js"] }).then(() => true), false);
  if (!ran) return { page: failed, how: "can't run here" };
  page = await readDirectly(tab);
  if (isRead(page)) return { page: page, how: "run, then asked" };
  return { page: page || failed, how: "no answer" };
}

// What content.js read, not only the address it gives when reading failed.
function isRead(page) {
  return Boolean(page && typeof page === "object" && page.url && !page.captureError);
}

// content.js asked without a message, in its own world: its answer comes back with the
// script's result. Null where it isn't running (a page open before the extension was).
function readDirectly(tab) {
  if (!browser.scripting) return Promise.resolve(null);
  const asked = browser.scripting.executeScript({
    target: { tabId: tab.id },
    func: () => (typeof window.__laterwiseCapture === "function" ? window.__laterwiseCapture() : null)
  }).then((results) => (results && results[0] && results[0].result) || null);
  return within(2000, asked, null);
}

// The page, with its selection as a highlight.
async function savePage(tab, selectionText, via) {
  // A PDF in front: noted at once, so that sharing it finds this one, not the one before.
  if (isDocument(tab.url)) noteTab(tab);
  // Pages where content scripts can't run (a PDF): the tab's link and title.
  const read = await capture(tab);
  const captureError = read.page && read.page.captureError;
  let page = isRead(read.page) ? read.page : {};
  // The tab as it is now: the one given may be a moment old.
  try {
    tab = (await browser.tabs.get(tab.id)) || tab;
  } catch (error) {}
  // The page that answered isn't the one the tab shows (a script left from the page
  // before): its words and HTML aren't saved with this address; the tab's link is.
  if (/^https?:/i.test(page.url || "") && !isShownPage(page.url, { tab: tab })) page = {};
  const payload = Object.assign({ url: tab.url, title: tab.title }, page, { type: "save" });
  // How the page was read, for a development build's log: a save without its page says why.
  if (diagnosing) {
    payload.diagnosis = [via, read.how, captureError, read.page && read.page.drawnReport].filter(Boolean).join(", ").slice(0, 300);
  }
  delete payload.drawnReport;
  // Text selected inside a frame the content script doesn't run in.
  if (!payload.selection && selectionText) {
    payload.selection = { exact: selectionText.trim().slice(0, 2000) };
  }
  if (!isSavable(payload.url)) {
    // A browser page, or one whose address Safari doesn't give this extension, with nothing
    // selected: nothing to keep, and said so where the page can be reached.
    if (!payload.selection) {
      await tellPage(tab.id, false);
      return;
    }
    delete payload.url;
  }
  await save(tab.id, payload);
}

// A saved page with figures drawn since its copy was sent (content.js `updateCopy`): the
// page again, for that copy only. Never for another site than the tab shows.
browser.runtime.onMessage.addListener((message, sender) => {
  if (!message || message.type !== "pageUpdate" || !message.page || !isSavable(message.page.url)) return;
  if (!isShownPage(message.page.url, sender)) return Promise.resolve({ ok: false, wrongPage: true });
  const page = Object.assign({}, message.page, { type: "pageUpdate" });
  delete page.selection;
  if (diagnosing) page.diagnosis = ["after scrolling", page.drawnReport].filter(Boolean).join(", ").slice(0, 300);
  delete page.drawnReport;
  return native(page, 20000).then((reply) => ({ ok: Boolean(reply && reply.ok) }), () => ({ ok: false }));
});

// Text just selected on a page (content.js): noted on this device, so that the words,
// shared from Safari's own menu with no link, are saved as a highlight on their page.
// And the page on screen, for Safari on iPad sharing a page as its words alone.
// Answered `{ok}`: the page notes again later what Laterwise didn't keep (the extension
// still starting on a new tab, or the tab's address not yet the page's).
browser.runtime.onMessage.addListener((message, sender) => {
  if (!message || (message.type !== "selection" && message.type !== "page") || !isSavable(message.url)) return;
  return noteForShareSheet(message, sender);
});

async function noteForShareSheet(message, sender) {
  // Words or a page noted with another site's address than the tab shows: not kept, so
  // that sharing them never puts them on the wrong page. Unselecting is always heard.
  // Safari may give a tab's new address a moment after its page runs: asked once more.
  if (!message.cleared && /^https?:/i.test(message.url) && !isShownPage(message.url, sender)) {
    if (!sender || !sender.tab || sender.tab.id === undefined) return { ok: false, wrongPage: true };
    await new Promise((resolve) => setTimeout(resolve, 800));
    const tab = await browser.tabs.get(sender.tab.id).catch(() => null);
    if (!tab || !isShownPage(message.url, { url: sender.url, tab: tab })) return { ok: false, wrongPage: true };
  }
  // A page noted after the tab: when the tab before is back in front, it's noted again.
  if (message.type === "page") lastNoted = { url: message.url, title: null };
  try {
    const reply = await native(message);
    return { ok: Boolean(reply && reply.ok) };
  } catch (error) {
    return { ok: false };
  }
}

// A page's saved highlights, to draw them on it, and whether it draws them at all (Pro);
// and a selection marked in a colour on the page, saved as a highlight in it.
browser.runtime.onMessage.addListener((message, sender) => {
  if (!message) return;
  if (message.type === "highlights" && isSavable(message.url)) {
    // Not answered (Laterwise couldn't be reached): said so, and the page asks again.
    return native({ type: "highlights", url: message.url })
      .catch(() => ({ ok: false }));
  }
  if (message.type === "mark" && message.page && message.page.selection && sender && sender.tab) {
    // Logged in development builds: a colour chosen that never reaches here shows as missing.
    diagnose({ type: "marking", url: message.page.url || "" });
    const payload = Object.assign({}, message.page, { type: "save", color: message.color });
    if (diagnosing) payload.diagnosis = ["highlight", payload.drawnReport].filter(Boolean).join(", ").slice(0, 300);
    delete payload.drawnReport;
    if (!isSavable(payload.url)) return;
    // Marked on a page that isn't the one the tab shows: not saved to the wrong page;
    // the page says it couldn't be saved, and marking again there saves it.
    if (/^https?:/i.test(payload.url) && !isShownPage(payload.url, sender)) {
      return browser.tabs.sendMessage(sender.tab.id, { type: "saved", ok: false }).catch(() => {});
    }
    return save(sender.tab.id, payload);
  }
});

// A PDF's address (an arXiv paper's): Safari shows it itself, runs no script in it, and
// on iPhone and iPad shares it with no link at all.
function isDocument(url) {
  return typeof url === "string" && /^https?:/i.test(url) &&
    (/\.pdf(?:$|[?#])/i.test(url) || /^https?:\/\/(?:www\.|export\.)?arxiv\.org\/pdf\//i.test(url) ||
      /^https?:\/\/openreview\.net\/pdf(?:$|[?#])/i.test(url));
}

// What this extension last told Laterwise is in front: the tab, by its link and title,
// whatever it shows (a PDF, which runs no script; a page just opened, before it has run
// any), or a page content.js noted. Noted by this background script itself, as Safari
// tells of tabs, so the note never waits on the page: Safari may share a page with no
// link at all (its share script didn't run in time), and the share sheet saves the tab in
// front. Its link and title only, at once: nothing is fetched here, so noting never holds
// up a save. Remembered only while this script runs: once Safari has stopped it, the next
// tab is noted whatever was noted before.
let lastNoted = { url: undefined, title: undefined };

async function noteTab(tab) {
  if (!tab || !tab.active) return;
  // The tab in front in the window in use: on iPad, Safari's other window may be loading.
  try {
    const front = await browser.tabs.query({ active: true, lastFocusedWindow: true });
    if (front.length && front[0].id !== tab.id) return;
  } catch (error) {}
  // A private window's tab, or a browser page: nothing kept, and what was noted before
  // isn't in front.
  const url = !tab.incognito && /^https?:/i.test(tab.url || "") ? tab.url : null;
  // A tab tells of its page several times as it loads (its title may come later).
  const title = url ? tab.title || null : null;
  if (lastNoted.url === url && lastNoted.title === title) return;
  lastNoted = { url: url, title: title };
  native({ type: "tab", url: url, title: title }).catch(() => {
    // Not kept (Laterwise's extension still starting): noted again at the next change.
    if (lastNoted.url === url && lastNoted.title === title) lastNoted = { url: undefined, title: undefined };
  });
}

if (browser.tabs && browser.tabs.onUpdated) {
  browser.tabs.onUpdated.addListener((tabID, change, tab) => {
    if (tab && tab.active && (change.url || change.title || change.status === "loading" || change.status === "complete")) noteTab(tab);
  });
}
if (browser.tabs && browser.tabs.onActivated) {
  browser.tabs.onActivated.addListener(async (info) => {
    try {
      noteTab(await browser.tabs.get(info.tabId));
    } catch (error) {}
  });
}
// Another Safari window in use (iPad, Mac): its tab is the one in front now.
if (browser.windows && browser.windows.onFocusChanged) {
  browser.windows.onFocusChanged.addListener(async (windowID) => {
    if (windowID === browser.windows.WINDOW_ID_NONE) return;
    try {
      const front = await browser.tabs.query({ active: true, windowId: windowID });
      if (front.length) noteTab(front[0]);
    } catch (error) {}
  });
}

if (browser.action) {
  browser.action.onClicked.addListener(async (tab) => {
    if (!tab) return;
    // Told to Laterwise at once (development builds log it): a tap Safari never brings
    // here shows as missing.
    diagnose({ type: "tapped", url: tab.url || "" });
    await savePage(tab, null, "toolbar");
  });
}
