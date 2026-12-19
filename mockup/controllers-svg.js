/* =====================================================================
   ExonCore — Kontrolcü Şemaları
   controllers-svg.js : Modern Gamepad, Klasik Atari/Arcade Paneli ve
   TV Box Kumandası için tuş bazlı adreslenebilir inline SVG şablonları.
   Her tuş: <g class="cbtn" id="btn-{id}" data-button="{id}">
              .shape (gövde)  .ring (atama halkası)  .lbl (etiket)
   ===================================================================== */
(function () {
  'use strict';
  var EC = (window.ExonCore = window.ExonCore || {});

  function circleBtn(id, cx, cy, r, label, fs) {
    return '<g class="cbtn" id="btn-' + id + '" data-button="' + id + '">' +
      '<circle class="ring" cx="' + cx + '" cy="' + cy + '" r="' + (r + 5) + '"/>' +
      '<circle class="shape" cx="' + cx + '" cy="' + cy + '" r="' + r + '"/>' +
      (label ? '<text class="lbl" x="' + cx + '" y="' + cy + '"' + (fs ? ' style="font-size:' + fs + 'px"' : '') + '>' + label + '</text>' : '') +
      '</g>';
  }
  function rectBtn(id, x, y, w, h, rx, label, fs) {
    return '<g class="cbtn" id="btn-' + id + '" data-button="' + id + '">' +
      '<rect class="ring" x="' + (x - 4) + '" y="' + (y - 4) + '" width="' + (w + 8) + '" height="' + (h + 8) + '" rx="' + (rx + 4) + '"/>' +
      '<rect class="shape" x="' + x + '" y="' + y + '" width="' + w + '" height="' + h + '" rx="' + rx + '"/>' +
      (label ? '<text class="lbl" x="' + (x + w / 2) + '" y="' + (y + h / 2) + '"' + (fs ? ' style="font-size:' + fs + 'px"' : '') + '>' + label + '</text>' : '') +
      '</g>';
  }
  function pathBtn(id, d, lx, ly, label, arrow) {
    return '<g class="cbtn" id="btn-' + id + '" data-button="' + id + '">' +
      '<path class="ring" d="' + d + '"/>' +
      '<path class="shape" d="' + d + '"/>' +
      (arrow ? '<path class="lbl" d="' + arrow + '" style="stroke:none"/>' : '') +
      (label ? '<text class="lbl" x="' + lx + '" y="' + ly + '">' + label + '</text>' : '') +
      '</g>';
  }
  function tri(cx, cy, dir, s) {
    s = s || 6;
    if (dir === 'up') return 'M' + cx + ' ' + (cy - s) + ' L' + (cx + s) + ' ' + (cy + s * 0.7) + ' L' + (cx - s) + ' ' + (cy + s * 0.7) + ' Z';
    if (dir === 'down') return 'M' + cx + ' ' + (cy + s) + ' L' + (cx + s) + ' ' + (cy - s * 0.7) + ' L' + (cx - s) + ' ' + (cy - s * 0.7) + ' Z';
    if (dir === 'left') return 'M' + (cx - s) + ' ' + cy + ' L' + (cx + s * 0.7) + ' ' + (cy - s) + ' L' + (cx + s * 0.7) + ' ' + (cy + s) + ' Z';
    return 'M' + (cx + s) + ' ' + cy + ' L' + (cx - s * 0.7) + ' ' + (cy - s) + ' L' + (cx - s * 0.7) + ' ' + (cy + s) + ' Z';
  }

  /* ------------------------------------------------------------------
     MODERN GAMEPAD
     ------------------------------------------------------------------ */
  function modern(extraClass) {
    var o = '<svg class="cdiag ' + (extraClass || '') + '" viewBox="0 0 640 400" xmlns="http://www.w3.org/2000/svg" aria-label="Modern Gamepad şeması">';
    // Tetikler ve omuzlar (gövdenin arkasında)
    o += rectBtn('l2', 168, 26, 86, 30, 9, 'L2');
    o += rectBtn('r2', 386, 26, 86, 30, 9, 'R2');
    o += rectBtn('l1', 146, 62, 118, 22, 10, 'L1', 11);
    o += rectBtn('r1', 376, 62, 118, 22, 10, 'R1', 11);
    // Gövde
    o += '<path class="body" d="M170 90 C 120 90 96 110 82 150 L 42 292 C 30 336 52 372 92 372 C 122 372 138 352 162 322 L 192 286 L 448 286 L 478 322 C 502 352 518 372 548 372 C 588 372 610 336 598 292 L 558 150 C 544 110 520 90 470 90 C 420 90 402 102 320 102 C 238 102 220 90 170 90 Z"/>';
    o += '<path class="detail" d="M210 286 C 230 240 262 222 320 222 C 378 222 410 240 430 286"/>';
    o += '<circle class="detail" cx="190" cy="168" r="44"/><circle class="detail" cx="390" cy="246" r="40"/>';
    o += '<circle class="detail" cx="470" cy="170" r="58"/><circle class="detail" cx="250" cy="246" r="44"/>';
    // Sol analog
    o += '<g class="cbtn" id="btn-ls" data-button="ls"><circle class="ring" cx="190" cy="168" r="39"/><circle class="shape" cx="190" cy="168" r="34"/><circle cx="190" cy="168" r="22" fill="none" stroke="#3A4250" stroke-width="1.5" pointer-events="none"/><text class="lbl" x="190" y="168">LS</text></g>';
    // D-Pad
    o += '<rect x="238" y="234" width="24" height="24" fill="#232830" pointer-events="none"/>';
    o += pathBtn('up', 'M238 206 h24 v28 h-24 Z', 0, 0, '', tri(250, 220, 'up', 5));
    o += pathBtn('down', 'M238 258 h24 v28 h-24 Z', 0, 0, '', tri(250, 272, 'down', 5));
    o += pathBtn('left', 'M210 234 h28 v24 h-28 Z', 0, 0, '', tri(224, 246, 'left', 5));
    o += pathBtn('right', 'M262 234 h28 v24 h-28 Z', 0, 0, '', tri(276, 246, 'right', 5));
    // Yüz tuşları
    o += circleBtn('y', 470, 134, 17, 'Y');
    o += circleBtn('a', 470, 206, 17, 'A');
    o += circleBtn('x', 434, 170, 17, 'X');
    o += circleBtn('b', 506, 170, 17, 'B');
    // Sağ analog
    o += '<g class="cbtn" id="btn-rs" data-button="rs"><circle class="ring" cx="390" cy="246" r="35"/><circle class="shape" cx="390" cy="246" r="30"/><circle cx="390" cy="246" r="19" fill="none" stroke="#3A4250" stroke-width="1.5" pointer-events="none"/><text class="lbl" x="390" y="246">RS</text></g>';
    // Orta tuşlar
    o += rectBtn('select', 272, 152, 34, 15, 7, 'SEL', 8);
    o += rectBtn('start', 334, 152, 34, 15, 7, 'STA', 8);
    o += circleBtn('home', 320, 122, 13, 'H', 11);
    o += '<text class="cap" x="320" y="196" text-anchor="middle">EXONCORE</text>';
    o += '</svg>';
    return o;
  }

  /* ------------------------------------------------------------------
     KLASİK ATARİ / ARCADE PANELİ
     ------------------------------------------------------------------ */
  function arcade(extraClass) {
    var o = '<svg class="cdiag ' + (extraClass || '') + '" viewBox="0 0 640 400" xmlns="http://www.w3.org/2000/svg" aria-label="Arcade panel şeması">';
    o += '<path class="body" d="M40 92 L600 92 L620 116 L620 336 Q620 352 604 352 L36 352 Q20 352 20 336 L20 116 Z"/>';
    o += '<path class="detail" d="M20 116 L620 116"/><path class="detail" d="M36 334 L604 334"/>';
    o += '<text class="cap" x="44" y="110">PLAYER 1</text>';
    // Joystick kapısı
    o += '<circle class="detail" cx="150" cy="226" r="74"/>';
    o += '<rect x="112" y="188" width="76" height="76" rx="6" fill="none" stroke="#2E3540" stroke-width="1.5" transform="rotate(45 150 226)"/>';
    // Yön bölgeleri
    o += pathBtn('up', 'M122 140 L178 140 L164 176 L136 176 Z', 0, 0, '', tri(150, 156, 'up', 6));
    o += pathBtn('down', 'M136 276 L164 276 L178 312 L122 312 Z', 0, 0, '', tri(150, 296, 'down', 6));
    o += pathBtn('left', 'M64 198 L100 212 L100 240 L64 254 Z', 0, 0, '', tri(80, 226, 'left', 6));
    o += pathBtn('right', 'M200 212 L236 198 L236 254 L200 240 Z', 0, 0, '', tri(220, 226, 'right', 6));
    // Çubuk ve top
    o += '<circle cx="150" cy="226" r="20" fill="#1C2026" stroke="#3A4250" stroke-width="1.5" pointer-events="none"/>';
    o += '<rect x="146" y="196" width="8" height="30" rx="3" fill="#2A303A" pointer-events="none"/>';
    o += '<circle cx="150" cy="192" r="22" fill="#2A303A" stroke="#4A5363" stroke-width="1.6" pointer-events="none"/>';
    o += '<circle cx="143" cy="185" r="6" fill="#3A4250" pointer-events="none"/>';
    // 6 tuş (dövüş düzeni, hafif kavisli)
    o += circleBtn('b1', 318, 196, 25, '1', 14);
    o += circleBtn('b2', 386, 182, 25, '2', 14);
    o += circleBtn('b3', 454, 182, 25, '3', 14);
    o += circleBtn('b4', 318, 268, 25, '4', 14);
    o += circleBtn('b5', 386, 254, 25, '5', 14);
    o += circleBtn('b6', 454, 254, 25, '6', 14);
    o += '<text class="cap" x="320" y="324">AKSİYON TUŞLARI</text>';
    // Jeton ve başlat
    o += rectBtn('coin', 520, 148, 74, 30, 6, 'COIN', 10);
    o += rectBtn('start', 520, 196, 74, 30, 6, '1P START', 9);
    o += '<rect x="528" y="246" width="58" height="62" rx="4" fill="none" stroke="#2E3540" stroke-width="1.5"/>';
    o += '<rect x="552" y="256" width="10" height="42" rx="2" fill="#14171C" stroke="#2E3540"/>';
    o += '<text class="cap" x="557" y="324" text-anchor="middle">JETON</text>';
    o += '</svg>';
    return o;
  }

  /* ------------------------------------------------------------------
     TV BOX KUMANDASI
     ------------------------------------------------------------------ */
  function remote(extraClass) {
    var cx = 120, cy = 172;
    var o = '<svg class="cdiag ' + (extraClass || '') + '" viewBox="0 0 240 520" xmlns="http://www.w3.org/2000/svg" aria-label="TV kumandası şeması">';
    o += '<rect class="body" x="56" y="18" width="128" height="484" rx="44"/>';
    o += '<circle cx="120" cy="40" r="3" fill="#10B981" opacity=".6"/>';
    o += circleBtn('power', 120, 70, 12, 'GÜÇ', 7);
    // D-Pad halkası
    o += '<circle class="detail" cx="' + cx + '" cy="' + cy + '" r="56"/>';
    o += pathBtn('up', 'M83.23 135.23 A52 52 0 0 1 156.77 135.23 L138.38 153.62 A26 26 0 0 0 101.62 153.62 Z', 0, 0, '', tri(120, 142, 'up', 5));
    o += pathBtn('right', 'M156.77 135.23 A52 52 0 0 1 156.77 208.77 L138.38 190.38 A26 26 0 0 0 138.38 153.62 Z', 0, 0, '', tri(150, 172, 'right', 5));
    o += pathBtn('down', 'M156.77 208.77 A52 52 0 0 1 83.23 208.77 L101.62 190.38 A26 26 0 0 0 138.38 190.38 Z', 0, 0, '', tri(120, 202, 'down', 5));
    o += pathBtn('left', 'M83.23 208.77 A52 52 0 0 1 83.23 135.23 L101.62 153.62 A26 26 0 0 0 101.62 190.38 Z', 0, 0, '', tri(90, 172, 'left', 5));
    o += circleBtn('ok', cx, cy, 22, 'OK', 11);
    // Gezinti tuşları
    o += circleBtn('back', 88, 256, 15, 'GERİ', 7);
    o += circleBtn('home', 152, 256, 15, 'ANA', 7);
    o += circleBtn('menu', 88, 302, 15, 'MENÜ', 7);
    o += circleBtn('play', 152, 302, 15, 'OYN', 7);
    // Ses
    o += '<rect x="102" y="336" width="36" height="96" rx="18" fill="none" stroke="#2E3540" stroke-width="1.5"/>';
    o += rectBtn('volup', 106, 340, 28, 42, 14, '+', 14);
    o += rectBtn('voldown', 106, 386, 28, 42, 14, '-', 16);
    o += '<text class="cap" x="120" y="470" text-anchor="middle" style="font-size:9px">EXONCORE</text>';
    o += '</svg>';
    return o;
  }

  function forMode(mode, extraClass) {
    if (mode === 'arcade') return arcade(extraClass);
    if (mode === 'remote') return remote(extraClass);
    return modern(extraClass);
  }

  EC.svg = { modern: modern, arcade: arcade, remote: remote, forMode: forMode };
})();
