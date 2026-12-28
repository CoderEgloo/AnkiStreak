StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--link', c.linkColor || '#ffd60a');
  root.style.setProperty('--broken', c.brokenColor || '#ff453a');
  root.style.setProperty('--bg', c.bgColor || '#1c1c1e');
  root.style.setProperty('--text', c.textColor || '#fff');
  root.className = 'root ' + s.status;
  StreakUtil.applyBackground(root, c);
  document.getElementById('num').textContent = s.streak;
  document.getElementById('cap').textContent = c.caption || "don't break the chain";
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);
  var n = Math.max(7, Math.min(60, c.days || 21)), min = s.minReviews || 1;
  var days = (s.history || []).slice(-n), html = '';
  days.forEach(function (d, i) {
    var last = i === days.length - 1;
    var cls = 'link ' + (d.count >= min ? 'on' : 'off') + (last ? ' today' : '');
    html += '<div class="' + cls + '" title="' + d.date + ': ' + d.count + '"></div>';
  });
  document.getElementById('chain').innerHTML = html;
});
