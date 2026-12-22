'use strict';

/* =========================================================================
   Slapstick - weapons, skins, weapon drawing
   ========================================================================= */

const SKINS = [
  { name: 'Amber', body: '#ffb347', accent: '#ffe6b8', dark: '#b8701c' },
  { name: 'Crimson', body: '#ff5c6c', accent: '#ffc6cd', dark: '#a12a38' },
  { name: 'Frost', body: '#6fe3ff', accent: '#d2f7ff', dark: '#2b8ba4' }
];

/* chargeTime is the light-attack recharge; super charges on its own timer. */
const WEAPONS = {
  fist: {
    id: 'fist',
    name: 'Fist',
    kind: 'melee',
    reach: 62,
    damage: 8,
    knockback: 330,
    chargeTime: 0.9,
    swingTime: 0.26,
    hitFrom: 0.24,
    hitTo: 0.62,
    swingSound: 0.9,
    super: {
      name: 'Meteor Punch',
      damage: 22,
      reach: 88,
      knockback: 860,
      dur: 0.55,
      hitFrom: 0.28,
      hitTo: 0.52,
      dash: 620,
      dashUntil: 0.34,
      hitstop: 0.14
    }
  },
  hammer: {
    id: 'hammer',
    name: 'Hammer',
    kind: 'melee',
    reach: 86,
    damage: 17,
    knockback: 580,
    chargeTime: 1.45,
    swingTime: 0.46,
    hitFrom: 0.4,
    hitTo: 0.66,
    swingSound: 1.6,
    super: {
      name: 'Ground Slam',
      damage: 20,
      aoe: 215,
      knockback: 720,
      dur: 0.8,
      hitFrom: 0.42,
      hitTo: 0.62,
      hitstop: 0.16
    }
  },
  sword: {
    id: 'sword',
    name: 'Sword',
    kind: 'melee',
    reach: 102,
    damage: 11,
    knockback: 350,
    chargeTime: 0.8,
    swingTime: 0.24,
    hitFrom: 0.2,
    hitTo: 0.58,
    swingSound: 0.8,
    super: {
      name: 'Blade Rush',
      damage: 8,
      reach: 108,
      knockback: 280,
      dur: 0.62,
      hitFrom: 0.14,
      hitTo: 0.78,
      dash: 940,
      dashUntil: 0.44,
      hits: 3,
      hitInterval: 0.14,
      hitstop: 0.06
    }
  },
  bat: {
    id: 'bat',
    name: 'Bat',
    kind: 'melee',
    reach: 90,
    damage: 13,
    knockback: 470,
    chargeTime: 1,
    swingTime: 0.3,
    hitFrom: 0.28,
    hitTo: 0.6,
    swingSound: 1.2,
    super: {
      name: 'Home Run',
      damage: 18,
      reach: 104,
      knockback: 1280,
      dur: 0.62,
      hitFrom: 0.24,
      hitTo: 0.5,
      hitstop: 0.17
    }
  },
  spear: {
    id: 'spear',
    name: 'Spear',
    kind: 'melee',
    reach: 140,
    damage: 10,
    knockback: 390,
    chargeTime: 1.1,
    swingTime: 0.32,
    hitFrom: 0.2,
    hitTo: 0.58,
    swingSound: 0.7,
    super: {
      name: 'Charge Thrust',
      damage: 20,
      reach: 152,
      knockback: 660,
      dur: 0.6,
      hitFrom: 0.12,
      hitTo: 0.6,
      dash: 780,
      dashUntil: 0.4,
      hitstop: 0.12
    }
  },
  bomb: {
    id: 'bomb',
    name: 'Bomb',
    kind: 'throw',
    reach: 0,
    damage: 0,
    knockback: 0,
    chargeTime: 1.25,
    swingTime: 0.36,
    hitFrom: 0.9,
    hitTo: 1,
    swingSound: 0.6,
    throwDamage: 16,
    throwRadius: 80,
    throwKnockback: 540,
    super: {
      name: 'Cluster Bomb',
      damage: 14,
      radius: 86,
      knockback: 500,
      dur: 0.5,
      count: 3
    }
  }
};

const WEAPON_ORDER = ['fist', 'hammer', 'sword', 'bat', 'spear', 'bomb'];
const BOX_WEAPONS = ['hammer', 'sword', 'bat', 'spear', 'bomb'];

/* Draws a weapon in local space: grip at (0,0), weapon points along +x.
   Used for the fighter's hand and for the shop / ground icons. */
function drawWeaponShape(g, id, color, scale) {
  const s = scale || 1;
  g.save();
  g.scale(s, s);
  g.lineCap = 'round';
  g.lineJoin = 'round';

  if (id === 'fist') {
    g.fillStyle = color;
    g.beginPath();
    g.arc(7, 0, 7.5, 0, TAU);
    g.fill();
  } else if (id === 'hammer') {
    g.strokeStyle = '#8a6a45';
    g.lineWidth = 5;
    g.beginPath();
    g.moveTo(0, 0);
    g.lineTo(30, 0);
    g.stroke();
    g.fillStyle = color;
    g.beginPath();
    g.roundRect(28, -11, 20, 22, 4);
    g.fill();
    g.strokeStyle = 'rgba(0,0,0,.35)';
    g.lineWidth = 2;
    g.beginPath();
    g.moveTo(38, -9);
    g.lineTo(38, 9);
    g.stroke();
  } else if (id === 'sword') {
    g.strokeStyle = '#6b5334';
    g.lineWidth = 4;
    g.beginPath();
    g.moveTo(0, 0);
    g.lineTo(11, 0);
    g.stroke();
    g.strokeStyle = color;
    g.lineWidth = 3;
    g.beginPath();
    g.moveTo(11, -7);
    g.lineTo(11, 7);
    g.stroke();
    g.fillStyle = color;
    g.beginPath();
    g.moveTo(12, -3.5);
    g.lineTo(50, -2);
    g.lineTo(58, 0);
    g.lineTo(50, 2);
    g.lineTo(12, 3.5);
    g.closePath();
    g.fill();
  } else if (id === 'bat') {
    g.strokeStyle = color;
    g.lineWidth = 4;
    g.beginPath();
    g.moveTo(0, 0);
    g.lineTo(14, 0);
    g.stroke();
    g.fillStyle = color;
    g.beginPath();
    g.moveTo(12, -3.2);
    g.lineTo(40, -6.4);
    g.lineTo(46, -5.6);
    g.lineTo(46, 5.6);
    g.lineTo(40, 6.4);
    g.lineTo(12, 3.2);
    g.closePath();
    g.fill();
  } else if (id === 'spear') {
    g.strokeStyle = '#8a6a45';
    g.lineWidth = 3.5;
    g.beginPath();
    g.moveTo(0, 0);
    g.lineTo(56, 0);
    g.stroke();
    g.fillStyle = color;
    g.beginPath();
    g.moveTo(55, -5);
    g.lineTo(70, 0);
    g.lineTo(55, 5);
    g.closePath();
    g.fill();
  } else if (id === 'bomb') {
    g.fillStyle = '#46536f';
    g.beginPath();
    g.arc(8, 0, 9, 0, TAU);
    g.fill();
    g.strokeStyle = color;
    g.lineWidth = 2;
    g.beginPath();
    g.arc(8, 0, 9, 0, TAU);
    g.stroke();
    g.strokeStyle = '#8a6a45';
    g.lineWidth = 2;
    g.beginPath();
    g.moveTo(8, -9);
    g.quadraticCurveTo(14, -16, 18, -12);
    g.stroke();
  }

  g.restore();
}
