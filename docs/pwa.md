# MIHRAB PWA

The web manifest is scope-relative for Vercel root and GitHub Pages /MIHRAB/. Browser install UI (Chrome/Edge) or Safari Share → Add to Home Screen is used; no forced prompt. HTTPS is required except localhost.

Release builds:
```sh
flutter pub get
flutter build web --release --no-web-resources-cdn
python3 tool/build_pwa.py build/web
python3 -m http.server 8080 --directory build/web
```

Open localhost:8080, wait for service worker installation/activation in DevTools, then verify offline reload. The generated worker caches release files only, versioned by content hash. Updates wait until old windows close; reopen the app. External APIs/audio are not cached by this worker; downloaded Quran text uses existing app storage. Browser eviction and storage quotas can remove cached data. CanvasKit/skwasm are bundled locally (`--no-web-resources-cdn`) so the cached shell can start offline; `.symbols` and `.map` files are not precached. Fallback fonts for missing glyphs may still need the network; verify cold offline launch on target browsers. No web push or background adhan added. Native app IDs and code unchanged.

Test on Vercel and Pages: manifest scope, icon, install, offline reload, Quran cache, update after closing all windows, privacy.html and no cross-project cache deletion. Browser and production tests pending.

## In-app controls
Settings → PWA exposes network status (navigator.onLine is only a connectivity hint), current service worker control, browser installation and update check. Safari and browsers without beforeinstallprompt show instructions. When an update is waiting, the card shows "Update now": pwa.js posts SKIP_WAITING to the waiting worker and reloads once on controllerchange. Without a tap, the update activates after all old app windows close. pwa.js also checks for updates hourly and when the app returns to the foreground. Native builds use a stub. Web Push is not enabled: it needs a subscription backend, VAPID keys, explicit consent, scheduled delivery, unsubscribe and privacy review. No backend or secrets are provisioned.

## iOS standalone viewport
The HTML shell uses a fixed full-width body with dynamic viewport height (100dvh, 100% fallback), without extra CSS safe-area padding. AppShell delegates bottom padding to its navigation bar; WebNavigationInsets clamps excessive iOS-web bottom padding to 34 logical pixels as a defensive heuristic, not a measured device inset. Android and native navigation insets are untouched. Verify installed Safari PWA in portrait/landscape, keyboard open/closed, and both themes. Close existing windows to activate the updated cached shell. Device reproduction and Flutter tests pending.

## Launch
index.html shows a branded splash (icon + spinner on #071F1B) until Flutter dispatches `flutter-first-frame`. The manifest sets `launch_handler: focus-existing` so opening the installed app focuses the existing window instead of a second one (Chromium), and `display_override` falls back to minimal-ui. Page-side notifications catch the Android Chrome `Notification` constructor error and rely on the service worker instead.
