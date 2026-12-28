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

  // True when the numbers can't be trusted: the last read failed, or nothing has been read yet.
  isUnavailable: function (s) { return !!s.error || s.dbReadable === false; },

  // Class for the root element: "safe" | "atRisk" | "broken" | "unavailable".
  statusClass: function (s) { return this.isUnavailable(s) ? 'unavailable' : s.status; },

  // The streak as text. A dash when no collection has ever been read, so a new user doesn't see a broken "0".
  number: function (s) { return this.isUnavailable(s) && !s.totalReviews ? '–' : String(s.streak); },

  // Time until the current Anki day ends, e.g. "4h" or "25 min". Null when that moment has passed.
  timeLeft: function (s) {
    if (!s.todayDate) return null;
    var end = new Date(s.todayDate + 'T00:00:00');
    end.setDate(end.getDate() + 1);
    end.setHours(s.rollover == null ? 4 : s.rollover);
    var min = Math.ceil((end - Date.now()) / 60000);
    if (!(min > 0)) return null;
    return min >= 60 ? Math.floor(min / 60) + 'h' : min + ' min';
  },

  statusLine: function (s) {
    if (s.error) return "Can't read Anki data. Click to fix.";
    if (s.dbReadable === false) return s.ankiRunning ? 'Quit Anki to load your streak' : 'Loading…';
    var left = this.timeLeft(s);
    if (s.ankiRunning) {
      if (s.status === 'atRisk' && left) return 'Anki open · ' + left + ' left';
      return 'Anki open · last read ' + new Date(s.computedAt).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
    }
    if (s.status === 'atRisk') {
      var more = (s.minReviews || 1) - s.todayReviews;
      if (s.todayReviews > 0 && more > 0) return more + ' more to go' + (left ? ' · ' + left + ' left' : '');
      return left ? left + ' left to keep it' : 'Study today to keep it';
    }
    if (s.status === 'broken') return s.totalReviews ? 'Study today to start again' : 'Study today to start a streak';
    return s.todayReviews + (s.todayReviews === 1 ? ' review today' : ' reviews today');
  },

  // Shrink `el`'s text (down to half size) until nothing overflows any of the given boxes.
  fit: function (el, boxes) {
    el.style.fontSize = '';
    var base = parseFloat(getComputedStyle(el).fontSize);
    var list = [].concat(boxes);
    var overflows = function () {
      return list.some(function (b) { return b.scrollWidth > b.clientWidth + 1 || b.scrollHeight > b.clientHeight + 1; });
    };
    for (var k = 0.96; k >= 0.5 && overflows(); k -= 0.04) el.style.fontSize = (base * k).toFixed(1) + 'px';
  },

  // Render now, on every update, on resize, and when the countdown text changes.
  on: function (render) {
    var self = this, shown = '';
    function draw(s) { shown = self.statusLine(s); render(s); }
    draw(window.streak);
    window.addEventListener('streak:update', function (e) { draw(e.detail); });
    window.addEventListener('resize', function () { draw(window.streak); });
    setInterval(function () { if (self.statusLine(window.streak) !== shown) draw(window.streak); }, 60000);
  }
};
