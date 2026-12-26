const BOARD_SIZE = 8;

const INITIAL_UNITS = [
  { id: 'PlayerPawn', troopId: 'pawn', x: 2, y: 3, team: 'player', star: 1 },
  { id: 'PlayerPawn2', troopId: 'pawn', x: 4, y: 1, team: 'player', star: 1 },
  { id: 'PlayerKnight', troopId: 'knight', x: 1, y: 0, team: 'player', star: 1 },
  { id: 'PlayerBishop', troopId: 'bishop', x: 5, y: 0, team: 'player', star: 2 },
  { id: 'PlayerRook', troopId: 'rook', x: 3, y: 0, team: 'player', star: 1 },
  { id: 'EnemyPawn', troopId: 'pawn', x: 3, y: 4, team: 'enemy', star: 1 },
  { id: 'EnemyKnight', troopId: 'knight', x: 5, y: 5, team: 'enemy', star: 1 },
  { id: 'EnemyBishop', troopId: 'bishop', x: 2, y: 6, team: 'enemy', star: 2 },
  { id: 'EnemyRook', troopId: 'rook', x: 4, y: 7, team: 'enemy', star: 3 },
];

const boardGrid = document.getElementById('boardGrid');
const boardRig = document.getElementById('boardRig');
const viewport = document.getElementById('viewport');
const statusText = document.getElementById('statusText');
const toggleDeployBtn = document.getElementById('toggleDeployBtn');
const rotLeftBtn = document.getElementById('rotLeftBtn');
const rotRightBtn = document.getElementById('rotRightBtn');
const resetCamBtn = document.getElementById('resetCamBtn');
const resetBoardBtn = document.getElementById('resetBoardBtn');

let troopsById = {};
let starMultipliers = { 1: { hp: 1, attack: 1, agility: 1 }, 2: { hp: 1.8, attack: 1.8, agility: 1 }, 3: { hp: 3.24, attack: 3.24, agility: 1 } };
let units = [];
let deploymentVisible = true;
let selectedUnitId = null;
let selectedTile = null;
let hoveredTile = { x: 2, y: 3 };
let legalMoves = [];
let captureTiles = [];
let hitUnitIds = new Set();

// Camera rig state matching board/camera_rig/board_camera_rig.gd
let camYaw = 0;
let camPitch = 42;
let camZoom = 1;
let isOrbitDragging = false;
let lastPointer = { x: 0, y: 0 };

function tileKey(x, y) {
  return `${x},${y}`;
}

function isInBounds(x, y) {
  return x >= 0 && x < BOARD_SIZE && y >= 0 && y < BOARD_SIZE;
}

function getUnitAt(x, y) {
  return units.find((u) => u.x === x && u.y === y) || null;
}

function getUnitById(id) {
  return units.find((u) => u.id === id) || null;
}

function applyCameraTransform() {
  boardRig.style.transform = `scale(${camZoom.toFixed(3)}) rotateX(${camPitch.toFixed(2)}deg) rotateZ(${camYaw.toFixed(2)}deg)`;
  const billboards = boardGrid.querySelectorAll('.unit-billboard');
  for (const el of billboards) {
    el.style.transform = `translateX(-50%) rotateZ(${(-camYaw).toFixed(2)}deg) rotateX(${(-camPitch).toFixed(2)}deg)`;
  }
}

