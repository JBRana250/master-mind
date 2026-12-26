const BOARD_SIZE = 8;
const BENCH_SIZE = 8;
const STARTING_GOLD = 10;

const INITIAL_UNITS = [
  { id: 'PlayerPawn', troopId: 'pawn', x: 2, y: 3, team: 'player', star: 1, benchSlot: -1 },
  { id: 'PlayerPawn2', troopId: 'pawn', x: 4, y: 1, team: 'player', star: 1, benchSlot: -1 },
  { id: 'PlayerKnight', troopId: 'knight', x: 1, y: 0, team: 'player', star: 1, benchSlot: -1 },
  { id: 'PlayerBishop', troopId: 'bishop', x: 5, y: 0, team: 'player', star: 2, benchSlot: -1 },
  { id: 'PlayerRook', troopId: 'rook', x: 3, y: 0, team: 'player', star: 1, benchSlot: -1 },
  { id: 'EnemyPawn', troopId: 'pawn', x: 3, y: 4, team: 'enemy', star: 1, benchSlot: -1 },
  { id: 'EnemyKnight', troopId: 'knight', x: 5, y: 5, team: 'enemy', star: 1, benchSlot: -1 },
  { id: 'EnemyBishop', troopId: 'bishop', x: 2, y: 6, team: 'enemy', star: 2, benchSlot: -1 },
  { id: 'EnemyRook', troopId: 'rook', x: 4, y: 7, team: 'enemy', star: 3, benchSlot: -1 },
];

const boardGrid = document.getElementById('boardGrid');
const boardRig = document.getElementById('boardRig');
const viewport = document.getElementById('viewport');
const statusText = document.getElementById('statusText');
const eventLogText = document.getElementById('eventLogText');
const toggleDeployBtn = document.getElementById('toggleDeployBtn');
const repositionBtn = document.getElementById('repositionBtn');
const shopLvBtn = document.getElementById('shopLvBtn');
const rotLeftBtn = document.getElementById('rotLeftBtn');
const rotRightBtn = document.getElementById('rotRightBtn');
const resetCamBtn = document.getElementById('resetCamBtn');
const resetBoardBtn = document.getElementById('resetBoardBtn');
const benchRow = document.getElementById('benchRow');
const benchCountLabel = document.getElementById('benchCountLabel');
const shopRow = document.getElementById('shopRow');
const shopPlaque = document.getElementById('shopPlaque');
const rerollBtn = document.getElementById('rerollBtn');
const lockBtn = document.getElementById('lockBtn');

let troopsList = [];
let troopsById = {};
let starMultipliers = { 1: { hp: 1, attack: 1, agility: 1 }, 2: { hp: 1.8, attack: 1.8, agility: 1 }, 3: { hp: 3.24, attack: 3.24, agility: 1 } };
let mergeCount = 3;
let shopConfig = { shop_size: 5, reroll_cost: 2, levels: [{ level: 1, odds: { '1': 1.0 } }] };

let units = [];
let nextUnitUid = 1;
let deploymentVisible = true;
let repositionMode = false;
let selectedUnitId = null;
let selectedBenchSlot = -1;
let selectedTile = null;
let hoveredTile = { x: 2, y: 3 };
let legalMoves = [];
let captureTiles = [];
let hitUnitIds = new Set();

let gold = STARTING_GOLD;
let shopLevel = 1;
let shopLocked = false;
let shopOffers = [];

let camYaw = 0;
let camPitch = 36;
let camZoom = 0.94;
let isOrbitDragging = false;
let lastPointer = { x: 0, y: 0 };

function isInBounds(x, y) {
  return x >= 0 && x < BOARD_SIZE && y >= 0 && y < BOARD_SIZE;
}

function getUnitAt(x, y) {
  return units.find((u) => u.benchSlot === -1 && u.x === x && u.y === y) || null;
}

function getUnitAtBench(slot) {
  return units.find((u) => u.benchSlot === slot) || null;
}

function getUnitById(id) {
  return units.find((u) => u.id === id) || null;
}

function getFirstFreeBenchSlot() {
  for (let i = 0; i < BENCH_SIZE; i += 1) {
    if (!getUnitAtBench(i)) return i;
  }
  return -1;
}

function computeStats(troopId, star) {
  const def = troopsById[troopId];
  const mult = starMultipliers[star] || { hp: 1, attack: 1, agility: 1 };
  return {
    hp: Math.round((def?.stats?.hp || 100) * mult.hp),
    attack: Math.round((def?.stats?.attack || 20) * mult.attack),
    agility: Math.round((def?.stats?.agility || 4) * mult.agility),
  };
}

