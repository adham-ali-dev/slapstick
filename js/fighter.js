'use strict';

/* =========================================================================
   Slapstick - fighters, ragdoll, AI
   ========================================================================= */

const SUPER_CHARGE_TIME = 12;

const FIGHTER = {
  halfW: 24,
  height: 118,
  gravity: 2400,
  moveSpeed: 330,
  accel: 3800,
  friction: 3400,
  jumpVel: 950,
  maxFall: 1700,
  coyote: 0.09,
  jumpBuffer: 0.12,
  jumpCutSpeed: 280
};

class Fighter {
  constructor(id, opts) {
    const o = opts || {};
    this.id = id;
    this.name = o.name || 'P' + (id + 1);
    this.skin = o.skin || 0;
    this.maxHealth = o.maxHealth || 100;
    this.wins = 0;
    this.reset(0, GROUND_Y);
  }

  reset(x, y) {
    this.x = x;
    this.y = y;
    this.vx = 0;
    this.vy = 0;
    this.facing = this.id === 0 ? 1 : -1;
    this.health = this.maxHealth;
    this.onGround = true;
    this.coyoteTimer = 0;
    this.jumpBufferTimer = 0;
    this.jumping = false;
    this.attackCharge = 1;
    this.superCharge = 0;
    this.weapon = WEAPONS.fist;
    this.action = null;
    this.shieldTimer = 0;
    this.boostTimer = 0;
    this.hurtFlash = 0;
    this.animTime = 0;
    this.ko = false;
    this.ragdoll = null;
    this.koTimer = 0;
    this.weaponCooldown = 0;
    this.prevCtrl = blankControl();
  }

  bodyRect() {
    return { x: this.x - FIGHTER.halfW, y: this.y - FIGHTER.height, w: FIGHTER.halfW * 2, h: FIGHTER.height };
  }

  hitbox(reach) {
    const x = this.facing > 0 ? this.x + 6 : this.x - 6 - reach;
    return { x, y: this.y - FIGHTER.height * 0.96, w: reach, h: FIGHTER.height * 0.82 };
  }

  get damageScale() {
    return this.boostTimer > 0 ? 1.6 : 1;
  }

