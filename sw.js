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

var BUILD = 'b1215-2180';
var CACHE = 'eggquest-' + BUILD;
var FILES = [
"./",
"./assets/AssetManifest.bin",
"./assets/AssetManifest.bin.json",
"./assets/FontManifest.json",
"./assets/NOTICES",
"./assets/assets/birds/anim/bird_1.webp",
"./assets/assets/birds/anim/bird_10.webp",
"./assets/assets/birds/anim/bird_10_still.webp",
"./assets/assets/birds/anim/bird_11.webp",
"./assets/assets/birds/anim/bird_11_still.webp",
"./assets/assets/birds/anim/bird_12.webp",
"./assets/assets/birds/anim/bird_12_still.webp",
"./assets/assets/birds/anim/bird_13.webp",
"./assets/assets/birds/anim/bird_13_still.webp",
"./assets/assets/birds/anim/bird_14.webp",
"./assets/assets/birds/anim/bird_14_still.webp",
"./assets/assets/birds/anim/bird_15.webp",
"./assets/assets/birds/anim/bird_15_still.webp",
"./assets/assets/birds/anim/bird_16.webp",
"./assets/assets/birds/anim/bird_16_still.webp",
"./assets/assets/birds/anim/bird_1_still.webp",
"./assets/assets/birds/anim/bird_2.webp",
"./assets/assets/birds/anim/bird_2_still.webp",
"./assets/assets/birds/anim/bird_3.webp",
"./assets/assets/birds/anim/bird_3_still.webp",
"./assets/assets/birds/anim/bird_4.webp",
"./assets/assets/birds/anim/bird_4_still.webp",
"./assets/assets/birds/anim/bird_5.webp",
"./assets/assets/birds/anim/bird_5_still.webp",
"./assets/assets/birds/anim/bird_6.webp",
"./assets/assets/birds/anim/bird_6_still.webp",
"./assets/assets/birds/anim/bird_7.webp",
"./assets/assets/birds/anim/bird_7_still.webp",
"./assets/assets/birds/anim/bird_8.webp",
"./assets/assets/birds/anim/bird_8_still.webp",
"./assets/assets/birds/anim/bird_9.webp",
"./assets/assets/birds/anim/bird_9_still.webp",
"./assets/assets/fonts/Fredoka.ttf",
"./assets/assets/sounds/clear1.wav",
"./assets/assets/sounds/clear2.wav",
"./assets/assets/sounds/clear3.wav",
"./assets/assets/sounds/click1.wav",
"./assets/assets/sounds/click2.wav",
"./assets/assets/sounds/click3.wav",
"./assets/assets/sounds/egg1.wav",
"./assets/assets/sounds/egg2.wav",
"./assets/assets/sounds/egg3.wav",
"./assets/assets/sounds/flap1.wav",
"./assets/assets/sounds/flap2.wav",
"./assets/assets/sounds/flap3.wav",
"./assets/assets/sounds/hit1.wav",
"./assets/assets/sounds/hit2.wav",
"./assets/assets/sounds/hit3.wav",
"./assets/assets/sounds/kaser_01_start.mp3",
"./assets/assets/sounds/kaser_01_start_1.mp3",
"./assets/assets/sounds/kaser_01_start_2.mp3",
"./assets/assets/sounds/kaser_01_start_3.mp3",
"./assets/assets/sounds/kaser_02_first_pipe.mp3",
"./assets/assets/sounds/kaser_02_first_pipe_1.mp3",
"./assets/assets/sounds/kaser_02_first_pipe_2.mp3",
"./assets/assets/sounds/kaser_02_first_pipe_3.mp3",
"./assets/assets/sounds/kaser_03_ten.mp3",
"./assets/assets/sounds/kaser_03_ten_1.mp3",
"./assets/assets/sounds/kaser_03_ten_2.mp3",
"./assets/assets/sounds/kaser_03_ten_3.mp3",
"./assets/assets/sounds/kaser_04_twenty.mp3",
"./assets/assets/sounds/kaser_04_twenty_1.mp3",
"./assets/assets/sounds/kaser_04_twenty_2.mp3",
"./assets/assets/sounds/kaser_04_twenty_3.mp3",
"./assets/assets/sounds/kaser_05_burst.mp3",
"./assets/assets/sounds/kaser_05_burst_1.mp3",
"./assets/assets/sounds/kaser_05_burst_2.mp3",
"./assets/assets/sounds/kaser_05_burst_3.mp3",
"./assets/assets/sounds/kaser_06_egg.mp3",
"./assets/assets/sounds/kaser_06_egg_1.mp3",
"./assets/assets/sounds/kaser_06_egg_2.mp3",
"./assets/assets/sounds/kaser_06_egg_3.mp3",
"./assets/assets/sounds/kaser_07_shield.mp3",
"./assets/assets/sounds/kaser_07_shield_1.mp3",
"./assets/assets/sounds/kaser_07_shield_2.mp3",
"./assets/assets/sounds/kaser_07_shield_3.mp3",
"./assets/assets/sounds/kaser_08_saved.mp3",
"./assets/assets/sounds/kaser_08_saved_1.mp3",
"./assets/assets/sounds/kaser_08_saved_2.mp3",
"./assets/assets/sounds/kaser_08_saved_3.mp3",
"./assets/assets/sounds/kaser_09_near.mp3",
"./assets/assets/sounds/kaser_09_near_1.mp3",
"./assets/assets/sounds/kaser_09_near_2.mp3",
"./assets/assets/sounds/kaser_09_near_3.mp3",
"./assets/assets/sounds/kaser_10_fast.mp3",
"./assets/assets/sounds/kaser_10_fast_1.mp3",
"./assets/assets/sounds/kaser_10_fast_2.mp3",
"./assets/assets/sounds/kaser_10_fast_3.mp3",
"./assets/assets/sounds/kaser_11_crash.mp3",
"./assets/assets/sounds/kaser_11_crash_1.mp3",
"./assets/assets/sounds/kaser_11_crash_2.mp3",
"./assets/assets/sounds/kaser_11_crash_3.mp3",
"./assets/assets/sounds/kaser_12_record.mp3",
"./assets/assets/sounds/kaser_12_record_1.mp3",
"./assets/assets/sounds/kaser_12_record_2.mp3",
"./assets/assets/sounds/kaser_12_record_3.mp3",
"./assets/assets/sounds/kaser_13_daily_start.mp3",
"./assets/assets/sounds/kaser_13_daily_start_1.mp3",
"./assets/assets/sounds/kaser_13_daily_start_2.mp3",
"./assets/assets/sounds/kaser_13_daily_start_3.mp3",
"./assets/assets/sounds/kaser_14_daily_done.mp3",
"./assets/assets/sounds/kaser_14_daily_done_1.mp3",
"./assets/assets/sounds/kaser_14_daily_done_2.mp3",
"./assets/assets/sounds/kaser_14_daily_done_3.mp3",
"./assets/assets/sounds/lose1.wav",
"./assets/assets/sounds/lose2.wav",
"./assets/assets/sounds/lose3.wav",
"./assets/assets/sounds/point1.wav",
"./assets/assets/sounds/point2.wav",
"./assets/assets/sounds/point3.wav",
"./assets/assets/sounds/shield_break1.wav",
"./assets/assets/sounds/shield_break2.wav",
"./assets/assets/sounds/shield_break3.wav",
"./assets/assets/sounds/shield_on1.wav",
"./assets/assets/sounds/shield_on2.wav",
"./assets/assets/sounds/shield_on3.wav",
"./assets/assets/sounds/win1.wav",
"./assets/assets/sounds/win2.wav",
"./assets/assets/sounds/win3.wav",
"./assets/fonts/MaterialIcons-Regular.otf",
"./assets/shaders/ink_sparkle.frag",
"./assets/shaders/stretch_effect.frag",
"./favicon.png",
"./flutter.js",
"./flutter_bootstrap.js",
"./icons/Icon-192.png",
"./icons/Icon-512.png",
"./icons/Icon-maskable-192.png",
"./icons/Icon-maskable-512.png",
"./main.dart.js",
"./manifest.json"
];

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
