'use strict';

/* =========================================================================
   Slapstick - screens, shop, end-of-match, boot, main loop
   ========================================================================= */

/**
 * Rewarded-ad placeholder. THIS IS THE ONE PLACE the portal SDK call goes.
 *
 * Replace the body below with the portal's rewarded ad call, for example:
 *     const ok = await PokiSDK.rewardedBreak();
 *     return ok === true;
 * It must resolve true only when the player watched the ad to the end.
 * Nothing in the game grants doubled coins before this resolves true.
 */
function showRewardedAd() {
  return Promise.resolve(true);
}

const WEAPON_ICON_LENGTH = { fist: 16, hammer: 50, sword: 60, bat: 48, spear: 72, bomb: 22 };

const UI = {
  screens: {},
  endResult: null,
  endResolved: false,
  current: 'menu',

  init() {
    this.screens.menu = document.getElementById('screen-menu');
    this.screens.shop = document.getElementById('screen-shop');
    this.screens.end = document.getElementById('screen-end');
    this.screens.pause = document.getElementById('screen-pause');

    this.el = {
      menuCoins: document.getElementById('menuCoins'),
      shopCoins: document.getElementById('shopCoins'),
      shopMsg: document.getElementById('shopMsg'),
      weaponGrid: document.getElementById('weaponGrid'),
      endTitle: document.getElementById('endTitle'),
      endSub: document.getElementById('endSub'),
      endCoins: document.getElementById('endCoins'),
      endMsg: document.getElementById('endMsg'),
      btnCollect: document.getElementById('btnCollect'),
      btnDouble: document.getElementById('btnDouble'),
      btnEndMenu: document.getElementById('btnEndMenu'),
      pauseBtn: document.getElementById('pauseBtn')
    };

    document.getElementById('btn2p').addEventListener('click', () => this.startGame('versus'));
    document.getElementById('btnSolo').addEventListener('click', () => this.startGame('solo'));
    document.getElementById('btnShop').addEventListener('click', () => {
      Sound.init();
      Sound.click();
      this.showScreen('shop');
      this.refreshShop();
    });
    document.getElementById('btnShopBack').addEventListener('click', () => {
      Sound.click();
      this.showScreen('menu');
      this.updateCoins();
    });
    document.getElementById('btnOpenBox').addEventListener('click', () => this.openBox());
    this.el.btnCollect.addEventListener('click', () => this.collectEnd(false));
    this.el.btnDouble.addEventListener('click', () => this.collectEnd(true));
    this.el.btnEndMenu.addEventListener('click', () => {
      if (!this.endResolved) this.applyEndCoins(1);
      this.goToMenu();
    });

    document.getElementById('btnResume').addEventListener('click', () => {
      Sound.click();
      this.resume();
    });
    document.getElementById('btnQuit').addEventListener('click', () => {
      Sound.click();
      this.goToMenu();
    });
    this.el.pauseBtn.addEventListener('click', () => this.togglePause());

    document.querySelectorAll('.swatch').forEach((sw) => {
      sw.addEventListener('click', () => {
        const player = sw.dataset.player;
        const skin = Number(sw.dataset.skin);
        if (player === 'p1') Store.data.p1Skin = skin;
        else Store.data.p2Skin = skin;
        Store.save();
        Sound.init();
        Sound.click();
        this.refreshSkins();
      });
    });

    this.superButtons = {
      p1: document.querySelector('.tbtn-super[data-player="p1"]'),
      p2: document.querySelector('.tbtn-super[data-player="p2"]')
    };

    this.buildWeaponGrid();
    this.refreshSkins();
    this.updateCoins();
    this.showScreen('menu');
  },

  showScreen(name) {
    for (const key of Object.keys(this.screens)) {
      this.screens[key].classList.toggle('hidden', key !== name);
    }
    this.current = name;
  },

  refreshSkins() {
    document.querySelectorAll('.swatch').forEach((sw) => {
      const player = sw.dataset.player;
      const skin = Number(sw.dataset.skin);
      const active = player === 'p1' ? Store.data.p1Skin === skin : Store.data.p2Skin === skin;
      sw.classList.toggle('active', active);
    });
  },

  updateCoins() {
    this.el.menuCoins.textContent = String(Store.data.coins);
    this.el.shopCoins.textContent = String(Store.data.coins);
  },

  buildWeaponGrid() {
    this.el.weaponGrid.innerHTML = '';
    this.cards = {};
    for (const id of WEAPON_ORDER) {
      const card = document.createElement('div');
      card.className = 'wcard';
      const cv = document.createElement('canvas');
      cv.width = 148;
      cv.height = 80;
      const g = cv.getContext('2d');
      const len = WEAPON_ICON_LENGTH[id];
      g.translate((cv.width - len * 1.6) / 2, 44);
      g.scale(1.6, 1.6);
      drawWeaponShape(g, id, '#ffe6b8', 1);
      const label = document.createElement('span');
      label.textContent = WEAPONS[id].name;
      const tag = document.createElement('em');
      card.appendChild(cv);
      card.appendChild(label);
      card.appendChild(tag);
      this.el.weaponGrid.appendChild(card);
      this.cards[id] = { card, tag };
    }
    this.refreshShop();
  },

  refreshShop() {
    for (const id of WEAPON_ORDER) {
      const owned = Store.data.owned.includes(id);
      const entry = this.cards[id];
      entry.card.classList.toggle('owned', owned);
      entry.card.classList.toggle('locked', !owned);
      entry.tag.textContent = owned ? 'OWNED' : '';
    }
    this.updateCoins();
  },

  openBox() {
    Sound.init();
    const cost = 150;
    if (Store.data.coins < cost) {
      Sound.block();
      this.el.shopMsg.textContent = 'Not enough coins. Win fights to earn more.';
      return;
    }
    Store.data.coins -= cost;
    const missing = BOX_WEAPONS.filter((id) => !Store.data.owned.includes(id));
    if (missing.length === 0) {
      Store.data.coins += 40;
      Store.save();
      Sound.coin();
      this.el.shopMsg.textContent = 'Duplicate: everything is unlocked. Refunded 40 coins.';
    } else {
      const won = pick(BOX_WEAPONS);
      if (Store.data.owned.includes(won)) {
        Store.data.coins += 40;
        Sound.coin();
        this.el.shopMsg.textContent = 'Duplicate ' + WEAPONS[won].name + ': refunded 40 coins.';
      } else {
        Store.data.owned.push(won);
        Sound.pickup();
        this.el.shopMsg.textContent = 'Unlocked ' + WEAPONS[won].name + '! It now spawns in the arena.';
      }
      Store.save();
    }
    this.refreshShop();
  },

  startGame(mode) {
    Sound.init();
    Sound.click();
    game.p1.skin = Store.data.p1Skin;
    game.p2.skin = Store.data.p2Skin;
    game.coinsEarned = 0;
    this.showScreen(null);
    game.startMatch(mode);
  },

  showEnd(result) {
    this.endResult = result;
    this.endResolved = false;
    this.el.endTitle.textContent = result.title;
    this.el.endSub.textContent = result.sub;
    this.el.endCoins.textContent = String(result.coins);
    this.el.endMsg.textContent = result.runComplete ? 'Ladder cleared.' : '\u00a0';
    this.el.btnCollect.textContent = result.canContinue ? 'COLLECT & NEXT FIGHT' : 'COLLECT';
    this.el.btnCollect.disabled = false;
    this.el.btnDouble.disabled = false;
    this.showScreen('end');
    Sound.coin();
  },

  applyEndCoins(multiplier) {
    if (this.endResolved || !this.endResult) return 0;
    this.endResolved = true;
    const total = this.endResult.coins * multiplier;
    game.addCoins(total);
    game.coinsEarned = 0;
    this.updateCoins();
    return total;
  },

  collectEnd(withAd) {
    if (this.endResolved) return;
    if (!withAd) {
      Sound.click();
      this.applyEndCoins(1);
      this.continueAfterEnd();
      return;
    }

    this.el.btnCollect.disabled = true;
    this.el.btnDouble.disabled = true;
    this.el.endMsg.textContent = 'Loading ad...';

    showRewardedAd().then((completed) => {
      if (completed === true && !this.endResolved) {
        this.applyEndCoins(2);
        Sound.coin();
        this.continueAfterEnd();
      } else if (!this.endResolved) {
        this.el.btnCollect.disabled = false;
        this.el.btnDouble.disabled = false;
        this.el.endMsg.textContent = 'No ad finished, so no doubling. Collect normally.';
      }
    }).catch(() => {
      if (!this.endResolved) {
        this.el.btnCollect.disabled = false;
        this.el.btnDouble.disabled = false;
        this.el.endMsg.textContent = 'No ad available, so no doubling. Collect normally.';
      }
    });
  },

  continueAfterEnd() {
    if (this.endResult && this.endResult.canContinue) {
      this.showScreen(null);
      game.continueLadder();
    } else {
      this.goToMenu();
    }
  },

  goToMenu() {
    game.phase = 'menu';
    game.result = null;
    game.coinsEarned = 0;
    game.p1.wins = 0;
    game.p2.wins = 0;
    game.p1.reset(380, GROUND_Y);
    game.p2.reset(900, GROUND_Y);
    game.p2.maxHealth = 100;
    game.p2.name = 'P2';
    game.p1.name = 'P1';
    game.p2.isAI = false;
    game.projectiles.length = 0;
    game.pickups.length = 0;
    game.groundWeapons.length = 0;
    game.particles.clear();
    game.hazard = null;
    document.body.classList.remove('solo');
    Input.clear();
    this.refreshSkins();
    this.updateCoins();
    this.showScreen('menu');
  },

  togglePause() {
    if (game.phase === 'paused') {
      this.resume();
    } else if (game.phase === 'intro' || game.phase === 'fight' || game.phase === 'ko') {
      game.pausedFrom = game.phase;
      game.phase = 'paused';
      this.showScreen('pause');
    }
  },

  resume() {
    if (game.phase !== 'paused') return;
    game.phase = game.pausedFrom || 'fight';
    this.showScreen(null);
  },

  syncTouch() {
    this.superButtons.p1.classList.toggle('ready', game.p1.superCharge >= 1 && !game.p1.ko);
    this.superButtons.p2.classList.toggle('ready', game.p2.superCharge >= 1 && !game.p2.ko);
  },

  syncPauseButton() {
    const playing = game.phase === 'intro' || game.phase === 'fight' || game.phase === 'ko' || game.phase === 'paused';
    this.el.pauseBtn.classList.toggle('show', playing && this.current !== 'pause');
  }
};

/* --------------------------------- boot --------------------------------- */

Store.load();

const game = new Game();
game.p1.skin = Store.data.p1Skin;
game.p2.skin = Store.data.p2Skin;

const touchQuery = new URLSearchParams(window.location.search).get('touch');
if (touchQuery === '1' || navigator.maxTouchPoints > 0 || 'ontouchstart' in window) {
  document.body.classList.add('touch');
}

Input.init();
Input.onPause = () => UI.togglePause();
UI.init();
resizeCanvas();

window.addEventListener('pointerdown', () => Sound.init(), { once: true });
window.addEventListener('keydown', () => Sound.init(), { once: true });

let lastFrame = 0;

function frame(now) {
  if (!lastFrame) lastFrame = now;
  let dt = (now - lastFrame) / 1000;
  lastFrame = now;
  dt = Math.min(dt, 0.05);

  game.update(dt);
  Input.endFrame();
  game.render();
  UI.syncPauseButton();
  UI.syncTouch();
  requestAnimationFrame(frame);
}

requestAnimationFrame(frame);