  update(dt, ctrl, world) {
    if (this.ko) {
      this.koTimer += dt;
      if (this.ragdoll) this.ragdoll.update(dt);
      this.prevCtrl = { ...ctrl };
      return;
    }

    this.animTime += dt;
    this.hurtFlash = Math.max(0, this.hurtFlash - dt);
    this.weaponCooldown = Math.max(0, this.weaponCooldown - dt);
    this.shieldTimer = Math.max(0, this.shieldTimer - dt);
    this.boostTimer = Math.max(0, this.boostTimer - dt);

    const busy = this.action !== null;
    if (!busy) this.attackCharge = Math.min(1, this.attackCharge + dt / this.weapon.chargeTime);

    if (!busy) {
      const wasReady = this.superCharge >= 1;
      this.superCharge = Math.min(1, this.superCharge + dt / SUPER_CHARGE_TIME);
      if (!wasReady && this.superCharge >= 1) {
        Sound.ready();
        world.particles.text(this.x, this.y - 118, 'SUPER', '#ffd166');
      }
    }

    /* ---- horizontal movement ---- */
    const dashing = this.action && this.action.dash && this.action.t < this.action.dashUntil;
    const dir = (ctrl.right ? 1 : 0) - (ctrl.left ? 1 : 0);
    if (dashing) {
      this.vx = this.facing * this.action.dash;
    } else if (dir !== 0) {
      this.vx = approach(this.vx, dir * FIGHTER.moveSpeed, FIGHTER.accel * dt);
      if (!this.action) this.facing = dir;
    } else {
      this.vx = approach(this.vx, 0, FIGHTER.friction * dt);
    }
    if (!this.action && ctrl.face) this.facing = ctrl.face;

    /* ---- jumping ---- */
    if (ctrl.jump && !this.prevCtrl.jump) this.jumpBufferTimer = FIGHTER.jumpBuffer;
    this.jumpBufferTimer = Math.max(0, this.jumpBufferTimer - dt);
    this.coyoteTimer = Math.max(0, this.coyoteTimer - dt);

    if (this.jumpBufferTimer > 0 && this.coyoteTimer > 0) {
      this.vy = -FIGHTER.jumpVel;
      this.onGround = false;
      this.jumping = true;
      this.jumpBufferTimer = 0;
      this.coyoteTimer = 0;
      Sound.jump();
      world.particles.dust(this.x, this.y, 5);
    }
    if (this.jumping && !ctrl.jump && this.vy < -FIGHTER.jumpCutSpeed) {
      this.vy = -FIGHTER.jumpCutSpeed;
      this.jumping = false;
    }

    /* ---- attacks ---- */
    if (ctrl.super && !this.prevCtrl.super) this.tryAction(world, 'super');
    else if (ctrl.attack && !this.prevCtrl.attack) this.tryAction(world, 'light');

    /* ---- physics ---- */
    this.vy = Math.min(this.vy + FIGHTER.gravity * dt, FIGHTER.maxFall);

    this.x += this.vx * dt;
    const half = FIGHTER.halfW;
    if (this.x - half < WALL_L) {
      this.x = WALL_L + half;
      if (this.vx < 0) this.vx = 0;
    }
    if (this.x + half > WALL_R) {
      this.x = WALL_R - half;
      if (this.vx > 0) this.vx = 0;
    }

    const prevY = this.y;
    this.y += this.vy * dt;
    const wasOnGround = this.onGround;
    this.onGround = false;

    for (const p of world.platforms) {
      if (
        this.vy >= 0 &&
        prevY <= p.y + 1 &&
        this.y >= p.y &&
        this.x + half > p.x &&
        this.x - half < p.x + p.w
      ) {
        this.y = p.y;
        this.vy = 0;
        this.onGround = true;
      }
    }

    if (this.y >= GROUND_Y) {
      if (this.vy > 780) {
        world.particles.dust(this.x, GROUND_Y, 5);
        Sound.land();
      }
      this.y = GROUND_Y;
      this.vy = 0;
      this.onGround = true;
    }

    if (this.onGround) {
      this.coyoteTimer = FIGHTER.coyote;
      this.jumping = false;
    } else if (wasOnGround) {
      this.coyoteTimer = FIGHTER.coyote;
    }

    this.updateAction(dt, world);
    this.prevCtrl = { ...ctrl };
  }

  tryAction(world, kind) {
    if (this.action) return;
    const w = this.weapon;
    if (kind === 'light') {
      if (this.attackCharge < 1) return;
      this.attackCharge = 0;
      const a = {
        kind: 'light',
        weapon: w,
        t: 0,
        dur: w.swingTime,
        hitFrom: w.hitFrom,
        hitTo: w.hitTo,
        reach: w.reach,
        damage: w.damage * this.damageScale,
        knockback: w.knockback,
        hits: w.kind === 'throw' ? 0 : 1,
        hitsDone: 0,
        cd: 0,
        hitInterval: 0.1,
        throwQueue: w.kind === 'throw' ? 1 : 0,
        throwTimer: 0.14
      };
      this.action = a;
      if (w.kind === 'throw') Sound.throwWhoosh();
      else Sound.swing(w.swingSound > 1);
    } else {
      if (this.superCharge < 1) return;
      this.superCharge = 0;
      const s = w.super;
      const isThrow = w.kind === 'throw';
      this.action = {
        kind: 'super',
        weapon: w,
        t: 0,
        dur: s.dur,
        hitFrom: s.hitFrom !== undefined ? s.hitFrom : 0.3,
        hitTo: s.hitTo !== undefined ? s.hitTo : 0.6,
        reach: s.reach !== undefined ? s.reach : w.reach,
        aoe: s.aoe || 0,
        damage: s.damage * this.damageScale,
        knockback: s.knockback,
        hits: isThrow ? 0 : s.hits || 1,
        hitsDone: 0,
        cd: 0,
        hitInterval: s.hitInterval || 0.12,
        hitstop: s.hitstop || 0.1,
        dash: s.dash || 0,
        dashUntil: s.dashUntil || 0,
        throwQueue: isThrow ? s.count : 0,
        throwTimer: 0.08,
        isSuper: true
      };
      Sound.swing(true);
      world.particles.ring(this.x, this.y - 50, 70, '#ffd166', 0.3, 4);
    }
  }

