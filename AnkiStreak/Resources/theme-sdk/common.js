// Small helpers shared by the built-in themes. Copy freely into your own theme.
window.StreakUtil = {
  // Apply the standard background knobs (bgImage / bgOverlay) to an element.
  applyBackground: function (el, cfg) {
    if (!el) return;
    if (cfg && cfg.bgImage) {
      el.style.setProperty('--bg-image', 'url("' + cfg.bgImage + '")');
      el.style.setProperty('--bg-overlay', String(cfg.bgOverlay == null ? 0.4 : cfg.bgOverlay));
      el.classList.add('has-bg-image');
    } else {
      el.style.removeProperty('--bg-image');
      el.classList.remove('has-bg-image');
    }
  },
  statusLine: function (s) {
    if (s.ankiRunning) return 'Anki open · last read ' + new Date(s.computedAt).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
    if (s.status === 'atRisk') return 'Study today to keep it';
    if (s.status === 'broken') return 'Streak broken — start again';
    return s.todayReviews + ' reviews today';
  },
  on: function (render) {
    render(window.streak);
    window.addEventListener('streak:update', function (e) { render(e.detail); });
  }
};