function logEvent(msg) { eventLogText.textContent = msg; }
function setStatus(msg) { statusText.textContent = msg; }

function applyCameraTransform() {
  boardRig.style.transform = `scale(${camZoom.toFixed(3)}) rotateX(${camPitch.toFixed(2)}deg) rotateZ(${camYaw.toFixed(2)}deg)`;
  const billboards = boardRig.querySelectorAll('.unit-billboard');
  for (const el of billboards) {
    el.style.transform = `translateX(-50%) rotateZ(${(-camYaw).toFixed(2)}deg) rotateX(${(-camPitch).toFixed(2)}deg)`;
  }
  const pedestalSprites = boardRig.querySelectorAll('.pedestal-sprite');
  for (const el of pedestalSprites) {
    el.style.transform = `translate3d(0, -18%, 18px) rotateZ(${(-camYaw).toFixed(2)}deg) rotateX(${(-camPitch).toFixed(2)}deg)`;
  }
}

function getOddsForLevel(level) {
  const levels = shopConfig.levels || [];
  let best = levels[0]?.odds || { '1': 1.0 };
  for (const entry of levels) {
    if (entry.level === level) return entry.odds;
    if (entry.level <= level) best = entry.odds;
  }
  return best;
}

function rollCostTier(odds) {
  const keys = Object.keys(odds).sort((a, b) => Number(a) - Number(b));
  const total = keys.reduce((acc, k) => acc + Math.max(0, Number(odds[k])), 0);
  if (total <= 0) return Number(keys[0] || 1);
  let roll = Math.random() * total;
  let accum = 0;
  for (const k of keys) {
    accum += Math.max(0, Number(odds[k]));
    if (roll <= accum) return Number(k);
  }
  return Number(keys[keys.length - 1]);
}

function rollShop(freeRoll = false) {
  const cost = shopConfig.reroll_cost ?? 2;
  if (!freeRoll) {
    if (shopLocked) { setStatus('Unlock shop to reroll.'); return; }
    if (gold < cost) { setStatus(`Not enough gold (${cost}g needed).`); return; }
    gold -= cost;
    logEvent(`gold_changed: ${gold + cost} -> ${gold}`);
  }
  const odds = getOddsForLevel(shopLevel);
  const size = shopConfig.shop_size || 5;
  shopOffers = Array.from({ length: size }, () => {
    const tier = rollCostTier(odds);
    const pool = troopsList.filter((t) => t.cost === tier);
    const pickPool = pool.length ? pool : troopsList;
    const def = pickPool[Math.floor(Math.random() * pickPool.length)];
    return def ? { ...def, sold: false } : null;
  });
  if (!freeRoll) setStatus(`Rerolled shop (-${cost}g).`);
  renderAll();
}

function wouldTriggerMerge(troopId, star = 1) {
  if (star >= 3) return false;
  return units.filter((u) => u.team === 'player' && u.troopId === troopId && u.star === star).length >= mergeCount - 1;
}

function resolveAllMerges() {
  let merged = 0;
  while (true) {
    const playerUnits = units.filter((u) => u.team === 'player' && u.star < 3);
    const groups = new Map();
    for (const u of playerUnits) {
      const key = `${u.troopId}:${u.star}`;
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(u);
    }
    let found = null;
    for (const group of groups.values()) {
      if (group.length >= mergeCount) { found = group.slice(0, mergeCount); break; }
    }
    if (!found) break;
    const survivor = found.find((u) => u.benchSlot === -1) || found[0];
    const consumed = found.filter((u) => u !== survivor);
    units = units.filter((u) => !consumed.includes(u));
    survivor.star = Math.min(3, survivor.star + 1);
    const st = computeStats(survivor.troopId, survivor.star);
    const where = survivor.benchSlot === -1 ? `board (${survivor.x},${survivor.y})` : `bench B${survivor.benchSlot + 1}`;
    setStatus(`Merged ${survivor.troopId} → ${'★'.repeat(survivor.star)} on ${where} (HP ${st.hp} / ATK ${st.attack})`);
    logEvent(`units_merged: ${survivor.troopId} -> ${survivor.star}★`);
    merged += 1;
  }
  return merged;
}

