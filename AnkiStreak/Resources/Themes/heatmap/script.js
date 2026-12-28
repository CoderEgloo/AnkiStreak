StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--heat', c.color || '#3fb950');
  root.style.setProperty('--bg', c.bgColor || '#0d1117');
  root.style.setProperty('--text', c.textColor || '#e6edf3');
  root.style.setProperty('--r', (c.cellRadius == null ? 2 : c.cellRadius) + 'px');
  root.className = 'root ' + StreakUtil.statusClass(s);
  StreakUtil.applyBackground(root, c);
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('cap').textContent = c.caption || 'day streak';
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);
  StreakUtil.fit(document.getElementById('num'), root.querySelector('.left'));

  var weeks = Math.max(4, Math.min(13, c.weeks || 13));
  var hist = s.history || [];
  var max = 1; hist.forEach(function (d) { if (d.count > max) max = d.count; });
  var level = function (n) { if (!n) return 0; var q = n / max; return q > .75 ? 4 : q > .5 ? 3 : q > .25 ? 2 : 1; };
  var startMon = (c.weekStart || 'Monday') === 'Monday';
  var dow = function (iso) { var d = new Date(iso + 'T12:00:00').getDay(); return startMon ? (d + 6) % 7 : d; };

  // Columns are weeks, rows are weekdays. Pad the first column so weekdays line up, and hide cells after today.
  var days = hist.slice(-(weeks * 7));
  if (!days.length) return;
  var lead = dow(days[0].date);
  var cells = [];
  for (var i = 0; i < lead; i++) cells.push(null);
  days.forEach(function (d) { cells.push(d); });
  // Drop leading cells so we show at most `weeks` columns ending with this week.
  while (cells.length > weeks * 7) cells.shift();
  // Fill the rest of the current week with hidden cells.
  while (cells.length % 7) cells.push({ future: true });

  var grid = document.getElementById('grid'), html = '', months = '';
  var lastIso = days[days.length - 1].date, seenMonth = -1, colW = 100 / (cells.length / 7), lastLabel = -99;
  cells.forEach(function (d, i) {
    if (!d || d.future) { html += '<div class="cell future"></div>'; return; }
    var cls = 'cell l' + level(d.count) + (d.date === lastIso ? ' today' : '');
    html += '<div class="' + cls + '" title="' + d.date + ': ' + d.count + '"></div>';
    var m = new Date(d.date + 'T12:00:00').getMonth(), left = Math.floor(i / 7) * colW;
    // One label per month, and only when there's room since the last one.
    if (m !== seenMonth && i % 7 === 0) {
      seenMonth = m;
      if (left - lastLabel >= 17) {
        lastLabel = left;
        months += '<span style="left:' + left + '%">' + new Date(d.date + 'T12:00:00').toLocaleDateString(undefined, { month: 'short' }) + '</span>';
      }
    }
  });
  grid.innerHTML = html;
  document.getElementById('months').innerHTML = months;
});