  updateAction(dt, world) {
    const a = this.action;
    if (!a) return;
    a.t += dt;
    a.cd = Math.max(0, a.cd - dt);

    if (a.throwQueue > 0) {
      a.throwTimer -= dt;
      if (a.throwTimer <= 0) {
        a.throwQueue--;
        a.throwTimer = 0.11;
        world.spawnThrownBomb(this, a);
      }
    }

    const p = a.t / a.dur;
    if (a.hitsDone < a.hits && p >= a.hitFrom && p <= a.hitTo) this.checkHit(world, a);
    if (a.t >= a.dur) this.action = null;
  }

  checkHit(world, a) {
    if (a.cd > 0) return;
    const target = world.opponentOf(this);
    if (!target || target.ko) return;
    const box = a.aoe
      ? { x: this.x - a.aoe, y: this.y - FIGHTER.height, w: a.aoe * 2, h: FIGHTER.height }
      : this.hitbox(a.reach);
    if (!rectsOverlap(box, target.bodyRect())) return;

    a.hitsDone++;
    a.cd = a.hitInterval;
    const dir = a.aoe ? (target.x >= this.x ? 1 : -1) : this.facing;
    world.applyHit(this, target, a.damage, a.knockback, dir, a);
  }

  takeDamage(amount, dir, world) {
    this.health = Math.max(0, this.health - amount);
    this.hurtFlash = 0.16;
    this.vx = dir * 120;
    if (this.health <= 0) this.knockOut(dir, world);
  }

  knockOut(dir, world) {
    if (this.ko) return;
    this.ko = true;
    this.koTimer = 0;
    this.action = null;
    this.ragdoll = new Ragdoll(this, dir);
    Sound.ko();
    world.particles.ring(this.x, this.y - 50, 220, '#ffffff', 0.5, 6);
    world.particles.spark(this.x, this.y - 60, 18, '#fff3c4', dir, 1.3);
  }

  /* ------------------------------ drawing ------------------------------ */