function buyOffer(index) {
  const offer = shopOffers[index];
  if (!offer || offer.sold) return;
  if (gold < offer.cost) { setStatus(`Not enough gold (${offer.cost}g needed).`); return; }
  const freeSlot = getFirstFreeBenchSlot();
  if (freeSlot === -1 && !wouldTriggerMerge(offer.id, 1)) {
    setStatus('Bench is full! Deploy or merge troops first.');
    return;
  }
  const prevGold = gold;
  gold -= offer.cost;
  offer.sold = true;
  units.push({ id: `Player_${offer.id}_${nextUnitUid++}`, troopId: offer.id, x: -1, y: -1, team: 'player', star: 1, benchSlot: freeSlot });
  logEvent(`gold_changed: ${prevGold} -> ${gold}`);
  if (freeSlot !== -1) setStatus(`Bought ${offer.name} → B${freeSlot + 1}.`);
  resolveAllMerges();
  renderAll();
}

function computeUnitActions(unit) {
  const moves = [];
  const captures = [];
  if (!unit || unit.benchSlot !== -1) return { moves, captures };
  const def = troopsById[unit.troopId];
  if (!def || !def.movement) return { moves, captures };
  const m = def.movement;
  const ySign = unit.team === 'player' ? 1 : -1;
  const sepAtk = Array.isArray(m.attack_offsets);
  if (m.type === 'slide') {
    for (const dir of m.directions || []) {
      for (let d = 1; d <= (m.max_distance || 7); d += 1) {
        const cx = unit.x + dir[0] * d;
        const cy = unit.y + dir[1] * ySign * d;
        if (!isInBounds(cx, cy)) break;
        const occ = getUnitAt(cx, cy);
        if (!occ) moves.push({ x: cx, y: cy });
        else { if (occ.team !== unit.team && !sepAtk) captures.push({ x: cx, y: cy }); break; }
      }
    }
  } else {
    for (const off of m.offsets || []) {
      const cx = unit.x + off[0];
      const cy = unit.y + off[1] * ySign;
      if (!isInBounds(cx, cy)) continue;
      const occ = getUnitAt(cx, cy);
      if (!occ) moves.push({ x: cx, y: cy });
      else if (occ.team !== unit.team && !sepAtk) captures.push({ x: cx, y: cy });
    }
  }
  if (sepAtk) {
    for (const off of m.attack_offsets) {
      const cx = unit.x + off[0];
      const cy = unit.y + off[1] * ySign;
      if (!isInBounds(cx, cy)) continue;
      const occ = getUnitAt(cx, cy);
      if (occ && occ.team !== unit.team) captures.push({ x: cx, y: cy });
    }
  }
  return { moves, captures };
}

function getTileState(x, y) {
  if (selectedTile && selectedTile.x === x && selectedTile.y === y) return 'selected';
  if (captureTiles.some((t) => t.x === x && t.y === y)) return 'capture';
  if (legalMoves.some((t) => t.x === x && t.y === y)) return 'legal_move';
  if (deploymentVisible && y < 4) return 'deployment';
  return 'none';
}

function makeBillboard(unit, isSelected) {
  const b = document.createElement('div');
  b.className = `unit-billboard ${unit.team} ${isSelected ? 'selected' : ''} ${hitUnitIds.has(unit.id) ? 'hit' : ''}`;
  const stars = document.createElement('div');
  stars.className = `unit-stars star-${unit.star}`;
  stars.textContent = '★'.repeat(unit.star);
  b.appendChild(stars);
  const img = document.createElement('img');
  img.src = `/assets/troops/${unit.troopId}/${unit.troopId}.svg`;
  img.alt = `${unit.team} ${unit.troopId}`;
  img.draggable = false;
  b.appendChild(img);
  return b;
}

function renderBoard() {
  boardGrid.innerHTML = '';
  for (let y = BOARD_SIZE - 1; y >= 0; y -= 1) {
    for (let x = 0; x < BOARD_SIZE; x += 1) {
      const tile = document.createElement('div');
      tile.className = `tile ${(x + y) % 2 === 0 ? 'dark' : 'light'}`;
      tile.dataset.x = String(x);
      tile.dataset.y = String(y);
      tile.dataset.state = getTileState(x, y);
      if (hoveredTile && hoveredTile.x === x && hoveredTile.y === y) tile.classList.add('is-hovered');

      tile.innerHTML = `<div class="tile-state"></div><div class="tile-hover"></div><div class="unit-ring"></div><span class="tile-coord">${x},${y}</span>`;
      const unit = getUnitAt(x, y);
      if (unit) {
        const isSelected = unit.id === selectedUnitId;
        if (isSelected) tile.classList.add('has-selected-unit');
        tile.appendChild(makeBillboard(unit, isSelected));
      }
      tile.addEventListener('pointerenter', () => { hoveredTile = { x, y }; syncHoverClasses(); });
      tile.addEventListener('click', (e) => { e.stopPropagation(); activateTile(x, y); });
      boardGrid.appendChild(tile);
    }
  }
}

