{{flutter_js}}
{{flutter_build_config}}

// Flutter's default bootstrap waits up to 4 seconds for its service worker
// before loading the app. Loading directly is faster, so we skip it and
// remove any worker and cache left over from earlier versions of the site.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then(function (regs) {
    regs.forEach(function (r) { r.unregister(); });
  });
}
if (window.caches) {
  caches.keys().then(function (keys) {
    keys.forEach(function (k) { caches.delete(k); });
  });
}

_flutter.loader.load();
