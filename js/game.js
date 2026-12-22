'use strict';

/* =========================================================================
   Slapstick - game: arena, rounds, combat, pickups, hazard, modes
   ========================================================================= */

const PLATFORMS = [
  { x: 150, y: 470, w: 250 },
  { x: 880, y: 470, w: 250 },
  { x: 520, y: 352, w: 240 }
];

const PICKUP_SPOTS = [
  { x: 250, y: GROUND_Y },
  { x: 640, y: GROUND_Y },
  { x: 1030, y: GROUND_Y },
  { x: 275, y: 470 },
  { x: 1005, y: 470 },
  { x: 660, y: 352 }
];

const WEAPON_SPOTS = [
  { x: 420, y: GROUND_Y },
  { x: 860, y: GROUND_Y },
  { x: 275, y: 470 },
  { x: 1005, y: 470 }
];

const LADDER = [
  { name: 'Rookie', health: 90, reaction: 0.38, aggression: 0.5, jumpiness: 0.12 },
  { name: 'Scrapper', health: 100, reaction: 0.33, aggression: 0.6, jumpiness: 0.18 },
  { name: 'Bruiser', health: 115, reaction: 0.29, aggression: 0.7, jumpiness: 0.24 },
  { name: 'Duelist', health: 125, reaction: 0.25, aggression: 0.78, jumpiness: 0.3 },
  { name: 'Veteran', health: 140, reaction: 0.21, aggression: 0.85, jumpiness: 0.38 },
  { name: 'Champion', health: 160, reaction: 0.17, aggression: 0.92, jumpiness: 0.46 }
];

const ROUNDS_TO_WIN = 3;
const PICKUP_TIME = 9;
const PICKUP_RESPAWN = [9, 14];

class Game {
  constructor() {
    this.particles = new Particles();
    this.p1 = new Fighter(0, { name: 'P1' });
    this.p2 = new Fighter(1, { name: 'P2' });
    this.platforms = PLATFORMS;
    this.mode = 'versus';
    this.phase = 'menu';
    this.time = 0;
    this.hitstop = 0;
    this.shakeMag = 0;
    this.shakeTime = 0;
    this.bannerText = '';
    this.bannerTimer = 0;
    this.round = 1;
    this.roundWinner = null;
    this.coinsEarned = 0;
    this.ladderIndex = 0;
    this.ai = null;
    this.projectiles = [];
    this.pickups = [];
    this.groundWeapons = [];
    this.pickupTimers = PICKUP_SPOTS.map(() => rand(3, 8));
    this.hazard = null;
    this.hazardTimer = rand(13, 19);
    this.introTimer = 0;
    this.koTimer = 0;
    this.result = null;
    this.p1.reset(380, GROUND_Y);
    this.p2.reset(900, GROUND_Y);
  }

  /* ---------------------------- match flow ---------------------------- */

  startMatch(mode) {
    this.mode = mode;
    this.ladderIndex = 0;
    this.coinsEarned = 0;
    this.result = null;
    this.round = 1;
    this.p1.wins = 0;
    this.p2.wins = 0;
    this.p1.name = 'P1';
    this.p1.isAI = false;
    this.p2.isAI = mode === 'solo';
    this.p2.name = mode === 'solo' ? LADDER[0].name : 'P2';
    if (mode === 'solo') this.applyLadder(0);
    else this.ai = null;
    this.startRound();
  }

  applyLadder(index) {
    const entry = LADDER[clamp(index, 0, LADDER.length - 1)];
    this.p2.maxHealth = entry.health;
    this.p2.name = entry.name;
    this.ai = new AI({ reaction: entry.reaction, aggression: entry.aggression, jumpiness: entry.jumpiness });
  }

  startRound() {
    this.phase = 'intro';
    this.introTimer = 1.4;
    this.setBanner(this.mode === 'solo' ? this.p2.name.toUpperCase() : 'ROUND ' + this.round, 1.3);
    this.hitstop = 0;
    this.projectiles.length = 0;
    this.pickups.length = 0;
    this.groundWeapons.length = 0;
    this.particles.clear();
    this.hazard = null;
    this.hazardTimer = rand(13, 19);
    this.pickupTimers = PICKUP_SPOTS.map(() => rand(2, 7));

    this.p1.reset(380, GROUND_Y);
    this.p2.reset(900, GROUND_Y);
    this.p1.maxHealth = 100;
    this.p1.health = 100;
    this.p2.health = this.p2.maxHealth;

    this.spawnInitialWeapons();
    for (let i = 0; i < 2; i++) {
      const idx = randInt(0, PICKUP_SPOTS.length - 1);
      if (!this.pickups.some((p) => p.spot === idx)) this.spawnPickup(idx);
    }
  }