  draw(g) {
    if (this.ko && this.ragdoll) {
      this.ragdoll.draw(g);
      return;
    }

    const skin = SKINS[this.skin];
    const x = this.x;
    const y = this.y;
    const face = this.facing;
    const flash = this.hurtFlash > 0;
    const body = flash ? '#ffffff' : skin.body;
    const accent = flash ? '#ffffff' : skin.accent;

    const hipY = y - 42;
    const chestY = y - 74;
    const headY = y - 88;

    const k = FIGHTER.height / 96;
    g.save();
    g.translate(x, y);
    g.scale(k, k);
    g.translate(-x, -y);
    g.lineCap = 'round';
    g.lineJoin = 'round';

    if (this.shieldTimer > 0) {
      const pulse = 0.55 + 0.25 * Math.sin(this.animTime * 9);
      g.globalAlpha = pulse * clamp(this.shieldTimer, 0, 1);
      g.strokeStyle = '#7fd4ff';
      g.lineWidth = 3;
      g.beginPath();
      g.arc(x, y - 48, 54, 0, TAU);
      g.stroke();
      g.globalAlpha = pulse * 0.16;
      g.fillStyle = '#7fd4ff';
      g.fill();
      g.globalAlpha = 1;
    }

    if (this.boostTimer > 0) {
      g.globalAlpha = 0.5 + 0.3 * Math.sin(this.animTime * 16);
      g.strokeStyle = '#ff7a45';
      g.lineWidth = 2;
      g.beginPath();
      g.arc(x, y - 48, 46, 0, TAU);
      g.stroke();
      g.globalAlpha = 1;
    }

    g.shadowColor = skin.body;
    g.shadowBlur = 14;
    g.strokeStyle = body;
    g.fillStyle = body;

    /* legs */
    const speed = Math.abs(this.vx);
    let footL;
    let footR;
    if (!this.onGround) {
      const tuck = clamp(this.vy / 900, -1, 1);
      footL = { x: x - 13, y: y - 14 - tuck * 4 };
      footR = { x: x + 9, y: y - 6 + tuck * 4 };
    } else if (speed > 40) {
      const ph = Math.sin(this.animTime * 15);
      footL = { x: x - 12 - 12 * ph, y: y - Math.max(0, ph) * 13 };
      footR = { x: x + 12 + 12 * ph, y: y - Math.max(0, -ph) * 13 };
    } else {
      footL = { x: x - 11, y: y };
      footR = { x: x + 11, y: y };
    }

    g.lineWidth = 8;
    drawLimb(g, x, hipY, footL.x, footL.y, -7 * face);
    drawLimb(g, x, hipY, footR.x, footR.y, 7 * face);

    /* torso */
    g.lineWidth = 9;
    g.beginPath();
    g.moveTo(x, hipY + 2);
    g.lineTo(x, chestY);
    g.stroke();

    /* head */
    g.beginPath();
    g.arc(x + face * 1, headY, 11, 0, TAU);
    g.fill();
    g.shadowBlur = 0;
    g.strokeStyle = skin.dark;
    g.lineWidth = 2.5;
    g.beginPath();
    g.moveTo(x + face * 5, headY - 3);
    g.lineTo(x + face * 9, headY - 3);
    g.stroke();

    /* arms + weapon */
    const arm = this.armPose();
    const sx = x + face * 2;
    const handX = sx + Math.cos(arm.front) * 33 * face;
    const handY = chestY + Math.sin(arm.front) * 33;

    g.strokeStyle = body;
    g.lineWidth = 7;
    drawLimb(g, sx, chestY, handX, handY, -5 * face);

    const backX = sx - Math.cos(arm.back) * 26 * face;
    const backY = chestY + Math.sin(arm.back) * 26;
    g.globalAlpha = 0.65;
    g.lineWidth = 6;
    drawLimb(g, sx, chestY, backX, backY, 5 * face);
    g.globalAlpha = 1;

    /* weapon in hand */
    g.save();
    g.translate(handX, handY);
    g.rotate(arm.front * face);
    g.scale(face, 1);
    drawWeaponShape(g, this.weapon.id, accent, 0.92);
    g.restore();

    g.restore();
  }

  armPose() {
    const a = this.action;
    if (!a) {
      const idle = Math.sin(this.animTime * 5) * 0.05;
      return { front: -0.35 + idle, back: 0.5 - idle };
    }
    const p = clamp(a.t / a.dur, 0, 1);
    const eased = p < 0.3 ? lerp(-0.45, -2.05, p / 0.3) : p < 0.72 ? lerp(-2.05, 1.25, easeOut((p - 0.3) / 0.42)) : lerp(1.25, -0.35, (p - 0.72) / 0.28);
    return { front: eased, back: 0.7 + p * 0.4 };
  }
}

function drawLimb(g, ax, ay, bx, by, bend) {
  const mx = (ax + bx) / 2;
  const my = (ay + by) / 2;
  const dx = bx - ax;
  const dy = by - ay;
  const len = Math.hypot(dx, dy) || 1;
  const nx = -dy / len;
  const ny = dx / len;
  g.beginPath();
  g.moveTo(ax, ay);
  g.quadraticCurveTo(mx + nx * bend, my + ny * bend, bx, by);
  g.stroke();
}

function easeOut(t) {
  return 1 - Math.pow(1 - t, 3);
}

/* ------------------------------- ragdoll ------------------------------- */