function computeUnitActions(unit) {
  const moves = [];
  const captures = [];
  if (!unit) return { moves, captures };

  const def = troopsById[unit.troopId];
  if (!def || !def.movement) return { moves, captures };

  const movement = def.movement;
  const ySign = unit.team === 'player' ? 1 : -1;
  const hasSeparateAttacks = Array.isArray(movement.attack_offsets);

  if (movement.type === 'slide') {
    const maxDist = movement.max_distance || 7;
    for (const dir of movement.directions || []) {
      const dx = dir[0];
      const dy = dir[1] * ySign;
      for (let d = 1; d <= maxDist; d += 1) {
        const cx = unit.x + dx * d;
        const cy = unit.y + dy * d;
        if (!isInBounds(cx, cy)) break;
        const occupant = getUnitAt(cx, cy);
        if (!occupant) {
          moves.push({ x: cx, y: cy });
        } else {
          if (occupant.team !== unit.team && !hasSeparateAttacks) {
            captures.push({ x: cx, y: cy });
          }
          break;
        }
      }
    }
  } else {
    for (const off of movement.offsets || []) {
      const cx = unit.x + off[0];
      const cy = unit.y + off[1] * ySign;
      if (!isInBounds(cx, cy)) continue;
      const occupant = getUnitAt(cx, cy);
      if (!occupant) {
        moves.push({ x: cx, y: cy });
      } else if (occupant.team !== unit.team && !hasSeparateAttacks) {
        captures.push({ x: cx, y: cy });
      }
    }
  }

  if (hasSeparateAttacks) {
    for (const off of movement.attack_offsets) {
      const cx = unit.x + off[0];
      const cy = unit.y + off[1] * ySign;
      if (!isInBounds(cx, cy)) continue;
      const occupant = getUnitAt(cx, cy);
      if (occupant && occupant.team !== unit.team) {
        captures.push({ x: cx, y: cy });
      }
    }
  }

  return { moves, captures };
}

function updateStatus() {
  const unit = getUnitById(selectedUnitId);
  if (unit) {
    const def = troopsById[unit.troopId];
    const mult = starMultipliers[unit.star] || { hp: 1, attack: 1, agility: 1 };
    const hp = Math.round((def?.stats?.hp || 100) * mult.hp);
    const atk = Math.round((def?.stats?.attack || 20) * mult.attack);
    const agi = Math.round((def?.stats?.agility || 4) * mult.agility);
    statusText.textContent = `${unit.team === 'player' ? 'Player' : 'Enemy'} ${def?.name || unit.troopId} ${'★'.repeat(unit.star)} (${unit.x},${unit.y}) · HP ${hp} / ATK ${atk} / AGI ${agi} · ${legalMoves.length} moves, ${captureTiles.length} captures`;
  } else if (hoveredTile) {
    const occ = getUnitAt(hoveredTile.x, hoveredTile.y);
    statusText.textContent = occ
      ? `Tile (${hoveredTile.x},${hoveredTile.y}) — ${occ.team} ${occ.troopId} ${'★'.repeat(occ.star)} (click to inspect)`
      : `Tile (${hoveredTile.x},${hoveredTile.y}) · ${hoveredTile.y < 4 ? 'Deployment half' : 'Enemy half'}`;
  }
}

function getTileState(x, y) {
  if (selectedTile && selectedTile.x === x && selectedTile.y === y) return 'selected';
  if (captureTiles.some((t) => t.x === x && t.y === y)) return 'capture';
  if (legalMoves.some((t) => t.x === x && t.y === y)) return 'legal_move';
  if (deploymentVisible && y < 4) return 'deployment';
  return 'none';
}