function renderBench() {
  benchRow.innerHTML = '';
  const occupied = units.filter((u) => u.benchSlot !== -1).length;
  benchCountLabel.textContent = `BENCH · ${occupied}/${BENCH_SIZE}`;
  for (let i = 0; i < BENCH_SIZE; i += 1) {
    const unit = getUnitAtBench(i);
    const slot = document.createElement('div');
    const isSel = selectedBenchSlot === i;
    slot.className = `bench-tile-3d ${i % 2 === 1 ? 'dark' : ''} ${isSel ? 'is-selected' : ''}`;
    slot.innerHTML = `<div class="unit-ring"></div><span class="tile-coord" style="color:#cbd5e1;">B${i + 1}</span>`;
    if (unit) slot.appendChild(makeBillboard(unit, isSel));
    slot.addEventListener('click', (e) => { e.stopPropagation(); activateBenchSlot(i); });
    benchRow.appendChild(slot);
  }
}

function renderShop() {
  const rerollCost = shopConfig.reroll_cost ?? 2;
  shopPlaque.textContent = `SHOP · ${gold}g · Lv.${shopLevel}`;
  rerollBtn.textContent = `Reroll ${rerollCost}g`;
  rerollBtn.classList.toggle('is-disabled', shopLocked || gold < rerollCost);
  lockBtn.textContent = shopLocked ? 'LOCKED' : 'Lock';
  lockBtn.classList.toggle('is-locked', shopLocked);
  shopLvBtn.textContent = `Shop Lv: ${shopLevel}`;
  repositionBtn.textContent = `Reposition: ${repositionMode ? 'On' : 'Off'}`;
  repositionBtn.classList.toggle('btn-active', repositionMode);
  toggleDeployBtn.textContent = `Deployment: ${deploymentVisible ? 'On' : 'Off'}`;
  toggleDeployBtn.classList.toggle('btn-active', deploymentVisible);

  shopRow.innerHTML = '';
  shopOffers.forEach((offer, idx) => {
    const ped = document.createElement('div');
    if (!offer || offer.sold) {
      ped.className = 'shop-pedestal-3d is-sold';
      ped.innerHTML = `<div class="pedestal-info" style="width:100%;text-align:center;"><div class="pedestal-name">SOLD</div></div>`;
      shopRow.appendChild(ped);
      return;
    }
    const unaffordable = gold < offer.cost;
    ped.className = `shop-pedestal-3d ${unaffordable ? 'is-unaffordable' : ''}`;
    ped.innerHTML = `
      <div class="pedestal-sprite"><img src="/assets/troops/${offer.id}/${offer.id}.svg" alt="${offer.name}" draggable="false" /></div>
      <div class="pedestal-info">
        <div class="pedestal-name">${offer.name}</div>
        <div class="pedestal-cost">${offer.cost}g</div>
        <div class="pedestal-stats">HP${offer.stats.hp} · A${offer.stats.attack}</div>
      </div>
    `;
    ped.addEventListener('click', (e) => { e.stopPropagation(); buyOffer(idx); });
    shopRow.appendChild(ped);
  });
}

function renderAll() {
  renderBoard();
  renderBench();
  renderShop();
  applyCameraTransform();
}

function syncHoverClasses() {
  for (const el of boardGrid.children) {
    el.classList.toggle('is-hovered', Boolean(hoveredTile && Number(el.dataset.x) === hoveredTile.x && Number(el.dataset.y) === hoveredTile.y));
  }
}

function deselect() {
  selectedUnitId = null;
  selectedBenchSlot = -1;
  selectedTile = null;
  legalMoves = [];
  captureTiles = [];
  renderAll();
}

