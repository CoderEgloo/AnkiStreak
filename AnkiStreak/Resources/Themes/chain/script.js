StreakUtil.on(function (s) {
  var c = s.config || {};
  var root = document.getElementById('root');
  root.style.setProperty('--link', c.linkColor || '#ffd60a');
  root.style.setProperty('--broken', c.brokenColor || '#ff453a');
  root.style.setProperty('--bg', c.bgColor || '#1c1c1e');
  root.style.setProperty('--text', c.textColor || '#fff');
  root.className = 'root ' + StreakUtil.statusClass(s);
  StreakUtil.applyBackground(root, c);
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('cap').textContent = c.caption || "don't break the chain";
  document.getElementById('detail').textContent = StreakUtil.statusLine(s);
  var n = Math.max(7, Math.min(60, c.days || 21)), min = s.minReviews || 1;
  var days = (s.history || []).slice(-n);
  var box = document.getElementById('chain'), w = box.clientWidth, cy = 14;
  var pitch = w / (days.length + 0.6), html = '';
  // One link per day, alternating face-on rings and edge-on links, ending with today as a ring.
  days.forEach(function (d, i) {
    var fromEnd = days.length - 1 - i, today = fromEnd === 0;
    var cx = pitch * (i + 0.8), half = pitch * (d.count >= min || today ? 0.72 : 0.42), x0 = cx - half, x1 = cx + half, r = Math.min(7, half);
    var left = 'M' + (cx - 2) + ' ' + (cy - 7) + 'H' + (x0 + r) + 'A' + r + ' 7 0 0 0 ' + (x0 + r) + ' ' + (cy + 7) + 'H' + (cx - 2);
    var right = 'M' + (cx + 2) + ' ' + (cy - 7) + 'H' + (x1 - r) + 'A' + r + ' 7 0 0 1 ' + (x1 - r) + ' ' + (cy + 7) + 'H' + (cx + 2);
    if (d.count >= min) {
      if (fromEnd % 2 === 0) html += '<rect class="ring' + (today ? ' today' : '') + '" x="' + x0 + '" y="' + (cy - 7) + '" width="' + 2 * half + '" height="14" rx="' + r + '"/>';
      else html += '<rect class="side" x="' + x0 + '" y="' + (cy - 2) + '" width="' + 2 * half + '" height="4" rx="2"/>';
    } else if (today) {
      if (s.status === 'atRisk') html += '<path class="open" d="' + left + '"/>';   // waiting to be closed
    } else {
      html += '<path class="snapped" d="' + left + '" transform="rotate(-14 ' + x0 + ' ' + cy + ')"/>' +
              '<path class="snapped" d="' + right + '" transform="rotate(-14 ' + x1 + ' ' + cy + ')"/>';
    }
  });
  box.innerHTML = '<svg>' + html + '</svg>';
});
