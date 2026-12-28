StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--glow', c.glow || '#ff7a1a');
  root.style.setProperty('--bg', c.bgColor || '#0e0b09');
  root.className = 'root ' + StreakUtil.statusClass(s) + (c.flicker === false ? '' : ' flicker');
  StreakUtil.applyBackground(root, c);
  var n = Math.max(1, Math.min(4, c.digits || 3));
  var str = StreakUtil.number(s);
  if (str.length > n) n = str.length;
  str = str.padStart(n, ' ');
  var html = '';
  for (var i = 0; i < n; i++) {
    var ch = str[i];
    html += '<div class="tube"><div class="ghost">8</div><div class="d">' + (ch === ' ' ? '' : ch) + '</div><div class="base"></div></div>';
  }
  document.getElementById('tubes').innerHTML = html;
  document.getElementById('cap').textContent = c.caption || 'DAY STREAK';
  document.getElementById('detail').textContent = StreakUtil.statusLine(s).toUpperCase();
});
