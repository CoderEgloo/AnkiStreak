StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--neon1', c.neon1 || '#ff2bd6');
  root.style.setProperty('--neon2', c.neon2 || '#2bf0ff');
  var speed = c.gridSpeed == null ? 1 : c.gridSpeed;
  root.style.setProperty('--speed', speed);
  root.style.setProperty('--play', speed === 0 ? 'paused' : 'running');
  root.className = 'root ' + StreakUtil.statusClass(s) + (c.scanlines === false ? '' : ' scanlines') + (c.showSun === false ? '' : ' sun-on');
  StreakUtil.applyBackground(root, c);
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('cap').textContent = c.caption || 'DAY STREAK';
  document.getElementById('detail').textContent = StreakUtil.statusLine(s).toUpperCase();
});
