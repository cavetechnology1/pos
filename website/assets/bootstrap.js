// Set direction and theme before the first paint, including private browsing.
//
// The theme is the visitor's choice: light, dark, black, or auto (the default).
// Auto follows the device; on a dark device it is the platform's default dark
// theme (dark or black, set by an administrator in Cave Shops > Platform
// settings, cached here by app.js). Black is a dark theme on a charcoal page,
// so it is data-theme="dark" with data-variant="black".
(() => {
  const root = document.documentElement;
  let language = root.lang === 'ar' ? 'ar' : 'en', choice = 'auto', platformDark = 'dark';
  try {
    const saved = localStorage.getItem('cave-pos-lang');
    if (location.pathname !== '/ar' && location.pathname !== '/ar.html' && saved) {
      language = /^ar(?:[-_]|$)/i.test(saved) ? 'ar' : 'en';
    }
    const theme = localStorage.getItem('cave-pos-theme');
    choice = ['light', 'dark', 'black'].includes(theme) ? theme : 'auto';
    platformDark = localStorage.getItem('cave-pos-default-dark') === 'black' ? 'black' : 'dark';
  } catch (_) { /* Storage may be unavailable; defaults still render correctly. */ }
  const systemDark = () => Boolean(window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches);
  // The theme actually shown: 'light', 'dark' or 'black'.
  const resolve = (pick, dark) => (pick === 'auto' ? (systemDark() ? dark : 'light') : pick);
  const apply = (shown) => {
    root.dataset.theme = shown === 'light' ? 'light' : 'dark';
    if (shown === 'black') root.dataset.variant = 'black'; else delete root.dataset.variant;
    root.dataset.shown = shown;
    // Browser chrome follows the resolved page, including an explicit choice
    // that differs from the device's preferred color scheme.
    const ground = { light: '#F8F8F8', dark: '#10252D', black: '#1D1D1B' }[shown];
    document.querySelectorAll('meta[name="theme-color"]').forEach(meta => {
      meta.content = ground;
    });
  };
  window.cavePosTheme = { resolve, apply };
  root.lang = language;
  root.dir = language === 'ar' ? 'rtl' : 'ltr';
  apply(resolve(choice, platformDark));
})();
