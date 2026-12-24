/* EggQuest service worker.
 *
 * What it does, and nothing else:
 *   - precaches this build's files on install, so a repeat open is served from
 *     the device instead of the network;
 *   - serves the document network-first, so a new deploy is picked up on the
 *     next open whatever is cached;
 *   - serves everything else cache-first;
 *   - takes over straight away and drops the previous build's cache.
 *
 * It never reloads, never navigates, and never messages the page. With no
 * network the document falls back to the copy it precached.
 *
 * The build id and the file list are stamped in by tool/build_web.sh.
 */

var BUILD = '__BUILD_ID__';
var CACHE = 'eggquest-' + BUILD;
var FILES = __PRECACHE__;

self.addEventListener('install', function (event) {
  // One file at a time, each failure contained. A host that will not serve a
  // single file in the list (GitHub Pages drops dotfiles, for one) must not
  // cost the whole cache: addAll is all-or-nothing, and one 404 there leaves
  // the worker unable to install at all. Anything that fails here is simply
  // fetched from the network later.
  event.waitUntil(
    caches.open(CACHE).then(function (cache) {
      return Promise.all(FILES.map(function (file) {
        return cache.add(file).catch(function () { return null; });
      }));
    }).then(function () {
      return self.skipWaiting();
    })
  );
});

self.addEventListener('activate', function (event) {
  event.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.map(function (key) {
        // Only caches of ours, and only from another build. Nothing else that
        // lives on this origin is touched.
        if (key !== CACHE && key.indexOf('eggquest-') === 0) {
          return caches.delete(key);
        }
        return null;
      }));
    }).then(function () {
      return self.clients.claim();
    })
  );
});

function isDocument(request) {
  if (request.mode === 'navigate') return true;
  var accept = request.headers.get('accept') || '';
  return accept.indexOf('text/html') === 0;
}

self.addEventListener('fetch', function (event) {
  var request = event.request;
  if (request.method !== 'GET') return;
  var url;
  try { url = new URL(request.url); } catch (e) { return; }
  if (url.origin !== self.location.origin) return;

  if (isDocument(request)) {
    event.respondWith(networkFirst(request));
  } else {
    event.respondWith(cacheFirst(request));
  }
});

function networkFirst(request) {
  return fetch(request, { cache: 'no-store' }).then(function (response) {
    // The document always comes from the network. If it names a different
    // build than this worker was made for, this worker's cache is stale, so
    // drop it and let the files the new document asks for come from the
    // network too. The page being loaded is already the new one: nothing
    // reloads, nothing navigates.
    return response.clone().text().then(function (html) {
      var found = html.match(/name="eggquest-build" content="([^"]+)"/);
      if (!found || found[1] === BUILD) return response;
      return caches.keys().then(function (keys) {
        return Promise.all(keys.filter(function (key) {
          return key.indexOf('eggquest-') === 0;
        }).map(function (key) { return caches.delete(key); }));
      }).then(function () { return response; });
    }).catch(function () {
      return response;
    });
  }).catch(function () {
    return caches.match('./', { ignoreSearch: true }).then(function (cached) {
      return cached || Response.error();
    });
  });
}

function cacheFirst(request) {
  // Match on the URL rather than on the request object: the engine asks for
  // the same file with different headers (credentials, mode) than the install
  // did, and a header-sensitive match misses those and re-downloads them.
  return caches.match(request.url, { ignoreSearch: true }).then(function (cached) {
    if (cached) return cached;
    return fetch(request).then(function (response) {
      if (response && response.status === 200 && response.type === 'basic') {
        var copy = response.clone();
        caches.open(CACHE).then(function (cache) { cache.put(request, copy); });
      }
      return response;
    });
  });
}
