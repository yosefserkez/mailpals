// MailPals service worker: phone nudges (Web Push), the app badge and an offline page.
// It caches nothing else. Turbo pages and CSRF tokens go stale in a cache.
const CACHE = "mailpals-v3"
const OFFLINE_URL = "/offline.html"

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.add(OFFLINE_URL)))
  self.skipWaiting()
})

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys()
    await Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key)))
    await self.clients.claim()
  })())
})

// Page loads go to the network. Show the offline page only when the network fails.
self.addEventListener("fetch", (event) => {
  if (event.request.mode !== "navigate") return

  event.respondWith(
    fetch(event.request).catch(async () => (await caches.match(OFFLINE_URL)) || Response.error())
  )
})

// Payloads are Declarative Web Push messages: { web_push: 8030, notification: {...} }.
// Safari 18.4+ shows them on its own if this worker doesn't. Elsewhere this worker shows them.
self.addEventListener("push", (event) => {
  if (!event.data) return

  const message = event.data.json()
  const notification = message.notification || message
  const actions = Array.isArray(notification.actions) ? notification.actions : []

  event.waitUntil(Promise.all([
    self.registration.showNotification(notification.title, {
      body: notification.body,
      tag: notification.tag,
      lang: notification.lang,
      dir: notification.dir,
      silent: notification.silent,
      icon: notification.icon || "/icons/icon-192.png",
      badge: "/icons/badge-planet-96.png",
      actions: actions.map(({ action, title }) => ({ action, title })),
      data: { navigate: notification.navigate || "/clubs", actions, declineUrl: notification.data?.decline_url }
    }),
    setBadge(Number(notification.app_badge))
  ]))
})

self.addEventListener("notificationclick", (event) => {
  event.notification.close()
  const { navigate, actions = [], declineUrl } = event.notification.data || {}

  // "Not this one" on an answer nudge: turn the question down without opening anything.
  // The signed URL is the key. If it fails, open the question instead.
  if (event.action === "decline" && declineUrl && new URL(declineUrl).origin === self.location.origin) {
    event.waitUntil(fetch(declineUrl, { method: "POST", credentials: "omit" }).then((response) => {
      if (!response.ok && response.status !== 404) return self.clients.openWindow(navigate || "/clubs")
    }).catch(() => self.clients.openWindow(navigate || "/clubs")))
    return
  }

  const target = (event.action && actions.find((a) => a.action === event.action)?.navigate) || navigate || "/clubs"
  const url = new URL(target, self.location.origin)
  if (url.origin !== self.location.origin) return

  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true })
    const open = windows.find((client) => new URL(client.url).origin === self.location.origin)
    if (open) {
      // navigate() works only on pages this worker controls. Fall back to a new window.
      const navigated = await open.navigate(url.href).catch(() => null)
      if (navigated) return navigated.focus()
    }
    return self.clients.openWindow(url.href)
  })())
})

async function setBadge(count) {
  if (typeof count !== "number" || !("setAppBadge" in self.navigator)) return
  try {
    if (count > 0) await self.navigator.setAppBadge(count)
    else await self.navigator.clearAppBadge()
  } catch (_) {
    // Badges are a nice extra. Ignore browsers that refuse them.
  }
}
