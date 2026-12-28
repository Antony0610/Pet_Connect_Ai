(function () {
  try {
    var saved = localStorage.getItem('petconnect_theme');
    var theme = saved === 'dark' || saved === 'light' ? saved : 'light';
    document.documentElement.setAttribute('data-theme', theme);
    var meta = document.querySelector('meta[name="theme-color"]');
    if (meta) {
      meta.setAttribute('content', theme === 'dark' ? '#0E1210' : '#F6F3EC');
    }
  } catch (e) {
    // Ignore storage access errors in restricted browsing contexts.
  }
})();