function renderBoard() {
  boardGrid.innerHTML = '';

  // Match Godot world orientation: y=7 top row, y=0 bottom player back row.
  for (let y = BOARD_SIZE - 1; y >= 0; y -= 1) {
    for (let x = 0; x < BOARD_SIZE; x += 1) {
      const tile = document.createElement('div');
      const isDark = (x + y) % 2 === 0;
      tile.className = `tile ${isDark ? 'dark' : 'light'}`;
      tile.dataset.x = String(x);
      tile.dataset.y = String(y);
      tile.dataset.state = getTileState(x, y);

      if (hoveredTile && hoveredTile.x === x && hoveredTile.y === y) {
        tile.classList.add('is-hovered');
      }

      const stateOverlay = document.createElement('div');
      stateOverlay.className = 'tile-state';
      tile.appendChild(stateOverlay);

      const hoverOverlay = document.createElement('div');
      hoverOverlay.className = 'tile-hover';
      tile.appendChild(hoverOverlay);

      const ring = document.createElement('div');
      ring.className = 'unit-ring';
      tile.appendChild(ring);

      const coord = document.createElement('span');
      coord.className = 'tile-coord';
      coord.textContent = `${x},${y}`;
      tile.appendChild(coord);

      const unit = getUnitAt(x, y);
      if (unit) {
        const isSelected = unit.id === selectedUnitId;
        if (isSelected) tile.classList.add('has-selected-unit');

        const billboard = document.createElement('div');
        billboard.className = `unit-billboard ${unit.team} ${isSelected ? 'selected' : ''} ${hitUnitIds.has(unit.id) ? 'hit' : ''}`;

        const stars = document.createElement('div');
        stars.className = `unit-stars star-${unit.star}`;
        stars.textContent = '★'.repeat(unit.star);
        billboard.appendChild(stars);

        const img = document.createElement('img');
        img.src = `/assets/troops/${unit.troopId}/${unit.troopId}.svg`;
        img.alt = `${unit.team} ${unit.troopId}`;
        img.draggable = false;
        billboard.appendChild(img);

        tile.appendChild(billboard);
      }

      tile.addEventListener('pointerenter', () => {
        hoveredTile = { x, y };
        syncHoverClasses();
        updateStatus();
      });

      tile.addEventListener('click', (e) => {
        e.stopPropagation();
        activateTile(x, y);
      });

      boardGrid.appendChild(tile);
    }
  }

  toggleDeployBtn.textContent = `Deployment: ${deploymentVisible ? 'On' : 'Off'}`;
  toggleDeployBtn.classList.toggle('btn-active', deploymentVisible);
  applyCameraTransform();
  updateStatus();
}

function syncHoverClasses() {
  for (const el of boardGrid.children) {
    const x = Number(el.dataset.x);
    const y = Number(el.dataset.y);
    const hovered = hoveredTile && hoveredTile.x === x && hoveredTile.y === y;
    el.classList.toggle('is-hovered', Boolean(hovered));
  }
}

function deselect() {
  selectedUnitId = null;
  selectedTile = null;
  legalMoves = [];
  captureTiles = [];
  renderBoard();
}

function activateTile(x, y) {
  hoveredTile = { x, y };
  const selected = getUnitById(selectedUnitId);

  if (selected) {
    if (captureTiles.some((t) => t.x === x && t.y === y)) {
      const target = getUnitAt(x, y);
      if (target) {
        hitUnitIds.add(target.id);
        renderBoard();
        setTimeout(() => {
          hitUnitIds.delete(target.id);
          deselect();
        }, 220);
        return;
      }
      deselect();
      return;
    }

    if (legalMoves.some((t) => t.x === x && t.y === y)) {
      selected.x = x;
      selected.y = y;
      deselect();
      return;
    }

    if (selected.x === x && selected.y === y) {
      deselect();
      return;
    }
  }

  const occupant = getUnitAt(x, y);
  if (occupant) {
    selectedUnitId = occupant.id;
    selectedTile = { x, y };
    const actions = computeUnitActions(occupant);
    legalMoves = actions.moves;
    captureTiles = actions.captures;
    renderBoard();
    return;
  }

  selectedUnitId = null;
  legalMoves = [];
  captureTiles = [];
  selectedTile = { x, y };
  renderBoard();
}

function resetUnits() {
  units = INITIAL_UNITS.map((u) => ({ ...u }));
  deselect();
}

function resetCamera() {
  camYaw = 0;
  camPitch = 42;
  camZoom = 1;
  applyCameraTransform();
}

toggleDeployBtn.addEventListener('click', () => {
  deploymentVisible = !deploymentVisible;
  renderBoard();
});

