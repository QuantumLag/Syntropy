{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: Flutter's own worker is deprecated and would unregister
// sw.js, which is what lets the app open offline.
_flutter.loader.load();