  setBanner(text, dur) {
    this.bannerText = text;
    this.bannerTimer = dur;
  }

  onKO(winner, loser) {
    if (this.phase !== 'fight') return;
    this.phase = 'ko';
    this.koTimer = 3;
    this.roundWinner = winner;
    winner.wins++;
    this.setBanner('K.O.', 2.2);
    if (this.mode === 'versus') this.coinsEarned += 25;
    else if (winner === this.p1) this.coinsEarned += 40 + this.ladderIndex * 10;

    if (loser.weapon.id !== 'fist') {
      this.spawnGroundWeapon(loser.x, this.surfaceY(loser.x, loser.y), loser.weapon.id);
    }
    loser.weapon = WEAPONS.fist;
  }

  afterKO() {
    if (this.mode === 'solo') {
      this.endMatch(this.roundWinner === this.p1);
      return;
    }
    if (this.roundWinner.wins >= ROUNDS_TO_WIN) {
      this.endMatch(true);
      return;
    }
    this.round++;
    this.startRound();
  }

  endMatch(playerWon) {
    this.phase = 'over';
    const solo = this.mode === 'solo';
    if (solo && playerWon) this.coinsEarned += 150;
    else if (!solo) this.coinsEarned += 100;

    let title;
    if (solo) title = playerWon ? 'YOU WIN' : 'DEFEATED';
    else title = this.roundWinner === this.p1 ? 'P1 WINS' : 'P2 WINS';

    let sub;
    if (solo) {
      sub = playerWon
        ? 'You beat ' + this.p2.name + ' (' + (this.ladderIndex + 1) + ' of ' + LADDER.length + ')'
        : this.p2.name + ' took you down';
    } else {
      const played = this.p1.wins + this.p2.wins;
      sub = this.p1.wins + ' - ' + this.p2.wins + ' after ' + played + (played === 1 ? ' round' : ' rounds');
    }

    this.result = {
      title,
      sub,
      coins: this.coinsEarned,
      solo,
      playerWon,
      canContinue: solo && playerWon && this.ladderIndex < LADDER.length - 1,
      runComplete: solo && playerWon && this.ladderIndex >= LADDER.length - 1
    };
    UI.showEnd(this.result);
  }

  continueLadder() {
    this.ladderIndex++;
    this.applyLadder(this.ladderIndex);
    this.coinsEarned = 0;
    this.result = null;
    this.round = 1;
    this.p1.wins = 0;
    this.p2.wins = 0;
    this.startRound();
  }

  addCoins(n) {
    Store.data.coins += n;
    Store.save();
  }

  /* ----------------------------- helpers ----------------------------- */

  opponentOf(f) {
    return f === this.p1 ? this.p2 : this.p1;
  }

  surfaceY(x, y) {
    let best = GROUND_Y;
    for (const p of this.platforms) {
      if (x > p.x - 10 && x < p.x + p.w + 10 && p.y >= y - 4 && p.y < best) best = p.y;
    }
    return best;
  }

  nearestWeapon(f) {
    let best = null;
    let bestD = Infinity;
    for (const w of this.groundWeapons) {
      if (!w.alive) continue;
      const d = Math.abs(w.x - f.x) + Math.abs(w.y - f.y) * 0.5;
      if (d < bestD) {
        bestD = d;
        best = w;
      }
    }
    return best;
  }

  hazardDanger(f) {
    const h = this.hazard;
    if (!h) return false;
    const d = Math.abs(f.x - h.x);
    if (!h.exploded) return h.timer < 7 && d < 230;
    return h.ring < 500;
  }

  /* ----------------------------- spawning ----------------------------- */

  ownedWeaponPool() {
    const owned = Store.data.owned.filter((id) => id !== 'fist');
    return owned.length ? owned : ['hammer'];
  }

  spawnInitialWeapons() {
    const pool = this.ownedWeaponPool();
    const spots = WEAPON_SPOTS.slice();
    for (let i = 0; i < 2; i++) {
      const spot = spots.splice(randInt(0, spots.length - 1), 1)[0];
      this.spawnGroundWeapon(spot.x, spot.y, pick(pool));
    }
  }

