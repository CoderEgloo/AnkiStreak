StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.className = 'root ' + StreakUtil.statusClass(s) + ' ' + (c.mode === 'dark' ? 'dark' : 'light') + (c.showBezel === false ? '' : ' bezel');
  StreakUtil.applyBackground(root, c);
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('cap').textContent = c.caption || 'DAY STREAK';
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);
  var bars = document.getElementById('bars');
  if (c.showSparkline === false) { bars.style.display = 'none'; }
  else {
    bars.style.display = '';
    var days = (s.history || []).slice(-14), max = 1;
    days.forEach(function (d) { if (d.count > max) max = d.count; });
    bars.innerHTML = days.map(function (d) {
      return d.count ? '<i style="height:' + Math.max(8, 100 * d.count / max) + '%"></i>' : '<i class="zero"></i>';
    }).join('');
  }
  var d = s.todayDate ? new Date(s.todayDate + 'T12:00:00') : new Date();
  document.getElementById('date').textContent = d.toLocaleDateString(undefined, { weekday: 'short', day: 'numeric', month: 'short' }).toUpperCase();
  document.getElementById('best').textContent = 'BEST ' + s.longestStreak;
  StreakUtil.fit(document.getElementById('num'), [root.querySelector('.screen'), root.querySelector('.row')]);
});
