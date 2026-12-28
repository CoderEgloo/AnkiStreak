(function () {
  var pre = document.getElementById('art'), wrap = document.getElementById('artWrap');
  var badge = document.getElementById('badge'), credit = document.getElementById('credit');
  // Scale the <pre> to the panel, beside or above the badge when that keeps the art a readable size.
  // Very wide art would shrink too much, so there the badge sits on top of it instead.
  function fit(position) {
    var pad = 10, W = wrap.parentNode.clientWidth, H = wrap.parentNode.clientHeight;
    pre.style.fontSize = '10px';
    var w = pre.offsetWidth || 1, h = pre.offsetHeight || 1;
    var foot = credit.textContent ? 24 : pad;
    var full = { left: pad, right: pad, top: pad, bottom: foot };
    var scale = function (i) { return Math.min((W - i.left - i.right) / w, (H - i.top - i.bottom) / h); };
    var best = full;
    if (position !== 'center') {
      var side = position.split('-'), beside = Object.assign({}, full), stacked = Object.assign({}, full);
      beside[side[1]] = badge.offsetWidth + pad * 2;
      stacked[side[0]] = badge.offsetHeight + pad * 2;
      best = scale(beside) >= scale(stacked) ? beside : stacked;
      if (scale(best) < scale(full) * 0.6) best = full;
    }
    Object.keys(best).forEach(function (k) { wrap.style[k] = best[k] + 'px'; });
    pre.style.fontSize = (10 * scale(best)).toFixed(2) + 'px';
  }
  StreakUtil.on(function (s) {
    var c = s.config || {};
    var root = document.getElementById('root');
    root.style.setProperty('--ink', c.inkColor || '#d7d2c4');
    root.style.setProperty('--bg', c.bgColor || '#161412');
    root.style.setProperty('--accent', c.accent || '#ffb454');
    root.style.setProperty('--art-opacity', c.artOpacity == null ? 1 : c.artOpacity);
    root.style.setProperty('--num-size', (c.numberSize || 40) + 'px');
    root.className = 'root ' + StreakUtil.statusClass(s);
    StreakUtil.applyBackground(root, c);
    var art = (c.art || '').replace(/\r\n?/g, '\n').replace(/\n+$/, '');
    if (pre.textContent !== art) pre.textContent = art;
    var position = c.numberPosition || 'bottom-right';
    badge.className = 'badge ' + position;
    document.getElementById('num').textContent = StreakUtil.number(s);
    document.getElementById('cap').textContent = c.caption || 'day streak';
    var d = document.getElementById('detail');
    d.style.display = c.showDetail === false ? 'none' : '';
    d.textContent = StreakUtil.statusLine(s);
    credit.textContent = c.credit || '';
    fit(position);
  });
})();