class Ragdoll {
  constructor(fighter, dir) {
    const f = fighter;
    const face = f.facing;
    const k = FIGHTER.height / 96;
    const base = [
      { x: f.x + face * 3 * k, y: f.y - 88 * k },
      { x: f.x + face * 2 * k, y: f.y - 74 * k },
      { x: f.x, y: f.y - 42 * k },
      { x: f.x - 14 * k, y: f.y - 62 * k },
      { x: f.x + face * 20 * k, y: f.y - 58 * k },
      { x: f.x - 10 * k, y: f.y },
      { x: f.x + 10 * k, y: f.y }
    ];
    const vx = dir * 430 + f.vx * 0.35;
    const vy = -560;
    this.skin = f.skin;
    this.impactCd = 0;
    this.pts = base.map((p, i) => ({
      x: p.x,
      y: p.y,
      px: p.x - vx / 60 - (i % 2 ? 1.5 : -1.5),
      py: p.y - vy / 60
    }));
    const pairs = [[0, 1], [1, 2], [0, 2], [1, 3], [1, 4], [2, 5], [2, 6]];
    this.links = pairs.map(([a, b]) => {
      const dx = this.pts[b].x - this.pts[a].x;
      const dy = this.pts[b].y - this.pts[a].y;
      return [a, b, Math.hypot(dx, dy)];
    });
  }

  update(dt) {
    const steps = clamp(Math.ceil(dt / (1 / 120)), 1, 5);
    const h = dt / steps;
    for (let i = 0; i < steps; i++) this.step(h);
    this.impactCd = Math.max(0, this.impactCd - dt);
  }

  step(h) {
    for (const p of this.pts) {
      const vx = (p.x - p.px) * 0.999;
      const vy = (p.y - p.py) * 0.999;
      p.px = p.x;
      p.py = p.y;
      p.x += vx;
      p.y += vy + 2400 * h * h;
    }
    for (let i = 0; i < 8; i++) this.solve();
    this.collide();
  }

  solve() {
    for (const link of this.links) {
      const pa = this.pts[link[0]];
      const pb = this.pts[link[1]];
      const dx = pb.x - pa.x;
      const dy = pb.y - pa.y;
      const d = Math.hypot(dx, dy) || 0.001;
      const diff = ((d - link[2]) / d) * 0.5;
      pa.x += dx * diff;
      pa.y += dy * diff;
      pb.x -= dx * diff;
      pb.y -= dy * diff;
    }
  }

  collide() {
    for (const p of this.pts) {
      if (p.y > GROUND_Y) {
        const vx = p.x - p.px;
        const vy = p.y - p.py;
        p.y = GROUND_Y;
        p.py = p.y + (vy > 0 ? vy * 0.42 : 0);
        p.px = p.x - vx * 0.78;
        if (vy > 5 && this.impactCd <= 0) {
          this.impactCd = 0.16;
          Sound.land();
        }
      }
      if (p.x < WALL_L) {
        const vx = p.x - p.px;
        p.x = WALL_L;
        p.px = p.x + vx * 0.45;
      } else if (p.x > WALL_R) {
        const vx = p.x - p.px;
        p.x = WALL_R;
        p.px = p.x + vx * 0.45;
      }
    }
  }

  draw(g) {
    const skin = SKINS[this.skin];
    const p = this.pts;
    g.save();
    g.lineCap = 'round';
    g.lineJoin = 'round';
    g.strokeStyle = skin.body;
    g.fillStyle = skin.body;
    const k = FIGHTER.height / 96;
    g.shadowColor = skin.body;
    g.shadowBlur = 12;
    g.lineWidth = 8 * k;

    drawLimb(g, p[1].x, p[1].y, p[5].x, p[5].y, 6 * k);
    drawLimb(g, p[1].x, p[1].y, p[6].x, p[6].y, -6 * k);
    drawLimb(g, p[1].x, p[1].y, p[3].x, p[3].y, 5 * k);
    drawLimb(g, p[1].x, p[1].y, p[4].x, p[4].y, -5 * k);

    g.lineWidth = 9 * k;
    g.beginPath();
    g.moveTo(p[2].x, p[2].y);
    g.lineTo(p[1].x, p[1].y);
    g.stroke();

    g.beginPath();
    g.arc(p[0].x, p[0].y, 11 * k, 0, TAU);
    g.fill();
    g.restore();
  }
}