function activateBenchSlot(slotIndex) {
  const boardSelected = getUnitById(selectedUnitId);
  if (boardSelected && boardSelected.team === 'player' && boardSelected.benchSlot === -1) {
    const oldX = boardSelected.x; const oldY = boardSelected.y;
    const benchUnit = getUnitAtBench(slotIndex);
    boardSelected.benchSlot = slotIndex; boardSelected.x = -1; boardSelected.y = -1;
    logEvent(`unit_removed: ${boardSelected.troopId} (${oldX},${oldY})`);
    if (benchUnit) {
      benchUnit.benchSlot = -1; benchUnit.x = oldX; benchUnit.y = oldY;
      setStatus(`Swapped ${boardSelected.troopId} ↔ ${benchUnit.troopId} (B${slotIndex + 1}).`);
    } else {
      setStatus(`Moved ${boardSelected.troopId} to bench B${slotIndex + 1}.`);
    }
    deselect();
    return;
  }
  if (selectedBenchSlot !== -1) {
    if (selectedBenchSlot === slotIndex) { deselect(); return; }
    const a = getUnitAtBench(selectedBenchSlot); const b = getUnitAtBench(slotIndex);
    if (a) a.benchSlot = slotIndex; if (b) b.benchSlot = selectedBenchSlot;
    setStatus(`Swapped bench B${selectedBenchSlot + 1} ↔ B${slotIndex + 1}.`);
    deselect();
    return;
  }
  const unit = getUnitAtBench(slotIndex);
  if (unit) {
    selectedUnitId = null; selectedTile = null; legalMoves = []; captureTiles = [];
    selectedBenchSlot = slotIndex; deploymentVisible = true;
    setStatus(`Selected ${unit.troopId} ${'★'.repeat(unit.star)} (B${slotIndex + 1}) — click a deployment tile.`);
    renderAll();
  }
}

function activateTile(x, y) {
  hoveredTile = { x, y };
  if (selectedBenchSlot !== -1) {
    const benchUnit = getUnitAtBench(selectedBenchSlot);
    if (!benchUnit) { deselect(); return; }
    if (y >= 4) { setStatus('Deploy only on player deployment tiles (rows 0–3).'); return; }
    const occ = getUnitAt(x, y);
    if (occ && occ.team === 'player') {
      occ.benchSlot = selectedBenchSlot; occ.x = -1; occ.y = -1;
      benchUnit.benchSlot = -1; benchUnit.x = x; benchUnit.y = y;
      setStatus(`Swapped ${benchUnit.troopId} ↔ ${occ.troopId} at (${x},${y}).`);
    } else if (!occ) {
      benchUnit.benchSlot = -1; benchUnit.x = x; benchUnit.y = y;
      setStatus(`Deployed ${benchUnit.troopId} to (${x},${y}).`);
      logEvent(`unit_placed: ${benchUnit.troopId} (${x},${y})`);
    }
    deselect();
    return;
  }

  const selected = getUnitById(selectedUnitId);
  if (selected && repositionMode && selected.team === 'player' && y < 4) {
    const occ = getUnitAt(x, y);
    if (!occ) { selected.x = x; selected.y = y; setStatus(`Moved ${selected.troopId} to (${x},${y}).`); deselect(); return; }
    if (occ !== selected && occ.team === 'player') {
      const tx = selected.x; const ty = selected.y; selected.x = occ.x; selected.y = occ.y; occ.x = tx; occ.y = ty;
      setStatus(`Swapped ${selected.troopId} ↔ ${occ.troopId}.`); deselect(); return;
    }
  }
  if (selected) {
    if (captureTiles.some((t) => t.x === x && t.y === y)) {
      const target = getUnitAt(x, y);
      if (target) { hitUnitIds.add(target.id); renderBoard(); applyCameraTransform(); setTimeout(() => { hitUnitIds.delete(target.id); deselect(); }, 220); return; }
      deselect(); return;
    }
    if (legalMoves.some((t) => t.x === x && t.y === y)) { selected.x = x; selected.y = y; deselect(); return; }
    if (selected.x === x && selected.y === y) { deselect(); return; }
  }
  const occ = getUnitAt(x, y);
  if (occ) {
    selectedBenchSlot = -1; selectedUnitId = occ.id; selectedTile = { x, y };
    const actions = computeUnitActions(occ); legalMoves = actions.moves; captureTiles = actions.captures;
    const st = computeStats(occ.troopId, occ.star);
    setStatus(`${occ.team === 'player' ? 'Player' : 'Enemy'} ${occ.troopId} ${'★'.repeat(occ.star)} · HP ${st.hp} / ATK ${st.attack} / AGI ${st.agility}`);
    renderAll(); return;
  }
  selectedUnitId = null; selectedBenchSlot = -1; legalMoves = []; captureTiles = []; selectedTile = { x, y }; renderAll();
}

