(function () {
  var pre = document.getElementById('art'), wrap = document.getElementById('artWrap');
  // Scale the <pre> so the whole block fits inside the panel, whatever its size.
  function fit() {
    pre.style.fontSize = '10px';
    var w = pre.scrollWidth || 1, h = pre.scrollHeight || 1;
    var scale = Math.min(wrap.clientWidth / w, wrap.clientHeight / h);
    pre.style.fontSize = (10 * scale).toFixed(2) + 'px';
  }
  window.addEventListener('resize', fit);
  StreakUtil.on(function (s) {
    var c = s.config || {};
    var root = document.getElementById('root');
    root.style.setProperty('--ink', c.inkColor || '#d7d2c4');
    root.style.setProperty('--bg', c.bgColor || '#161412');
    root.style.setProperty('--accent', c.accent || '#ffb454');
    root.style.setProperty('--art-opacity', c.artOpacity == null ? 1 : c.artOpacity);
    root.style.setProperty('--num-size', (c.numberSize || 40) + 'px');
    root.className = 'root ' + s.status;
    StreakUtil.applyBackground(root, c);
    var art = (c.art || '').replace(/\r\n?/g, '\n').replace(/\n+$/, '');
    if (pre.textContent !== art) pre.textContent = art;
    fit();
    document.getElementById('badge').className = 'badge ' + (c.numberPosition || 'bottom-right');
    document.getElementById('num').textContent = s.streak;
    document.getElementById('cap').textContent = c.caption || 'day streak';
    var d = document.getElementById('detail');
    d.style.display = c.showDetail === false ? 'none' : '';
    d.textContent = StreakUtil.statusLine(s);
    document.getElementById('credit').textContent = c.credit || '';
  });
})();
