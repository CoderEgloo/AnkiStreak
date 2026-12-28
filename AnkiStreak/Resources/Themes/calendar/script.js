StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--accent', c.accent || '#ff453a');
  root.style.setProperty('--bg', c.bgColor || '#fff');
  root.style.setProperty('--text', c.textColor || '#1c1c1e');
  root.className = 'root ' + StreakUtil.statusClass(s) + ' ' + (c.markStyle || 'dot');
  StreakUtil.applyBackground(root, c);
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);

  var counts = {}; (s.history || []).forEach(function (d) { counts[d.date] = d.count; });
  var todayIso = s.todayDate || new Date().toISOString().slice(0, 10);
  var today = new Date(todayIso + 'T12:00:00');
  var y = today.getFullYear(), m = today.getMonth();
  // A four-digit streak needs the room, so the year gives way.
  document.getElementById('month').textContent = today.toLocaleDateString(undefined, s.streak > 999 ? { month: 'long' } : { month: 'long', year: 'numeric' });

  var startMon = (c.weekStart || 'Monday') === 'Monday';
  var names = startMon ? ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'] : ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
  document.getElementById('dow').innerHTML = names.map(function (n) { return '<div>' + n + '</div>'; }).join('');

  var first = new Date(y, m, 1), lead = first.getDay(); if (startMon) lead = (lead + 6) % 7;
  var daysInMonth = new Date(y, m + 1, 0).getDate();
  var min = s.minReviews || 1, html = '';
  for (var i = 0; i < lead; i++) html += '<div class="d pad"></div>';
  for (var d = 1; d <= daysInMonth; d++) {
    var iso = y + '-' + String(m + 1).padStart(2, '0') + '-' + String(d).padStart(2, '0');
    var n = counts[iso] || 0, cls = 'd';
    if (iso > todayIso) cls += ' future';
    if (iso === todayIso) cls += ' today';
    if (n >= min) cls += ' hit';
    html += '<div class="' + cls + '">' + d + (c.showCounts && n ? '<span class="n">' + n + '</span>' : '') + '</div>';
  }
  document.getElementById('days').innerHTML = html;
});