  spawnGroundWeapon(x, y, id) {
    this.groundWeapons.push({ id, x, y, alive: true, bob: rand(0, TAU) });
    while (this.groundWeapons.length > 5) this.groundWeapons.shift();
  }

  spawnPickup(spotIndex) {
    const spot = PICKUP_SPOTS[spotIndex];
    const types = ['shield', 'boost', 'health'];
    const type = pick(types);
    this.pickups.push({ type, x: spot.x, y: spot.y, spot: spotIndex, bob: rand(0, TAU) });
  }

  spawnThrownBomb(fighter, action) {
    const w = fighter.weapon;
    const isSuper = !!action.isSuper;
    this.projectiles.push({
      x: fighter.x + fighter.facing * 22,
      y: fighter.y - 64,
      vx: fighter.facing * (isSuper ? rand(280, 430) : 470),
      vy: isSuper ? rand(-520, -360) : -260,
      angle: 0,
      spin: rand(-8, 8),
      owner: fighter,
      fuse: 1.1,
      age: 0,
      damage: (isSuper ? w.super.damage : w.throwDamage) * fighter.damageScale,
      radius: isSuper ? w.super.radius : w.throwRadius,
      knockback: isSuper ? w.super.knockback : w.throwKnockback,
      bounces: 0
    });
  }

  spawnHazard() {
    let x = rand(320, W - 320);
    for (let i = 0; i < 10; i++) {
      const candidate = rand(320, W - 320);
      if (!this.pickups.some((p) => Math.abs(p.x - candidate) < 150)) {
        x = candidate;
        break;
      }
    }
    this.hazard = {
      x,
      y: -40,
      vx: rand(-140, 140),
      vy: 0,
      timer: 30,
      exploded: false,
      ring: 0,
      ringSpeed: 1150,
      hitSet: new Set(),
      lastTick: 30
    };
    this.setBanner('BOMB INCOMING', 1.4);
  }

  explodeHazard() {
    const h = this.hazard;
    if (!h || h.exploded) return;
    h.exploded = true;
    h.ring = 12;
    Sound.explode();
    this.shake(26, 0.7);
    this.particles.ring(h.x, h.y, 520, '#ff7a45', 0.6, 8);
    this.particles.spark(h.x, h.y, 30, '#ffb347', 0, 1.6);
    this.particles.dust(h.x, h.y, 16);
  }

  /* ------------------------------ combat ------------------------------ */

  applyHit(attacker, target, damage, knockback, dir, action) {
    if (this.phase !== 'fight' || target.ko) return;
    const isSuper = !!(action && action.isSuper);

    if (target.shieldTimer > 0) {
      Sound.block();
      this.particles.spark(target.x, target.y - 56, 9, '#7fd4ff', -dir, 0.9);
      this.particles.text(target.x, target.y - 112, 'BLOCK', '#7fd4ff');
      this.shake(4, 0.12);
      return;
    }

    const dmg = Math.max(1, Math.round(damage));
    target.takeDamage(dmg, dir, this);
    target.vx = dir * knockback;
    target.vy = Math.min(target.vy, -knockback * 0.34);
    target.onGround = false;

    this.hitstop = isSuper ? 0.11 : 0.06;
    this.shake(clamp(4 + dmg * 0.75, 5, 22), 0.22);
    this.particles.spark(target.x - dir * 8, target.y - 58, isSuper ? 24 : 12, isSuper ? '#ffe08a' : '#ffd166', dir, isSuper ? 1.6 : 1);
    this.particles.ring(target.x, target.y - 58, isSuper ? 96 : 52, isSuper ? '#ffd166' : '#ffffff', 0.26, 4);
    if (isSuper) Sound.superHit();
    else Sound.hit(dmg / 12);

    if (target.health <= 0) this.onKO(attacker, target);
  }

  shake(mag, dur) {
    this.shakeMag = Math.max(this.shakeMag, mag);
    this.shakeTime = Math.max(this.shakeTime, dur);
  }

  /* ------------------------------ update ------------------------------ */

