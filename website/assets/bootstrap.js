// Set direction and theme before the first paint, including private browsing.
(() => {
  let language = 'en', theme = 'light';
  try {
    const saved = localStorage.getItem('cave-pos-lang');
    language = saved && /^ar(?:[-_]|$)/i.test(saved) ? 'ar' : 'en';
    theme = localStorage.getItem('cave-pos-theme') === 'dark' ? 'dark' : 'light';
  } catch (_) { /* Storage may be unavailable; defaults still render correctly. */ }
  document.documentElement.lang = language;
  document.documentElement.dir = language === 'ar' ? 'rtl' : 'ltr';
  document.documentElement.dataset.theme = theme;
})();
