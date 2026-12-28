// `s` is window.streak — see README "Data available to the page".
// This runs once at load and again on every 'streak:update' (new data, knob changed, …).
StreakUtil.on(function (s) {
  var c = s.config || {};                       // your knobs from theme.json
  var root = document.getElementById('root');
  root.style.setProperty('--accent', c.accent || '#ff9f0a');
  root.style.setProperty('--bg', c.bgColor || '#1c1c1e');
  root.className = 'root ' + s.status;          // safe | atRisk | broken
  StreakUtil.applyBackground(root, c);          // bgImage / bgOverlay knobs

  document.getElementById('num').textContent = s.streak;
  document.getElementById('cap').textContent = c.caption || 'day streak';
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);
});