  update(dt) {
    if (this.phase === 'menu' || this.phase === 'paused' || this.phase === 'over') {
      this.particles.update(dt);
      return;
    }

    this.shakeTime = Math.max(0, this.shakeTime - dt);
    if (this.shakeTime <= 0) this.shakeMag = 0;
    if (this.hitstop > 0) {
      this.hitstop -= dt;
      return;
    }

    this.time += dt;
    this.bannerTimer = Math.max(0, this.bannerTimer - dt);
    this.particles.update(dt);
    this.updateHazard(dt);
    this.updateProjectiles(dt);
    this.updatePickups(dt);
    this.updateGroundWeapons(dt);

    if (this.phase === 'intro') {
      this.introTimer -= dt;
      if (this.introTimer <= 0) {
        this.phase = 'fight';
        this.setBanner('FIGHT!', 0.7);
      }
    }

    const active = this.phase === 'fight';
    const c1 = active ? (this.p1.isAI ? this.ai.update(dt, this.p1, this.p2, this) : Input.control('p1')) : blankControl();
    const c2 = active ? (this.p2.isAI ? this.ai.update(dt, this.p2, this.p1, this) : Input.control('p2')) : blankControl();

    this.p1.update(dt, c1, this);
    this.p2.update(dt, c2, this);
    this.separateFighters();

    if (this.phase === 'ko') {
      this.koTimer -= dt;
      if (this.koTimer <= 0) this.afterKO();
    }
  }

  separateFighters() {
    const a = this.p1;
    const b = this.p2;
    if (a.ko || b.ko) return;
    const minDist = FIGHTER.halfW * 2;
    const dx = b.x - a.x;
    const dist = Math.abs(dx);
    if (dist >= minDist) return;
    const push = (minDist - dist) * 0.5;
    const dir = dx >= 0 ? 1 : -1;
    a.x = clamp(a.x - dir * push, WALL_L + FIGHTER.halfW, WALL_R - FIGHTER.halfW);
    b.x = clamp(b.x + dir * push, WALL_L + FIGHTER.halfW, WALL_R - FIGHTER.halfW);
  }

  updateHazard(dt) {
    if (!this.hazard) {
      if (this.phase === 'fight') {
        this.hazardTimer -= dt;
        if (this.hazardTimer <= 0) {
          this.hazardTimer = rand(16, 24);
          this.spawnHazard();
        }
      }
      return;
    }

    const h = this.hazard;

    if (h.exploded) {
      h.ring += h.ringSpeed * dt;
      for (const f of [this.p1, this.p2]) {
        if (f.ko || h.hitSet.has(f)) continue;
        const d = Math.hypot(f.x - h.x, f.y - FIGHTER.height * 0.45 - h.y);
        if (d < h.ring) {
          h.hitSet.add(f);
          this.hazardKill(f);
        }
      }
      if (h.ring > 1800) this.hazard = null;
      return;
    }

    h.vy += 1900 * dt;
    h.x += h.vx * dt;
    h.y += h.vy * dt;

    if (h.x < WALL_L + 14) {
      h.x = WALL_L + 14;
      h.vx = Math.abs(h.vx) * 0.7;
    } else if (h.x > WALL_R - 14) {
      h.x = WALL_R - 14;
      h.vx = -Math.abs(h.vx) * 0.7;
    }
    if (h.y > GROUND_Y - 14) {
      h.y = GROUND_Y - 14;
      h.vy = -Math.abs(h.vy) * 0.55;
      if (Math.abs(h.vy) < 60) h.vy = 0;
      h.vx *= 0.96;
    }

    h.timer -= dt;
    const whole = Math.ceil(h.timer);
    if (whole <= 5 && whole < h.lastTick) {
      h.lastTick = whole;
      Sound.tick();
    }
    if (h.timer <= 0) this.explodeHazard();
  }

  hazardKill(f) {
    if (this.phase !== 'fight') return;
    const other = this.opponentOf(f);
    const dir = f.x >= this.hazard.x ? 1 : -1;
    f.health = 0;
    f.knockOut(dir, this);
    this.particles.spark(f.x, f.y - 50, 20, '#ff7a45', dir, 1.4);
    this.shake(18, 0.4);
    this.onKO(other, f);
  }

  updateProjectiles(dt) {
    for (let i = this.projectiles.length - 1; i >= 0; i--) {
      const p = this.projectiles[i];
      p.fuse -= dt;
      p.vy += 1900 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.angle += p.spin * dt;

      if (p.x < WALL_L + 9) {
        p.x = WALL_L + 9;
        p.vx = Math.abs(p.vx) * 0.55;
        p.spin *= -0.7;
      } else if (p.x > WALL_R - 9) {
        p.x = WALL_R - 9;
        p.vx = -Math.abs(p.vx) * 0.55;
        p.spin *= -0.7;
      }
      if (p.y > GROUND_Y - 9) {
        p.y = GROUND_Y - 9;
        p.vy = -Math.abs(p.vy) * 0.42;
        p.vx *= 0.7;
        p.bounces++;
        if (Math.abs(p.vy) < 50) p.vy = 0;
      }

      p.age += dt;
      const target = p.owner === this.p1 ? this.p2 : this.p1;
      const near = !target.ko && Math.hypot(target.x - p.x, target.y - FIGHTER.height * 0.45 - p.y) < 34;
      if (p.fuse <= 0 || (p.age > 0.12 && near)) {
        this.explodeThrown(p);
        this.projectiles.splice(i, 1);
      }
    }
  }