function cycleShopLevel() {
  const maxLv = (shopConfig.levels || []).length || 5;
  shopLevel = (shopLevel % maxLv) + 1;
  rollShop(true);
  setStatus(`Shop level set to Lv. ${shopLevel} (JSON odds roll).`);
}

function resetAll() {
  units = INITIAL_UNITS.map((u) => ({ ...u }));
  gold = STARTING_GOLD; shopLevel = 1; shopLocked = false; repositionMode = false;
  selectedUnitId = null; selectedBenchSlot = -1; selectedTile = null; legalMoves = []; captureTiles = [];
  rollShop(true);
  setStatus('Click a Pawn pedestal on the right-side shop rack to buy & merge into ★★!');
  logEvent('Reset');
}

toggleDeployBtn.addEventListener('click', () => { deploymentVisible = !deploymentVisible; renderAll(); });
repositionBtn.addEventListener('click', () => { repositionMode = !repositionMode; if (repositionMode) deploymentVisible = true; renderAll(); });
shopLvBtn.addEventListener('click', cycleShopLevel);
shopPlaque.addEventListener('click', (e) => { e.stopPropagation(); cycleShopLevel(); });
rerollBtn.addEventListener('click', (e) => { e.stopPropagation(); rollShop(false); });
lockBtn.addEventListener('click', (e) => { e.stopPropagation(); shopLocked = !shopLocked; setStatus(shopLocked ? 'Shop locked.' : 'Shop unlocked.'); renderShop(); });
rotLeftBtn.addEventListener('click', () => { camYaw = Math.max(-45, camYaw - 15); applyCameraTransform(); });
rotRightBtn.addEventListener('click', () => { camYaw = Math.min(45, camYaw + 15); applyCameraTransform(); });
resetCamBtn.addEventListener('click', () => { camYaw = 0; camPitch = 36; camZoom = 0.94; applyCameraTransform(); });
resetBoardBtn.addEventListener('click', resetAll);

viewport.addEventListener('wheel', (e) => {
  e.preventDefault();
  camZoom = Math.min(1.4, Math.max(0.58, camZoom - Math.sign(e.deltaY) * 0.08));
  applyCameraTransform();
}, { passive: false });
viewport.addEventListener('contextmenu', (e) => e.preventDefault());
viewport.addEventListener('pointerdown', (e) => {
  if (e.button === 2 || e.button === 1) { isOrbitDragging = true; lastPointer = { x: e.clientX, y: e.clientY }; }
});
window.addEventListener('pointermove', (e) => {
  if (!isOrbitDragging) return;
  const dx = e.clientX - lastPointer.x; const dy = e.clientY - lastPointer.y; lastPointer = { x: e.clientX, y: e.clientY };
  camYaw = Math.max(-45, Math.min(45, camYaw - dx * 0.25));
  camPitch = Math.max(12, Math.min(62, camPitch - dy * 0.22));
  applyCameraTransform();
});
window.addEventListener('pointerup', () => { isOrbitDragging = false; });

window.addEventListener('keydown', (e) => {
  const key = e.key.toLowerCase();
  if (key === 'tab') { e.preventDefault(); deploymentVisible = !deploymentVisible; renderAll(); }
  else if (key === 'q') { camYaw = Math.max(-45, camYaw - 10); applyCameraTransform(); }
  else if (key === 'e') { camYaw = Math.min(45, camYaw + 10); applyCameraTransform(); }
  else if (key === 'r') { camYaw = 0; camPitch = 36; camZoom = 0.94; applyCameraTransform(); }
  else if (key === 'escape') deselect();
});

async function init() {
  try {
    const [troopsRes, starsRes, shopRes] = await Promise.all([
      fetch('/data/troops.json'),
      fetch('/data/star_tiers.json'),
      fetch('/data/shop_odds.json'),
    ]);
    const troopsJson = await troopsRes.json();
    const starsJson = await starsRes.json();
    const shopJson = await shopRes.json();
    troopsList = troopsJson.troops || [];
    troopsById = Object.fromEntries(troopsList.map((t) => [t.id, t]));
    starMultipliers = Object.fromEntries((starsJson.tiers || []).map((t) => [t.star, t.multipliers]));
    mergeCount = starsJson.merge_count || 3;
    shopConfig = shopJson;
  } catch (err) {
    console.warn('Could not load game data JSON:', err);
  }
  resetAll();
}

init();
