StreakUtil.on(function (s) {
  var c = s.config || {};
  var card = document.getElementById('card');
  card.style.setProperty('--text', c.textColor || '#fff');
  card.style.setProperty('--accent', c.accent || '#ff9f0a');
  card.style.setProperty('--bg', c.bgColor || 'transparent');
  card.style.setProperty('--radius', (c.radius == null ? 16 : c.radius) + 'px');
  card.className = 'card ' + StreakUtil.statusClass(s);
  StreakUtil.applyBackground(card, c);
  document.getElementById('num').textContent = StreakUtil.number(s);
  document.getElementById('cap').textContent = c.caption || 'day streak';
  var d = document.getElementById('detail');
  d.style.display = c.showDetail === false ? 'none' : '';
  d.textContent = StreakUtil.statusLine(s);
  StreakUtil.fit(document.getElementById('num'), [card, card.querySelector('.row')]);
});