  explodeThrown(p) {
    Sound.explode();
    this.shake(12, 0.3);
    this.particles.ring(p.x, p.y, p.radius * 1.7, '#ff9a4d', 0.32, 5);
    this.particles.spark(p.x, p.y, 16, '#ffb347', 0, 1.2);
    this.particles.dust(p.x, p.y, 8);

    for (const f of [this.p1, this.p2]) {
      if (f.ko) continue;
      const d = Math.hypot(f.x - p.x, f.y - FIGHTER.height * 0.45 - p.y);
      if (d > p.radius) continue;
      const dir = f.x >= p.x ? 1 : -1;
      const falloff = clamp(1 - (d / p.radius) * 0.45, 0.5, 1);
      this.applyHit(p.owner, f, p.damage * falloff, p.knockback, dir, { isSuper: false });
    }
  }

  updatePickups(dt) {
    for (let i = 0; i < PICKUP_SPOTS.length; i++) {
      if (this.pickups.some((p) => p.spot === i)) continue;
      this.pickupTimers[i] -= dt;
      if (this.pickupTimers[i] <= 0) {
        const blocked = this.hazard && !this.hazard.exploded && Math.abs(this.hazard.x - PICKUP_SPOTS[i].x) < 140;
        if (blocked) this.pickupTimers[i] = 1.5;
        else this.spawnPickup(i);
      }
    }

    for (let i = this.pickups.length - 1; i >= 0; i--) {
      const p = this.pickups[i];
      p.bob += dt * 3;
      let taken = null;
      for (const f of [this.p1, this.p2]) {
        if (f.ko) continue;
        if (Math.abs(f.x - p.x) < 34 && Math.abs(f.y - p.y) < 70) {
          taken = f;
          break;
        }
      }
      if (!taken) continue;

      if (p.type === 'shield') {
        taken.shieldTimer = 6;
        this.particles.text(taken.x, taken.y - 110, 'SHIELD', '#7fd4ff');
      } else if (p.type === 'boost') {
        taken.boostTimer = 8;
        this.particles.text(taken.x, taken.y - 110, 'POWER', '#ff9a4d');
      } else {
        taken.health = Math.min(taken.maxHealth, taken.health + 30);
        this.particles.text(taken.x, taken.y - 110, '+30', '#58e08a');
      }
      Sound.pickup();
      this.particles.spark(p.x, p.y - 28, 8, '#ffffff', 0, 0.7);
      this.pickupTimers[p.spot] = rand(PICKUP_RESPAWN[0], PICKUP_RESPAWN[1]);
      this.pickups.splice(i, 1);
    }
  }

  updateGroundWeapons(dt) {
    for (const w of this.groundWeapons) w.bob += dt * 2.4;

    for (const f of [this.p1, this.p2]) {
      if (f.ko || f.weaponCooldown > 0) continue;
      for (let i = this.groundWeapons.length - 1; i >= 0; i--) {
        const w = this.groundWeapons[i];
        if (!w.alive) continue;
        if (Math.abs(f.x - w.x) > 36 || Math.abs(f.y - w.y) > 70) continue;
        if (f.weapon.id === w.id) continue;

        if (f.weapon.id !== 'fist') {
          const dropX = clamp(f.x - f.facing * 34, WALL_L + 20, WALL_R - 20);
          this.spawnGroundWeapon(dropX, this.surfaceY(dropX, f.y), f.weapon.id);
        }
        f.weaponCooldown = 0.45;
        w.alive = false;
        f.weapon = WEAPONS[w.id];
        f.action = null;
        f.attackCharge = Math.min(f.attackCharge, 0.4);
        this.groundWeapons.splice(i, 1);
        Sound.pickup();
        this.particles.text(f.x, f.y - 112, WEAPONS[w.id].name.toUpperCase(), '#ffd166');
        break;
      }
    }
  }
}
