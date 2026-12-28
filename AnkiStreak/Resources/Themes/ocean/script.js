StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--sky', c.skyColor || '#0b2a4a');
  root.style.setProperty('--sea', c.seaColor || '#1fb6a6');
  root.style.setProperty('--speed', c.waveSpeed == null ? 1 : c.waveSpeed);
  root.style.setProperty('--wave-h', c.waveHeight == null ? 1 : c.waveHeight);
  root.className = 'root ' + StreakUtil.statusClass(s);
  StreakUtil.applyBackground(root, c);
  document.getElementById('emoji').style.display = c.showEmoji === false ? 'none' : '';
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('cap').textContent = c.caption || 'day streak';
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);
});