rotLeftBtn.addEventListener('click', () => {
  camYaw = Math.max(-45, camYaw - 15);
  applyCameraTransform();
});

rotRightBtn.addEventListener('click', () => {
  camYaw = Math.min(45, camYaw + 15);
  applyCameraTransform();
});

resetCamBtn.addEventListener('click', resetCamera);
resetBoardBtn.addEventListener('click', resetUnits);

viewport.addEventListener('wheel', (e) => {
  e.preventDefault();
  camZoom = Math.min(1.45, Math.max(0.68, camZoom - Math.sign(e.deltaY) * 0.08));
  applyCameraTransform();
}, { passive: false });

viewport.addEventListener('contextmenu', (e) => e.preventDefault());
viewport.addEventListener('pointerdown', (e) => {
  if (e.button === 2 || e.button === 1) {
    isOrbitDragging = true;
    lastPointer = { x: e.clientX, y: e.clientY };
  }
});
window.addEventListener('pointermove', (e) => {
  if (!isOrbitDragging) return;
  const dx = e.clientX - lastPointer.x;
  const dy = e.clientY - lastPointer.y;
  lastPointer = { x: e.clientX, y: e.clientY };
  camYaw = Math.max(-45, Math.min(45, camYaw - dx * 0.25));
  camPitch = Math.max(12, Math.min(62, camPitch - dy * 0.22));
  applyCameraTransform();
});
window.addEventListener('pointerup', () => { isOrbitDragging = false; });

window.addEventListener('keydown', (e) => {
  const key = e.key.toLowerCase();
  if (key === 'tab') {
    e.preventDefault();
    deploymentVisible = !deploymentVisible;
    renderBoard();
  } else if (key === 'q') {
    camYaw = Math.max(-45, camYaw - 10);
    applyCameraTransform();
  } else if (key === 'e') {
    camYaw = Math.min(45, camYaw + 10);
    applyCameraTransform();
  } else if (key === 'r') {
    resetCamera();
  } else if (key === '=' || key === '+') {
    camZoom = Math.min(1.45, camZoom + 0.08);
    applyCameraTransform();
  } else if (key === '-') {
    camZoom = Math.max(0.68, camZoom - 0.08);
    applyCameraTransform();
  } else if (key === 'escape') {
    deselect();
  } else if (key === 'enter' || key === ' ') {
    e.preventDefault();
    if (hoveredTile) activateTile(hoveredTile.x, hoveredTile.y);
  } else if (['arrowleft', 'a', 'arrowright', 'd', 'arrowup', 'w', 'arrowdown', 's'].includes(key)) {
    e.preventDefault();
    if (!hoveredTile) hoveredTile = { x: 0, y: 0 };
    if (key === 'arrowleft' || key === 'a') hoveredTile.x = Math.max(0, hoveredTile.x - 1);
    if (key === 'arrowright' || key === 'd') hoveredTile.x = Math.min(BOARD_SIZE - 1, hoveredTile.x + 1);
    if (key === 'arrowup' || key === 'w') hoveredTile.y = Math.min(BOARD_SIZE - 1, hoveredTile.y + 1);
    if (key === 'arrowdown' || key === 's') hoveredTile.y = Math.max(0, hoveredTile.y - 1);
    syncHoverClasses();
    updateStatus();
  }
});

async function init() {
  try {
    const [troopsRes, starsRes] = await Promise.all([
      fetch('/data/troops.json'),
      fetch('/data/star_tiers.json'),
    ]);
    const troopsJson = await troopsRes.json();
    const starsJson = await starsRes.json();
    troopsById = Object.fromEntries((troopsJson.troops || []).map((t) => [t.id, t]));
    starMultipliers = Object.fromEntries((starsJson.tiers || []).map((t) => [t.star, t.multipliers]));
  } catch (err) {
    console.warn('Could not load game data JSON:', err);
  }
  resetUnits();
}

init();