/* --------------------------------- AI --------------------------------- */

class AI {
  constructor(opts) {
    const o = opts || {};
    this.reaction = o.reaction || 0.3;
    this.aggression = o.aggression || 0.6;
    this.jumpiness = o.jumpiness || 0.02;
    this.timer = 0;
    this.plan = 'approach';
    this.target = null;
    this.atkCd = 0;
    this.jumpCd = 0;
    this.jumpHold = 0;
    this.ctrl = blankControl();
  }

  update(dt, self, foe, world) {
    const c = this.ctrl;
    c.left = false;
    c.right = false;
    c.jump = false;
    c.attack = false;
    c.super = false;
    c.face = foe.x >= self.x ? 1 : -1;

    if (self.ko || foe.ko) return c;

    this.atkCd = Math.max(0, this.atkCd - dt);
    this.jumpCd = Math.max(0, this.jumpCd - dt);
    this.timer -= dt;
    if (this.timer <= 0) {
      this.timer = this.reaction * rand(0.8, 1.25);
      this.think(self, foe, world);
    }

    const dx = foe.x - self.x;
    const dist = Math.abs(dx);
    const toward = dx >= 0 ? 1 : -1;
    const reach = self.weapon.kind === 'throw' ? 300 : self.weapon.reach;

    switch (this.plan) {
      case 'approach':
        if (dist > reach * 0.7) this.move(c, toward);
        break;
      case 'retreat':
        this.move(c, -toward);
        break;
      case 'weapon':
        if (this.target && this.target.alive) {
          const d = this.target.x - self.x;
          if (Math.abs(d) > 18) this.move(c, d >= 0 ? 1 : -1);
        } else {
          this.plan = 'approach';
        }
        break;
      case 'flee': {
        const bomb = world.hazard;
        if (bomb) this.move(c, bomb.x >= self.x ? -1 : 1);
        else this.plan = 'approach';
        break;
      }
      case 'fight':
        if (dist > reach * 0.62) this.move(c, toward);
        else if (dist < reach * 0.4) this.move(c, -toward);
        break;
      default:
        break;
    }

    if (this.plan !== 'flee') {
      if (self.superCharge >= 1 && dist < reach * 1.25 && this.atkCd <= 0) {
        c.super = true;
        this.atkCd = 0.4;
      } else if (dist <= reach * 0.95 && self.attackCharge >= 1 && this.atkCd <= 0) {
        c.attack = true;
        this.atkCd = 0.26;
      }
    }

    /* hop toward a foe that is above, or just to be lively */
    if (self.onGround && this.jumpCd <= 0) {
      const foeAbove = foe.y < self.y - 70 && dist < 260;
      if (foeAbove || Math.random() < this.jumpiness * dt) {
        c.jump = true;
        this.jumpCd = 0.55;
        this.jumpHold = 0.18;
      }
    }
    if (this.jumpHold > 0) {
      this.jumpHold -= dt;
      c.jump = true;
    }

    return c;
  }

  move(c, dir) {
    if (dir > 0) c.right = true;
    else c.left = true;
  }

  think(self, foe, world) {
    const dist = Math.abs(foe.x - self.x);
    const reach = self.weapon.kind === 'throw' ? 300 : self.weapon.reach;
    const lowHealth = self.health < self.maxHealth * 0.32;
    const weaponTarget = world.nearestWeapon(self);

    if (world.hazard && world.hazardDanger(self)) {
      this.plan = 'flee';
      return;
    }

    if (self.weapon.id === 'fist' && weaponTarget && Math.abs(weaponTarget.x - self.x) < 520) {
      this.plan = 'weapon';
      this.target = weaponTarget;
      return;
    }

    if (lowHealth && dist < 170 && Math.random() < 0.5) {
      this.plan = 'retreat';
      return;
    }

    if (dist > reach * 1.15) {
      if (weaponTarget && Math.random() > this.aggression) {
        this.plan = 'weapon';
        this.target = weaponTarget;
      } else {
        this.plan = 'approach';
      }
      return;
    }

    this.plan = 'fight';
  }
}
