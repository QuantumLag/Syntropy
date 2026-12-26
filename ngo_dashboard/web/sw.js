// Lets the web app open with no connection. Browsers only allow this over HTTPS
// (or on localhost). API calls are never cached here: the app stores its own data.
const CACHE = "syntropy-app-v1";
const API = /^\/(auth|reports|volunteers|files|process|sync|admin|health|connect-info|download|get|docs|openapi)(\/|\.|$)/;

self.addEventListener("install", (e) => {
  self.skipWaiting();
  e.waitUntil(
    caches.open(CACHE).then((c) =>
      // Everything needed to start. A file missing from a build must not block the rest.
      Promise.allSettled(
        [
          "./", "flutter_bootstrap.js", "main.dart.js", "manifest.json", "icons/Icon-192.png",
          "assets/AssetManifest.bin.json", "assets/FontManifest.json",
          "assets/fonts/MaterialIcons-Regular.otf",
          "assets/assets/fonts/roboto-regular.ttf", "assets/assets/fonts/roboto-medium.ttf",
          "assets/assets/fonts/roboto-bold.ttf",
          "assets/packages/cupertino_icons/assets/CupertinoIcons.ttf",
          "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm",
          "canvaskit/chromium/canvaskit.js", "canvaskit/chromium/canvaskit.wasm",
        ].map((u) => c.add(u))
      )
    )
  );
});

self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));

self.addEventListener("fetch", (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== "GET" || url.origin !== location.origin || API.test(url.pathname)) return;
  e.respondWith(
    // Newest version when online; the saved copy when offline or the signal is too weak.
    (async () => {
      const cache = await caches.open(CACHE);
      const saved = await cache.match(e.request, { ignoreSearch: true, ignoreVary: true });
      const network = fetch(e.request).then((r) => {
        if (r.ok) cache.put(e.request, r.clone());
        return r;
      });
      if (!saved) return network;
      network.catch(() => {});
      const slow = new Promise((resolve) => setTimeout(() => resolve(saved), 4000));
      return Promise.race([network.catch(() => saved), slow]);
    })()
  );
});
