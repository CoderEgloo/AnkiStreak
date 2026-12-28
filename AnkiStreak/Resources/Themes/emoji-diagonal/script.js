(function () {
  var lastKey = '';
  function buildPattern(emojis, size, rootW, rootH) {
    var key = emojis.join('') + size + rootW + rootH;
    if (key === lastKey) return;
    lastKey = key;
    var pattern = document.getElementById('pattern');
    pattern.innerHTML = '';
    var rows = Math.ceil((rootH * 2.4) / (size + 6)) + 2;
    var perRow = Math.ceil((rootW * 2.4) / (size + 10)) + 4;
    for (var r = 0; r < rows; r++) {
      var row = document.createElement('div'); row.className = 'row';
      var txt = '';
      for (var i = 0; i < perRow; i++) txt += '<span>' + emojis[(i + r) % emojis.length] + '</span>';
      row.innerHTML = txt;
      pattern.appendChild(row);
    }
  }
  StreakUtil.on(function (s) {
    var c = s.config || {};
    var root = document.getElementById('root');
    var emojis = (c.emojis && c.emojis.length) ? c.emojis : ['🔥'];
    var size = c.emojiSize == null ? 22 : c.emojiSize;
    root.style.setProperty('--tilt', (c.tilt == null ? -18 : c.tilt) + 'deg');
    root.style.setProperty('--emoji-size', size + 'px');
    root.style.setProperty('--pat-opacity', c.patternOpacity == null ? 0.35 : c.patternOpacity);
    root.style.setProperty('--bg', c.bgColor || '#1c1c1e');
    root.style.setProperty('--text', c.textColor || '#fff');
    root.className = 'root ' + StreakUtil.statusClass(s) + (c.drift === false ? '' : ' drift');
    StreakUtil.applyBackground(root, c);
    buildPattern(emojis, size, root.clientWidth, root.clientHeight);
    document.getElementById('num').textContent = StreakUtil.number(s);
    document.getElementById('cap').textContent = c.caption || 'day streak';
    document.getElementById('detail').textContent = StreakUtil.statusLine(s);
  });
})();
