// AnkiStreak theme SDK — mock data for developing a theme in a normal browser.
// Include it from your theme:  <script src="../_sdk/streak-mock.js"></script>
// Inside the app `window.streak` is already defined, so this file does nothing there.
(function () {
  if (window.streak) return;
  var today = new Date();
  var history = [];
  for (var i = 90; i >= 0; i--) {
    var d = new Date(today); d.setDate(today.getDate() - i);
    var iso = d.toISOString().slice(0, 10);
    var count = (i % 7 === 3) ? 0 : Math.floor(20 + 60 * Math.abs(Math.sin(i)));
    history.push({ date: iso, count: count });
  }
  window.streak = {
    streak: 12, longestStreak: 31, todayReviews: 42, totalReviews: 4821,
    lastStudied: today.toISOString().slice(0, 10), status: 'safe',
    ankiRunning: false, computedAt: today.toISOString(), rollover: 4, minReviews: 1,
    history: history, todayDate: today.toISOString().slice(0, 10),
    config: {}, theme: { id: 'mock', name: 'Mock' }, panel: { width: 280, height: 140, locked: true, layer: 'desktop' }
  };
  // Pull knob defaults from theme.json so the mock looks like the real thing.
  try {
    fetch('theme.json').then(function (r) { return r.json(); }).then(function (m) {
      (m.knobs || []).forEach(function (k) { if (k.default !== undefined) window.streak.config[k.key] = k.default; });
      window.dispatchEvent(new CustomEvent('streak:update', { detail: window.streak }));
    }).catch(function () {});
  } catch (e) {}
  // Cycle through statuses so designers see every state.
  var states = ['safe', 'atRisk', 'broken'];
  var n = 0;
  setInterval(function () {
    n++;
    window.streak.status = states[n % 3];
    window.streak.streak = window.streak.status === 'broken' ? 0 : 12;
    window.streak.todayReviews = window.streak.status === 'safe' ? 42 : 0;
    window.dispatchEvent(new CustomEvent('streak:update', { detail: window.streak }));
  }, 4000);
})();
