(function () {
  var canvas = document.getElementById('rain'), ctx = canvas.getContext('2d');
  var cfg = {}, cols = [], fontSize = 13, w = 0, h = 0, last = 0, running = false, animated = true, color = '#00ff41';
  var sets = {
    katakana: 'ｱｲｳｴｵｶｷｸｹｺｻｼｽｾｿﾀﾁﾂﾃﾄﾅﾆﾇﾈﾉﾊﾋﾌﾍﾎﾏﾐﾑﾒﾓﾔﾕﾖﾗﾘﾙﾚﾛﾜﾝ0123456789',
    binary: '01', hex: '0123456789ABCDEF', latin: 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
  };
  function hexToRgb(hex) {
    var m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})/i.exec(hex || '#00ff41');
    return m ? [parseInt(m[1], 16), parseInt(m[2], 16), parseInt(m[3], 16)] : [0, 255, 65];
  }
  function resize() {
    var dpr = window.devicePixelRatio || 1;
    w = canvas.clientWidth; h = canvas.clientHeight;
    canvas.width = w * dpr; canvas.height = h * dpr;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    var n = Math.floor(w / fontSize);
    cols = [];
    for (var i = 0; i < n; i++) cols.push({ y: Math.random() * -h, v: 0.6 + Math.random() * 0.8 });
    ctx.fillStyle = '#000'; ctx.fillRect(0, 0, w, h);
  }
  var still = false, drawn = false;
  function frame(t) {
    if (!running) return;
    if (!still) requestAnimationFrame(frame);
    var speed = cfg.speed == null ? 1 : cfg.speed;
    var dt = Math.min(50, t - last); last = t;
    if (dt <= 0) return;
    var rgb = hexToRgb(color);
    var density = cfg.density == null ? 1 : cfg.density;
    ctx.fillStyle = 'rgba(0,0,0,' + (0.06 + 0.06 / density) + ')';
    ctx.fillRect(0, 0, w, h);
    ctx.font = fontSize + 'px "SF Mono", Menlo, monospace';
    var chars = sets[cfg.charset] || sets.katakana;
    for (var i = 0; i < cols.length; i++) {
      if (Math.random() > density * 0.9) continue;
      var c = cols[i];
      var ch = chars[Math.floor(Math.random() * chars.length)];
      ctx.fillStyle = 'rgb(' + rgb.join(',') + ')';
      ctx.fillText(ch, i * fontSize, c.y);
      ctx.fillStyle = 'rgba(255,255,255,.85)';
      if (Math.random() < 0.08) ctx.fillText(ch, i * fontSize, c.y);
      c.y += fontSize * c.v * speed * (dt / 33);
      if (c.y > h + fontSize * 4 && Math.random() > 0.97) { c.y = -fontSize * Math.random() * 10; c.v = 0.6 + Math.random() * 0.8; }
    }
  }
  document.addEventListener('visibilitychange', function () {
    setRunning(animated && !document.hidden);
  });
  window.addEventListener('resize', function () { resize(); drawStill(); });
  resize();

  function setRunning(on) {
    if (on === running) return;
    running = on;
    if (on) { last = performance.now(); requestAnimationFrame(frame); }
  }
  // A dense still frame: shown when animation is off, and before the first animated frame arrives.
  function drawStill() {
    var was = running;
    ctx.fillStyle = '#000'; ctx.fillRect(0, 0, w, h);
    running = true; still = true;
    for (var i = 0; i < 40; i++) frame(last + 33);
    still = false; running = was;
  }
  StreakUtil.on(function (s) {
    cfg = s.config || {};
    var state = StreakUtil.statusClass(s);
    var next = state === 'atRisk' ? '#ffb000' : state === 'broken' ? '#ff5a4d' : (cfg.rainColor || '#00ff41');
    var restyled = next !== color || !drawn;
    color = next;
    animated = !(s.panel && s.panel.animated === false);
    setRunning(animated && !document.hidden);
    if (restyled || !running) { drawStill(); drawn = true; }
    var root = document.getElementById('root');
    root.style.setProperty('--c', color);
    root.className = 'root ' + StreakUtil.statusClass(s) + (cfg.glow === false ? '' : ' glow');
    StreakUtil.applyBackground(root, cfg);
    document.getElementById('num').textContent = StreakUtil.number(s).padStart(2, '0');
    document.getElementById('cap').textContent = cfg.caption || 'DAY STREAK';
    document.getElementById('detail').textContent = StreakUtil.statusLine(s).toUpperCase();
  });
})();
