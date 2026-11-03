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

// Saves through the native handler; tells the page how it went, where it can. A PDF too
// big to send whole is saved as its link alone.
async function save(tabID, payload) {
  let ok = false;
  try {
    const reply = await browser.runtime.sendNativeMessage("application.id", payload);
    ok = Boolean(reply && reply.ok);
  } catch (error) {
    ok = false;
  }
  if (!ok && payload.pdf) {
    delete payload.pdf;
    try {
      const reply = await browser.runtime.sendNativeMessage("application.id", payload);
      ok = Boolean(reply && reply.ok);
    } catch (error) {
      ok = false;
    }
  }
  try {
    await browser.tabs.sendMessage(tabID, { type: "saved", ok });
  } catch (error) {
    // No content script on this page: nothing to show it on.
  }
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
    await savePage(tab, info.selectionText);
  });
}

// The PDF a tab shows, as this browser fetches it (signed in where the person is, which
// a ticket's link may need): its bytes in base64, or null for no PDF, or one over 8 MB.
async function pdfOf(url) {
  try {
    const response = await fetch(url, { credentials: "include" });
    if (!response.ok) return null;
    const bytes = new Uint8Array(await response.arrayBuffer());
    if (bytes.length > 8 * 1024 * 1024 || bytes[0] !== 0x25 || bytes[1] !== 0x50 || bytes[2] !== 0x44 || bytes[3] !== 0x46) {
      return null;
    }
    let binary = "";
    for (let start = 0; start < bytes.length; start += 0x8000) {
      binary += String.fromCharCode.apply(null, bytes.subarray(start, start + 0x8000));
    }
    return btoa(binary);
  } catch (error) {
    return null;
  }
}

// The page as content.js reads it, with its selection; null where none can run (the
// start page, a PDF). A page open before the extension was updated, or allowed on its
// site, has no content.js running, or one Safari no longer answers: it's run there now,
// as this click allows, so the words selected are still saved with it.
async function capture(tabID) {
  try {
    const page = await browser.tabs.sendMessage(tabID, { type: "capture" });
    if (page) return page;
  } catch (error) {}
  if (!browser.scripting) return null;
  try {
    await browser.scripting.executeScript({ target: { tabId: tabID }, files: ["content.js"] });
    return (await browser.tabs.sendMessage(tabID, { type: "capture" })) || null;
  } catch (error) {
    return null;
  }
}

// The page, with its selection as a highlight.
async function savePage(tab, selectionText) {
  const captured = await capture(tab.id);
  // Pages where content scripts can't run: fall back to tab info.
  const scripted = captured !== null;
  const page = captured || {};
  const payload = Object.assign({ url: tab.url, title: tab.title }, page, { type: "save" });
  // Text selected inside a frame the content script doesn't run in.
  if (!payload.selection && selectionText) {
    payload.selection = { exact: selectionText.trim().slice(0, 2000) };
  }
  if (!isSavable(payload.url)) {
    if (!payload.selection) return;  // a browser page with nothing selected: nothing to keep
    delete payload.url;
  }
  // A PDF (no content script runs in Safari's PDF viewer): the file itself comes along.
  if (/^https?:/i.test(payload.url || "") && (!scripted || isDocument(payload.url))) {
    const pdf = await pdfOf(payload.url);
    if (pdf) payload.pdf = pdf;
  }
  await save(tab.id, payload);
}

// Text just selected on a page (content.js): noted on this device, so that the words,
// shared from Safari's own menu with no link, are saved as a highlight on their page.
// And the page on screen, for Safari on iPad sharing a page as its words alone.
browser.runtime.onMessage.addListener((message) => {
  if (!message || (message.type !== "selection" && message.type !== "page") || !isSavable(message.url)) return;
  browser.runtime.sendNativeMessage("application.id", message).catch(() => {});
});

// A page's saved highlights, to draw them on it, and whether it draws them at all (Pro);
// and a selection marked in a colour on the page, saved as a highlight in it.
browser.runtime.onMessage.addListener((message, sender) => {
  if (!message) return;
  if (message.type === "highlights" && isSavable(message.url)) {
    return browser.runtime.sendNativeMessage("application.id", { type: "highlights", url: message.url })
      .catch(() => ({ pro: false, highlights: [] }));
  }
  if (message.type === "mark" && message.page && message.page.selection && sender && sender.tab) {
    const payload = Object.assign({}, message.page, { type: "save", color: message.color });
    if (!isSavable(payload.url)) return;
    return save(sender.tab.id, payload);
  }
});

// A tab showing a PDF (an arXiv paper's): its link, noted on this device, since Safari on
// iPad can share a PDF it shows with no link at all. Only PDFs, only the latest.
function isDocument(url) {
  return typeof url === "string" && /^https?:/i.test(url) &&
    (/\.pdf(?:$|[?#])/i.test(url) || /^https?:\/\/(?:www\.|export\.)?arxiv\.org\/pdf\//i.test(url) ||
      /^https?:\/\/openreview\.net\/pdf(?:$|[?#])/i.test(url));
}

// With the PDF itself, fetched here where the person is signed in (a ticket's link may
// need it), for the share sheet to keep.
let lastNoted = { url: null, at: 0 };

async function noteDocument(tab) {
  if (!tab || !tab.active) return;
  if (tab.incognito || !isDocument(tab.url)) {
    // Another page in front (or one whose address this extension may not see): the PDF
    // noted before isn't what Safari would share now, so it's forgotten. Once, not on
    // every page.
    if (lastNoted.url === "") return;
    lastNoted = { url: "", at: Date.now() };
    browser.runtime.sendNativeMessage("application.id", { type: "document", url: null }).catch(() => {});
    return;
  }
  // A tab tells of its PDF several times as it loads: fetched once a minute at most.
  if (lastNoted.url === tab.url && Date.now() - lastNoted.at < 60 * 1000) return;
  lastNoted = { url: tab.url, at: Date.now() };
  const message = { type: "document", url: tab.url, title: tab.title || null };
  // Its link at once: a share right after the PDF opens is this one, not the one before,
  // while its bytes may take a while to fetch.
  try {
    await browser.runtime.sendNativeMessage("application.id", message);
  } catch (error) {
    return;
  }
  const pdf = await pdfOf(tab.url);
  // Still the PDF in front; one too big to send stays its link alone.
  if (!pdf || lastNoted.url !== tab.url) return;
  browser.runtime.sendNativeMessage("application.id", Object.assign({ pdf: pdf }, message)).catch(() => {});
}

if (browser.tabs && browser.tabs.onUpdated) {
  browser.tabs.onUpdated.addListener((tabID, change, tab) => {
    if (tab && tab.active && (change.url || change.status === "complete")) noteDocument(tab);
  });
}
if (browser.tabs && browser.tabs.onActivated) {
  browser.tabs.onActivated.addListener(async (info) => {
    try {
      noteDocument(await browser.tabs.get(info.tabId));
    } catch (error) {}
  });
}

if (browser.action) {
  browser.action.onClicked.addListener(async (tab) => {
    if (tab) await savePage(tab, null);
  });
}
