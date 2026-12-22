'use strict';

/* =========================================================================
   Slapstick - rendering: arena, world, HUD, banners
   ========================================================================= */

Object.assign(Game.prototype, {
  render() {
    const g = ctx;
    g.setTransform(viewScale, 0, 0, viewScale, 0, 0);
    this.drawBackground(g);

    g.save();
    if (this.shakeMag > 0 && this.shakeTime > 0) {
      g.translate(rand(-this.shakeMag, this.shakeMag) * 0.5, rand(-this.shakeMag, this.shakeMag) * 0.5);
    }
    this.drawArena(g);
    this.drawShadows(g);
    this.drawPickups(g);
    this.drawGroundWeapons(g);
    this.drawProjectiles(g);
    this.drawHazard(g);
    this.p1.draw(g);
    this.p2.draw(g);
    this.particles.draw(g);
    g.restore();

    if (this.phase !== 'menu') {
      this.drawHUD(g);
      this.drawBanner(g);
    }
  },

  drawBackground(g) {
    const sky = g.createLinearGradient(0, 0, 0, H);
    sky.addColorStop(0, '#0d1526');
    sky.addColorStop(0.55, '#0a1120');
    sky.addColorStop(1, '#060a12');
    g.fillStyle = sky;
    g.fillRect(0, 0, W, H);

    const glow = g.createRadialGradient(W / 2, 120, 40, W / 2, 120, 720);
    glow.addColorStop(0, 'rgba(90,140,255,0.18)');
    glow.addColorStop(0.45, 'rgba(60,90,180,0.06)');
    glow.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = glow;
    g.fillRect(0, 0, W, H);

    /* light beams from the rig */
    for (const dir of [-1, 1]) {
      const beam = g.createLinearGradient(W / 2, 0, W / 2 + dir * 420, GROUND_Y);
      beam.addColorStop(0, 'rgba(120,170,255,0.13)');
      beam.addColorStop(1, 'rgba(120,170,255,0)');
      g.fillStyle = beam;
      g.beginPath();
      g.moveTo(W / 2 + dir * 90, -30);
      g.lineTo(W / 2 + dir * 210, -30);
      g.lineTo(W / 2 + dir * 640, GROUND_Y);
      g.lineTo(W / 2 + dir * 200, GROUND_Y);
      g.closePath();
      g.fill();
    }

    /* back stand */
    g.fillStyle = 'rgba(13,19,32,0.95)';
    g.fillRect(0, 150, W, 96);
    for (let i = 0; i < 44; i++) {
      const x = 16 + i * 29;
      const bob = Math.sin(i * 2.7) * 5;
      g.fillStyle = 'rgba(34,46,72,0.55)';
      g.beginPath();
      g.arc(x, 182 + bob, 7, 0, TAU);
      g.fill();
      g.fillRect(x - 9, 190 + bob, 18, 56);
    }
    const standEdge = g.createLinearGradient(0, 246, 0, 292);
    standEdge.addColorStop(0, 'rgba(90,130,220,0.22)');
    standEdge.addColorStop(1, 'rgba(90,130,220,0)');
    g.fillStyle = standEdge;
    g.fillRect(0, 246, W, 46);

    g.strokeStyle = 'rgba(120,160,255,0.05)';
    g.lineWidth = 1;
    for (let x = -H; x < W; x += 64) {
      g.beginPath();
      g.moveTo(x, 0);
      g.lineTo(x + 300, H);
      g.stroke();
    }
  },

  drawArena(g) {
    /* floor */
    const floor = g.createLinearGradient(0, GROUND_Y, 0, H);
    floor.addColorStop(0, '#1d2740');
    floor.addColorStop(0.15, '#151d2e');
    floor.addColorStop(1, '#0a0e18');
    g.fillStyle = floor;
    g.fillRect(0, GROUND_Y, W, H - GROUND_Y);

    g.strokeStyle = 'rgba(140,180,255,0.10)';
    g.lineWidth = 1;
    for (let x = 40; x < W; x += 80) {
      g.beginPath();
      g.moveTo(x, GROUND_Y);
      g.lineTo(x - 40, H);
      g.stroke();
    }

    g.strokeStyle = 'rgba(150,200,255,0.85)';
    g.lineWidth = 3;
    g.beginPath();
    g.moveTo(0, GROUND_Y);
    g.lineTo(W, GROUND_Y);
    g.stroke();
    g.strokeStyle = 'rgba(120,200,255,0.18)';
    g.lineWidth = 14;
    g.beginPath();
    g.moveTo(0, GROUND_Y);
    g.lineTo(W, GROUND_Y);
    g.stroke();

    /* side walls */
    for (const side of [0, 1]) {
      const x = side === 0 ? 0 : W - WALL_L;
      const grad = g.createLinearGradient(x, 0, x + WALL_L, 0);
      grad.addColorStop(side === 0 ? 0 : 1, 'rgba(90,130,220,0.30)');
      grad.addColorStop(side === 0 ? 1 : 0, 'rgba(30,44,74,0.75)');
      g.fillStyle = grad;
      g.fillRect(x, 0, WALL_L, GROUND_Y);

      g.strokeStyle = 'rgba(150,200,255,0.35)';
      g.lineWidth = 2;
      g.beginPath();
      g.moveTo(side === 0 ? WALL_L : W - WALL_L, 0);
      g.lineTo(side === 0 ? WALL_L : W - WALL_L, GROUND_Y);
      g.stroke();

      g.strokeStyle = 'rgba(255,209,102,0.20)';
      g.lineWidth = 3;
      for (let y = GROUND_Y - 20; y > 40; y -= 42) {
        g.beginPath();
        g.moveTo(x + 4, y);
        g.lineTo(x + WALL_L - 4, y - 18);
        g.stroke();
      }
    }

    /* platforms */
    for (const p of this.platforms) {
      const grad = g.createLinearGradient(0, p.y, 0, p.y + 18);
      grad.addColorStop(0, '#2b3a58');
      grad.addColorStop(1, '#131b2b');
      g.fillStyle = grad;
      g.beginPath();
      g.roundRect(p.x, p.y, p.w, 16, 6);
      g.fill();

      g.strokeStyle = 'rgba(150,200,255,0.7)';
      g.lineWidth = 2;
      g.beginPath();
      g.moveTo(p.x + 6, p.y + 1);
      g.lineTo(p.x + p.w - 6, p.y + 1);
      g.stroke();

      g.fillStyle = 'rgba(120,160,255,0.10)';
      g.fillRect(p.x + 14, p.y + 16, p.w - 28, 4);
    }
  },

  drawShadows(g) {
    for (const f of [this.p1, this.p2]) {
      const sy = this.surfaceY(f.x, f.y);
      const height = clamp(sy - f.y, 0, 240);
      const alpha = clamp(0.34 - height / 700, 0.06, 0.34);
      const width = clamp(34 - height / 12, 14, 34);
      g.globalAlpha = alpha;
      g.fillStyle = '#000000';
      g.beginPath();
      g.ellipse(f.x, sy + 3, width, 7, 0, 0, TAU);
      g.fill();
    }
    g.globalAlpha = 1;
  },

  drawPickups(g) {
    for (const p of this.pickups) {
      const y = p.y - 26 + Math.sin(p.bob) * 4;
      const color = p.type === 'shield' ? '#7fd4ff' : p.type === 'boost' ? '#ff9a4d' : '#58e08a';
      g.save();
      g.globalAlpha = 0.22;
      g.fillStyle = color;
      g.beginPath();
      g.arc(p.x, y, 20, 0, TAU);
      g.fill();
      g.globalAlpha = 1;
      g.strokeStyle = color;
      g.lineWidth = 2;
      g.beginPath();
      g.arc(p.x, y, 20, 0, TAU);
      g.stroke();

      g.fillStyle = color;
      g.strokeStyle = color;
      if (p.type === 'shield') {
        g.beginPath();
        g.moveTo(p.x, y - 11);
        g.lineTo(p.x + 9, y - 6);
        g.lineTo(p.x + 9, y + 3);
        g.lineTo(p.x, y + 11);
        g.lineTo(p.x - 9, y + 3);
        g.lineTo(p.x - 9, y - 6);
        g.closePath();
        g.fill();
      } else if (p.type === 'boost') {
        g.lineWidth = 4;
        g.beginPath();
        g.moveTo(p.x - 8, y + 4);
        g.lineTo(p.x, y - 9);
        g.lineTo(p.x + 8, y + 4);
        g.stroke();
        g.beginPath();
        g.moveTo(p.x, y + 2);
        g.lineTo(p.x, y + 10);
        g.stroke();
      } else {
        g.lineWidth = 5;
        g.beginPath();
        g.moveTo(p.x - 8, y);
        g.lineTo(p.x + 8, y);
        g.moveTo(p.x, y - 8);
        g.lineTo(p.x, y + 8);
        g.stroke();
      }
      g.restore();
    }
  },

  drawGroundWeapons(g) {
    for (const w of this.groundWeapons) {
      if (!w.alive) continue;
      const y = w.y - 16 + Math.sin(w.bob) * 3;
      const def = WEAPONS[w.id];
      g.save();
      g.globalAlpha = 0.32;
      g.fillStyle = '#000000';
      g.beginPath();
      g.ellipse(w.x, w.y + 2, 22, 5, 0, 0, TAU);
      g.fill();
      g.globalAlpha = 1;

      g.save();
      g.translate(w.x - 22, y);
      drawWeaponShape(g, w.id, '#ffe6b8', 0.85);
      g.restore();

      g.fillStyle = 'rgba(255,230,184,0.75)';
      g.font = '700 11px ui-sans-serif, system-ui, sans-serif';
      g.textAlign = 'center';
      g.fillText(def.name.toUpperCase(), w.x, w.y + 20);
      g.restore();
    }
    g.textAlign = 'left';
  },

  drawProjectiles(g) {
    for (const p of this.projectiles) {
      const hot = p.fuse < 0.45;
      g.save();
      g.translate(p.x, p.y);
      g.rotate(p.angle);
      g.fillStyle = '#2b3345';
      g.beginPath();
      g.arc(0, 0, 10, 0, TAU);
      g.fill();
      g.strokeStyle = hot ? '#ff5c6c' : '#ff9a4d';
      g.lineWidth = 2;
      g.beginPath();
      g.arc(0, 0, 10, 0, TAU);
      g.stroke();
      g.restore();

      g.fillStyle = hot ? '#ff5c6c' : '#ffb347';
      g.beginPath();
      g.arc(p.x + Math.cos(p.angle) * 8, p.y - 12, 3.5, 0, TAU);
      g.fill();
    }
  },

  drawHazard(g) {
    const h = this.hazard;
    if (!h) return;

    if (!h.exploded) {
      const urgent = h.timer < 6;
      const pulse = urgent ? 0.5 + 0.5 * Math.sin(this.time * 18) : 0.25;

      g.save();
      g.globalAlpha = 0.25 + pulse * 0.35;
      g.fillStyle = '#ff5c6c';
      g.beginPath();
      g.arc(h.x, h.y, 30 + pulse * 6, 0, TAU);
      g.fill();
      g.restore();

      g.fillStyle = '#161d2b';
      g.beginPath();
      g.arc(h.x, h.y, 18, 0, TAU);
      g.fill();
      g.strokeStyle = '#ff5c6c';
      g.lineWidth = 3;
      g.beginPath();
      g.arc(h.x, h.y, 18, 0, TAU);
      g.stroke();

      const covered = this.pickups.some((p) => Math.abs(p.x - h.x) < 54 && Math.abs(p.y - h.y) < 74);
      const labelY = covered ? h.y - 36 : h.y + 1;
      if (covered) {
        g.fillStyle = 'rgba(10,14,22,0.85)';
        g.beginPath();
        g.roundRect(h.x - 18, labelY - 13, 36, 26, 8);
        g.fill();
        g.strokeStyle = '#ff5c6c';
        g.lineWidth = 2;
        g.stroke();
      }
      g.fillStyle = '#ffe6b8';
      g.font = '800 17px ui-sans-serif, system-ui, sans-serif';
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      g.fillText(String(Math.max(0, Math.ceil(h.timer))), h.x, labelY);
      g.textBaseline = 'alphabetic';

      g.strokeStyle = '#8a6a45';
      g.lineWidth = 3;
      g.beginPath();
      g.moveTo(h.x + 6, h.y - 16);
      g.quadraticCurveTo(h.x + 14, h.y - 28, h.x + 20, h.y - 22);
      g.stroke();
      return;
    }

    const fade = clamp(1 - h.ring / 1800, 0, 1);
    g.save();
    g.globalAlpha = 0.22 * fade;
    g.fillStyle = '#ff7a45';
    g.beginPath();
    g.arc(h.x, h.y, h.ring, 0, TAU);
    g.fill();

    g.globalAlpha = fade;
    g.strokeStyle = '#ffd166';
    g.lineWidth = 8 * fade + 2;
    g.beginPath();
    g.arc(h.x, h.y, h.ring, 0, TAU);
    g.stroke();
    g.restore();
    g.textAlign = 'left';
  },

  drawHUD(g) {
    const barW = 372;
    const barH = 22;
    const top = 24;
    this.drawHealthBar(g, 40, top, barW, barH, this.p1, false);
    this.drawHealthBar(g, W - 40 - barW, top, barW, barH, this.p2, true);

    /* round pips */
    for (let i = 0; i < ROUNDS_TO_WIN; i++) {
      this.drawPip(g, W / 2 - 34 - i * 20, 44, this.p1.wins > i, SKINS[this.p1.skin].body);
      this.drawPip(g, W / 2 + 34 + i * 20, 44, this.p2.wins > i, SKINS[this.p2.skin].body);
    }

    /* coins */
    g.fillStyle = 'rgba(255,209,102,0.9)';
    g.font = '700 15px ui-sans-serif, system-ui, sans-serif';
    g.textAlign = 'center';
    g.fillText(String(Store.data.coins + this.coinsEarned), W / 2, 88);
    g.beginPath();
    g.arc(W / 2 - 22, 83, 6, 0, TAU);
    g.fill();
    g.textAlign = 'left';
  },

  drawHealthBar(g, x, y, w, h, f, mirrored) {
    const skin = SKINS[f.skin];
    g.fillStyle = 'rgba(6,9,16,0.72)';
    g.beginPath();
    g.roundRect(x, y, w, h, 8);
    g.fill();
    g.strokeStyle = 'rgba(255,255,255,0.16)';
    g.lineWidth = 2;
    g.stroke();

    const ratio = clamp(f.health / f.maxHealth, 0, 1);
    const fillW = Math.max(0, (w - 4) * ratio);
    if (fillW > 0) {
      const grad = g.createLinearGradient(x, y, x, y + h);
      grad.addColorStop(0, skin.accent);
      grad.addColorStop(1, skin.body);
      g.fillStyle = grad;
      g.beginPath();
      const fx = mirrored ? x + w - 2 - fillW : x + 2;
      g.roundRect(fx, y + 2, fillW, h - 4, 6);
      g.fill();
    }

    /* super meter */
    const sy = y + h + 6;
    g.fillStyle = 'rgba(6,9,16,0.72)';
    g.beginPath();
    g.roundRect(x, sy, w, 10, 5);
    g.fill();

    const ready = f.superCharge >= 1;
    const sw = (w - 4) * clamp(f.superCharge, 0, 1);
    if (sw > 0) {
      g.fillStyle = ready ? '#ffd166' : 'rgba(255,209,102,0.55)';
      if (ready) {
        g.shadowColor = '#ffd166';
        g.shadowBlur = 14;
      }
      g.beginPath();
      const sx = mirrored ? x + w - 2 - sw : x + 2;
      g.roundRect(sx, sy + 2, sw, 6, 3);
      g.fill();
      g.shadowBlur = 0;
    }

    /* attack recharge */
    const ay = sy + 13;
    const aw = (w - 4) * clamp(f.attackCharge, 0, 1);
    g.fillStyle = 'rgba(255,255,255,0.12)';
    g.fillRect(x, ay, w, 4);
    g.fillStyle = f.attackCharge >= 1 ? 'rgba(255,255,255,0.6)' : 'rgba(255,255,255,0.28)';
    g.fillRect(mirrored ? x + w - aw : x, ay, aw, 4);

    /* name + weapon */
    g.fillStyle = skin.body;
    g.font = '800 15px ui-sans-serif, system-ui, sans-serif';
    g.textAlign = mirrored ? 'right' : 'left';
    const nameX = mirrored ? x + w : x;
    g.fillText(f.name.toUpperCase(), nameX, y - 7);

    g.fillStyle = 'rgba(255,255,255,0.65)';
    g.font = '700 12px ui-sans-serif, system-ui, sans-serif';
    g.fillText(f.weapon.name.toUpperCase(), nameX, ay + 20);
    g.textAlign = 'left';
  },

  drawPip(g, x, y, on, color) {
    g.beginPath();
    g.arc(x, y, 6, 0, TAU);
    if (on) {
      g.fillStyle = color;
      g.fill();
    } else {
      g.strokeStyle = 'rgba(255,255,255,0.25)';
      g.lineWidth = 2;
      g.stroke();
    }
  },

  drawBanner(g) {
    if (this.bannerTimer <= 0) return;
    const a = clamp(this.bannerTimer * 1.6, 0, 1);
    const grow = 1 + Math.max(0, 0.25 - this.bannerTimer) * 0.6;
    g.save();
    g.globalAlpha = a;
    g.translate(W / 2, 250);
    g.scale(grow, grow);
    g.textAlign = 'center';
    g.font = '900 62px ui-sans-serif, system-ui, sans-serif';
    g.fillStyle = '#ffffff';
    g.shadowColor = 'rgba(255,209,102,0.8)';
    g.shadowBlur = 28;
    g.fillText(this.bannerText, 0, 0);
    g.restore();
    g.textAlign = 'left';
  }
});
