#!/usr/bin/env node
/**
 * Deterministic level generator for Koro: Number Slide Quest
 * Generates:
 *   - data/levels_easy.json (220 levels)
 *   - data/levels_hard.json (220 levels)
 * Every level has 0 deadlocks, exact/verified solution_path, and sawtooth difficulty curve.
 */

import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");

// Seeded PRNG (Mulberry32)
function createRng(seed) {
  let a = seed >>> 0;
  return function rng() {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const DIRS = [
  [1, 0],
  [-1, 0],
  [0, 1],
  [0, -1],
];

function makeSolvedBoard(size, obstacles = []) {
  const n = size * size;
  const obsSet = new Set(obstacles);
  const b = new Array(n);
  for (let i = 0; i < n - 1; i++) {
    b[i] = obsSet.has(i) ? -1 : i + 1;
  }
  b[n - 1] = 0;
  return b;
}

function manhattan(board, size) {
  let md = 0;
  for (let i = 0; i < board.length; i++) {
    const v = board[i];
    if (v <= 0) continue;
    const tr = Math.floor((v - 1) / size);
    const tc = (v - 1) % size;
    const r = Math.floor(i / size);
    const c = i % size;
    md += Math.abs(tr - r) + Math.abs(tc - c);
  }
  return md;
}

function isSolved(board) {
  const n = board.length;
  for (let i = 0; i < n - 1; i++) {
    if (board[i] !== -1 && board[i] !== i + 1) return false;
  }
  return board[n - 1] === 0;
}

function boardKey(board) {
  return board.join(",");
}

function findEmpty(board, size) {
  const idx = board.indexOf(0);
  return [idx % size, Math.floor(idx / size)];
}

/**
 * A locked tile V unlocks as soon as its predecessor (V - 1) is EITHER:
 *   (A) placed in its own correct target slot (index V - 2), OR
 *   (B) placed immediately to the left of V on the same row.
 */
function isLockReqMet(board, size, lockedVal) {
  if (lockedVal <= 1) return true;
  const req = lockedVal - 1;
  if (board[req - 1] === req) return true;
  const lidx = board.indexOf(lockedVal);
  if (lidx >= 0 && (lidx % size) > 0 && board[lidx - 1] === req) return true;
  return false;
}

/**
 * Forward simulation verifier: checks every move is legal and reaches solved state.
 */
function verifySolution(board, size, modifiers, solutionPath) {
  const b = board.slice();
  let [ex, ey] = findEmpty(b, size);
  const locked = new Set((modifiers.locked_tiles || []).map(Number));
  const heavy = modifiers.heavy_axes || {};

  const checkUnlocks = () => {
    for (const v of Array.from(locked)) {
      if (isLockReqMet(b, size, v)) {
        locked.delete(v);
      }
    }
  };
  checkUnlocks();

  for (let stepIdx = 0; stepIdx < solutionPath.length; stepIdx++) {
    const [tx, ty] = solutionPath[stepIdx];
    const dx = ex - tx;
    const dy = ey - ty;
    if (Math.abs(dx) + Math.abs(dy) !== 1) {
      return { ok: false, reason: `Step ${stepIdx} not adjacent to empty` };
    }
    const tidx = ty * size + tx;
    const val = b[tidx];
    if (val <= 0) {
      return { ok: false, reason: `Step ${stepIdx} moves empty/obstacle (${val})` };
    }
    if (locked.has(val)) {
      return { ok: false, reason: `Step ${stepIdx} moves locked tile ${val}` };
    }
    const ax = heavy[String(val)] || "";
    if ((ax === "H" && dy !== 0) || (ax === "V" && dx !== 0)) {
      return { ok: false, reason: `Step ${stepIdx} violates heavy axis ${ax} for tile ${val}` };
    }
    b[ey * size + ex] = val;
    b[tidx] = 0;
    ex = tx;
    ey = ty;
    checkUnlocks();
  }

  if (!isSolved(b)) {
    return { ok: false, reason: "Did not reach solved state" };
  }
  return { ok: true };
}

/**
 * Full BFS from solved state for 3x3 (with optional obstacles).
 * Returns map: dist -> Array<{ board, solution_path }>
 */
const bfsCache3x3 = new Map();
function get3x3BfsByDist(obstacles = []) {
  const cacheKey = obstacles.join(",");
  if (bfsCache3x3.has(cacheKey)) return bfsCache3x3.get(cacheKey);

  const size = 3;
  const start = makeSolvedBoard(size, obstacles);
  const startKey = boardKey(start);
  const visited = new Map(); // key -> { dist, parentKey, moveFromChild: [x, y], board }
  visited.set(startKey, { dist: 0, parentKey: null, move: null, board: start });

  const queue = [startKey];
  let qHead = 0;
  const byDist = new Map();

  while (qHead < queue.length) {
    const curKey = queue[qHead++];
    const cur = visited.get(curKey);
    const b = cur.board;
    if (!byDist.has(cur.dist)) byDist.set(cur.dist, []);
    byDist.get(cur.dist).push(curKey);

    const eidx = b.indexOf(0);
    const ex = eidx % size;
    const ey = Math.floor(eidx / size);

    for (const [dx, dy] of DIRS) {
      const nx = ex + dx;
      const ny = ey + dy;
      if (nx < 0 || nx >= size || ny < 0 || ny >= size) continue;
      const nidx = ny * size + nx;
      const val = b[nidx];
      if (val <= 0) continue;
      const nb = b.slice();
      nb[eidx] = val;
      nb[nidx] = 0;
      const nk = boardKey(nb);
      if (!visited.has(nk)) {
        // To go forward from nb to b, slide tile at [ex, ey] into empty at [nx, ny]
        visited.set(nk, { dist: cur.dist + 1, parentKey: curKey, move: [ex, ey], board: nb });
        queue.push(nk);
      }
    }
  }

  const reconstruct = (key) => {
    const pathMoves = [];
    let k = key;
    while (k !== startKey) {
      const node = visited.get(k);
      pathMoves.push(node.move);
      k = node.parentKey;
    }
    return pathMoves;
  };

  const result = { visited, byDist, reconstruct };
  bfsCache3x3.set(cacheKey, result);
  return result;
}

/**
 * Exact forward BFS for 3x3 with 1 or 2 locked tiles (respecting dynamic unlock).
 * Returns { optMoves, solutionPath } or null if unsolvable.
 */
function exactForwardBfs3x3WithLocks(board, lockedVals, maxVisited = 20000) {
  const size = 3;
  const locks = lockedVals.map(Number);
  let initMask = 0;
  for (let i = 0; i < locks.length; i++) {
    if (isLockReqMet(board, size, locks[i])) {
      return null; // Every locked tile must start genuinely locked (neither at target nor adjacent-left)!
    }
    initMask |= 1 << i;
  }

  const startKey = `${boardKey(board)}|${initMask}`;
  const visited = new Map();
  visited.set(startKey, { dist: 0, parent: null, move: null, board, lockMask: initMask });
  const queue = [startKey];
  let qHead = 0;

  while (qHead < queue.length && visited.size < maxVisited) {
    const ck = queue[qHead++];
    const cur = visited.get(ck);
    if (isSolved(cur.board)) {
      const moves = [];
      let k = ck;
      while (k !== startKey) {
        const node = visited.get(k);
        moves.push(node.move);
        k = node.parent;
      }
      moves.reverse();
      return { optMoves: cur.dist, solutionPath: moves };
    }
    const b = cur.board;
    const eidx = b.indexOf(0);
    const ex = eidx % size;
    const ey = Math.floor(eidx / size);

    for (const [dx, dy] of DIRS) {
      const nx = ex + dx;
      const ny = ey + dy;
      if (nx < 0 || nx >= size || ny < 0 || ny >= size) continue;
      const nidx = ny * size + nx;
      const val = b[nidx];
      if (val <= 0) continue;

      let blocked = false;
      for (let i = 0; i < locks.length; i++) {
        if ((cur.lockMask & (1 << i)) !== 0 && val === locks[i]) {
          blocked = true;
          break;
        }
      }
      if (blocked) continue;

      const nb = b.slice();
      nb[eidx] = val;
      nb[nidx] = 0;
      let nm = cur.lockMask;
      for (let i = 0; i < locks.length; i++) {
        if ((nm & (1 << i)) !== 0 && isLockReqMet(nb, size, locks[i])) {
          nm &= ~(1 << i);
        }
      }
      const nk = `${boardKey(nb)}|${nm}`;
      if (!visited.has(nk)) {
        visited.set(nk, { dist: cur.dist + 1, parent: ck, move: [nx, ny], board: nb, lockMask: nm });
        queue.push(nk);
      }
    }
  }
  return null;
}

function exactForwardBfs3x3WithLock(board, lockedVal) {
  return exactForwardBfs3x3WithLocks(board, [lockedVal]);
}

/**
 * Remove any loops in a solution path by collapsing repeated board states.
 */
function simplifyPath(startBoard, size, modifiers, pathMoves) {
  const b = startBoard.slice();
  let [ex, ey] = findEmpty(b, size);
  const locked = new Set((modifiers.locked_tiles || []).map(Number));
  const checkUnlocks = () => {
    for (const v of Array.from(locked)) {
      if (isLockReqMet(b, size, v)) locked.delete(v);
    }
  };
  checkUnlocks();

  const lockSig = () => Array.from(locked).sort((a, c) => a - c).join(".");
  const stateStack = [`${boardKey(b)}|${lockSig()}`];
  const moveStack = [];
  const stateToIdx = new Map();
  stateToIdx.set(stateStack[0], 0);

  for (const [tx, ty] of pathMoves) {
    const tidx = ty * size + tx;
    const val = b[tidx];
    b[ey * size + ex] = val;
    b[tidx] = 0;
    ex = tx;
    ey = ty;
    checkUnlocks();
    const sig = `${boardKey(b)}|${lockSig()}`;
    if (stateToIdx.has(sig)) {
      const prevIdx = stateToIdx.get(sig);
      // Pop states back to prevIdx
      while (stateStack.length - 1 > prevIdx) {
        const removed = stateStack.pop();
        stateToIdx.delete(removed);
        moveStack.pop();
      }
    } else {
      moveStack.push([tx, ty]);
      stateStack.push(sig);
      stateToIdx.set(sig, stateStack.length - 1);
    }
  }
  return moveStack;
}

/**
 * Reverse-scramble from solved state for 4x4 / 5x5 with obstacles, heavy_axes, and optional locked_tiles.
 * Guarantees 100% valid forward solution_path and hits target MD within tight tolerance.
 */
function generateScrambledBoard(size, targetMd, minMd, maxMd, obstacles, heavyAxes, lockedTiles, maxPathLen, rng, usedBoards, avoidLockPositions = null) {
  const obsSet = new Set(obstacles);
  const hasLock = lockedTiles.length > 0;
  const lockedVal = hasLock ? lockedTiles[0] : -1;

  for (let attempt = 0; attempt < 360; attempt++) {
    const b = makeSolvedBoard(size, obstacles);
    let [ex, ey] = [size - 1, size - 1];
    let prevEmpty = [-1, -1];
    const revMoves = []; // Forward moves stored in reverse order: each entry is [ex, ey] before reverse step
    const visitedInWalk = new Set([boardKey(b)]);

    const doStep = (freezeVal, preferIncreaseMd) => {
      const candidates = [];
      const curMd = manhattan(b, size);
      for (const [dx, dy] of DIRS) {
        const nx = ex + dx;
        const ny = ey + dy;
        if (nx < 0 || nx >= size || ny < 0 || ny >= size) continue;
        if (nx === prevEmpty[0] && ny === prevEmpty[1]) continue;
        const nidx = ny * size + nx;
        const val = b[nidx];
        if (val <= 0) continue;
        if (val === freezeVal) continue;
        const ax = heavyAxes[String(val)] || "";
        if ((ax === "H" && dy !== 0) || (ax === "V" && dx !== 0)) continue;

        // Compute delta MD
        const tr = Math.floor((val - 1) / size);
        const tc = (val - 1) % size;
        const oldD = Math.abs(tr - ny) + Math.abs(tc - nx);
        const newD = Math.abs(tr - ey) + Math.abs(tc - ex);
        const delta = newD - oldD;

        b[ey * size + ex] = val;
        b[nidx] = 0;
        const k = boardKey(b);
        const seen = visitedInWalk.has(k);
        b[nidx] = val;
        b[ey * size + ex] = 0;
        if (seen) continue;

        let weight = 1.0;
        if (preferIncreaseMd > 0) {
          weight = delta > 0 ? 5.0 : 1.0;
        } else if (preferIncreaseMd < 0) {
          weight = delta < 0 ? 5.0 : 1.0;
        }
        candidates.push({ nx, ny, nidx, val, weight });
      }
      if (candidates.length === 0) return false;
      const totalW = candidates.reduce((s, c) => s + c.weight, 0);
      let r = rng() * totalW;
      let pick = candidates[candidates.length - 1];
      for (const c of candidates) {
        r -= c.weight;
        if (r <= 0) {
          pick = c;
          break;
        }
      }
      // Forward move to undo this reverse step is sliding tile at [ex, ey] into [pick.nx, pick.ny]
      revMoves.push([ex, ey]);
      b[ey * size + ex] = pick.val;
      b[pick.nidx] = 0;
      prevEmpty = [ex, ey];
      ex = pick.nx;
      ey = pick.ny;
      visitedInWalk.add(boardKey(b));
      return true;
    };

    if (hasLock) {
      // Phase 1: move freely (can move lockedVal to varied cells!) while keeping reqVal at its solved slot
      const reqVal = lockedVal - 1;
      const p1Steps = Math.max(6, Math.floor(targetMd * (0.35 + rng() * 0.35)));
      for (let s = 0; s < p1Steps; s++) {
        if (!doStep(reqVal, 1)) break;
      }
      // Phase 2: freeze lockedVal and scramble reqVal away until neither unlock condition holds
      const maxTotalSteps = Math.min(maxPathLen, Math.max(targetMd * 2 + 14, 38));
      let bestSnapshot = null;
      let bestScore = 999999;

      for (let s = 0; s < maxTotalSteps; s++) {
        const curMd = manhattan(b, size);
        const dir = curMd < targetMd ? 1 : (curMd > targetMd ? -1 : 0);
        if (!doStep(lockedVal, dir)) break;

        const md = manhattan(b, size);
        if (!isLockReqMet(b, size, lockedVal) && md >= minMd && md <= maxMd) {
          const lPos = b.indexOf(lockedVal);
          const posPenalty = (avoidLockPositions && avoidLockPositions.has(lPos)) ? (attempt < 240 ? 100 : 8) : 0;
          const score = Math.abs(md - targetMd) + posPenalty;
          if (score < bestScore) {
            bestScore = score;
            bestSnapshot = { board: b.slice(), revMoves: revMoves.slice(), md };
            if (score === 0 && revMoves.length >= targetMd) break;
          }
        }
      }

        if (bestSnapshot) {
          const lPos = bestSnapshot.board.indexOf(lockedVal);
          if (attempt < 40 && avoidLockPositions && avoidLockPositions.has(lPos)) continue;
        const bk = boardKey(bestSnapshot.board);
        if (usedBoards.has(bk)) continue;
        const mods = {};
        if (obstacles.length > 0) mods.obstacles = obstacles;
        if (Object.keys(heavyAxes).length > 0) mods.heavy_axes = heavyAxes;
        if (lockedTiles.length > 0) mods.locked_tiles = lockedTiles;

        const rawPath = bestSnapshot.revMoves.slice().reverse();
        const solPath = simplifyPath(bestSnapshot.board, size, mods, rawPath);
        if (solPath.length <= maxPathLen) {
          const ver = verifySolution(bestSnapshot.board, size, mods, solPath);
          if (ver.ok) {
            usedBoards.add(bk);
            return { board: bestSnapshot.board, md: bestSnapshot.md, solution_path: solPath };
          }
        }
      }
    } else {
      const maxSteps = Math.min(maxPathLen, Math.max(Math.floor(targetMd * 2.1) + 14, 30));
      let bestSnapshot = null;
      let bestDiff = 9999;

      for (let s = 0; s < maxSteps; s++) {
        const curMd = manhattan(b, size);
        const dir = curMd < targetMd ? 1 : (curMd > targetMd ? -1 : 0);
        if (!doStep(-999, dir)) break;

        const md = manhattan(b, size);
        if (md >= minMd && md <= maxMd) {
          const diff = Math.abs(md - targetMd);
          if (diff < bestDiff) {
            bestDiff = diff;
            bestSnapshot = { board: b.slice(), revMoves: revMoves.slice(), md };
            if (diff === 0 && s >= targetMd) break;
          }
        }
      }

      if (bestSnapshot) {
        const bk = boardKey(bestSnapshot.board);
        if (usedBoards.has(bk)) continue;
        const mods = {};
        if (obstacles.length > 0) mods.obstacles = obstacles;
        if (Object.keys(heavyAxes).length > 0) mods.heavy_axes = heavyAxes;

        const rawPath = bestSnapshot.revMoves.slice().reverse();
        const solPath = simplifyPath(bestSnapshot.board, size, mods, rawPath);
        if (solPath.length <= maxPathLen) {
          const ver = verifySolution(bestSnapshot.board, size, mods, solPath);
          if (ver.ok) {
            usedBoards.add(bk);
            return { board: bestSnapshot.board, md: bestSnapshot.md, solution_path: solPath };
          }
        }
      }
    }
  }
  throw new Error(`Failed to generate ${size}x${size} board for targetMd=${targetMd}`);
}

function clamp(v, lo, hi) {
  return Math.max(lo, Math.min(hi, v));
}

// Playliner-inspired 4-phase difficulty tiers across cumulative levels 1..220
// Cumulative offsets: kim=0 (1..30), moc=30 (31..65), thuy=65 (66..100),
//                     hoa=100 (101..140), tho=140 (141..180), trai_dat=180 (181..220)
function computeTier(globalLv, isBoss, isHard) {
  if (isHard) {
    if (globalLv <= 5) {
      return globalLv === 5 ? "hard" : "normal";
    }
    if (globalLv <= 20) {
      if (globalLv === 10 || globalLv === 15 || globalLv === 20) return "hard";
      if (globalLv === 11 || globalLv === 16) return "relief";
      return "normal";
    }
    if (globalLv <= 30) {
      if (isBoss) return "super_hard";
      if (globalLv === 25) return "hard";
      if (globalLv === 26) return "relief";
      return "normal";
    }
    if (globalLv === 100 || globalLv === 140 || globalLv === 180 || globalLv === 200 || globalLv === 220) {
      return "ultra_hard";
    }
    if (
      isBoss ||
      globalLv === 50 ||
      globalLv === 80 ||
      globalLv === 120 ||
      globalLv === 160 ||
      globalLv === 190 ||
      globalLv === 210
    ) {
      return "super_hard";
    }
    if (globalLv % 5 === 0) return "hard";
    if (globalLv % 10 === 1 || globalLv % 10 === 6) return "relief";
    return "normal";
  }

  // Normal mode: Lv 1..20 (Early Phase) has no hard/super/ultra spikes
  if (globalLv <= 20) {
    return globalLv % 5 === 0 ? "relief" : "normal";
  }
  if (globalLv <= 30) {
    if (isBoss) return "super_hard";
    if (globalLv === 25) return "hard";
    if (globalLv === 26) return "relief";
    return "normal";
  }
  if (globalLv === 220) return "ultra_hard";
  if (isBoss || globalLv === 50 || globalLv === 150 || globalLv === 200) return "super_hard";
  if (globalLv % 10 === 5 || globalLv % 10 === 0) return "hard";
  if (globalLv % 10 === 1 || globalLv % 10 === 6) return "relief";
  return "normal";
}

function getTierSawtoothWeight(tier, globalLv, isHard) {
  if (tier === "relief") return isHard ? 0.82 : 0.78;
  if (tier === "hard") return isHard ? 1.16 : 1.14;
  if (tier === "super_hard") return isHard ? 1.24 : 1.22;
  if (tier === "ultra_hard") return isHard ? 1.30 : 1.28;
  const wave = isHard ? [0.92, 0.96, 1.00, 1.04, 1.08] : [0.88, 0.94, 0.99, 1.04, 1.08];
  return wave[(globalLv - 1) % 5];
}

function computeParMoves(size, md, solLen, optMoves = null) {
  if (size === 3 && optMoves !== null) return optMoves;
  return Math.max(md, Math.round(solLen * 0.92));
}

function computeMoveLimit(solLen, tier, isHard, planetId, chapterLv, globalLv) {
  if (isHard) {
    if (globalLv < 20) return 0;
    if (tier === "ultra_hard") return Math.ceil(solLen * 1.18) + 4;
    if (tier === "super_hard") return Math.ceil(solLen * 1.30) + 5;
    if (tier === "hard") return Math.ceil(solLen * 1.45) + 6;
    if (planetId === "hoa" && chapterLv >= 5 && tier === "normal") {
      return Math.ceil(solLen * 1.75) + 10;
    }
    return 0;
  }
  if (planetId === "hoa" && chapterLv >= 5 && tier !== "relief") {
    if (tier === "super_hard" || tier === "ultra_hard") return Math.ceil(solLen * 1.55) + 6;
    if (tier === "hard") return Math.ceil(solLen * 1.75) + 8;
    return Math.ceil(solLen * 2.10) + 12;
  }
  if (planetId === "trai_dat") {
    if (tier === "ultra_hard") return Math.ceil(solLen * 1.50) + 6;
    if (tier === "super_hard") return Math.ceil(solLen * 1.65) + 8;
    if (tier === "hard") return Math.ceil(solLen * 1.85) + 10;
  }
  return 0;
}

function generateMode(mode) {
  const isHard = mode === "hard";
  const rng = createRng(isHard ? 20260442 : 20260220);

  const usedBoards = new Set();

  // ---------------- Ch.1 Kim (3x3, 30 levels, global 1..30) ----------------
  const kimLevels = [];
  const bfsKim = get3x3BfsByDist([]);
  const kimLockPosCount = new Map();
  let kimLastLockPositions = new Set();
  let kimEasyLockSeq = 0;
  let kimHardPairSeq = 0;
  let kimHardSingleSeq = 0;

  for (let lv = 1; lv <= 30; lv++) {
    const globalLv = lv;
    const isBoss = lv === 30;
    const tier = computeTier(globalLv, isBoss, isHard);
    const isRelief = tier === "relief";
    const sw = getTierSawtoothWeight(tier, globalLv, isHard);

    let targetOpt;
    if (isHard) {
      if (lv <= 5) {
        targetOpt = 10 + lv; // Warm-up ramp: 11..15 (avoids harsh Lv1 spike)
      } else {
        const t = (lv - 6) / 24;
        const base = 15.6 + t * 5.6;
        targetOpt = clamp(Math.round(base * sw), 13, 24);
      }
    } else if (lv <= 5) {
      targetOpt = lv + 1; // Early onboarding: 2..6
    } else if (lv <= 20) {
      const t = (lv - 6) / 14;
      const base = 6.6 + t * 2.8;
      targetOpt = clamp(Math.round(base * sw), 5, 10);
    } else {
      const t = (lv - 21) / 9;
      const base = 9.0 + t * 2.2;
      targetOpt = clamp(Math.round(base * sw), 7, 12);
    }

    const useLock = isHard ? lv >= 4 : (lv >= 16 && (lv % 4 === 0 || tier === "hard" || tier === "super_hard"));
    const tryDoubleLock = isHard && lv >= 18 && !isRelief && (tier === "hard" || tier === "super_hard" || lv % 3 === 0);
    let chosen = null;
    const modifiers = {};

    const scoreKimLockPos = (board, lockVals) => {
      let pen = 0;
      for (const v of lockVals) {
        const p = board.indexOf(v);
        if (kimLastLockPositions.has(p)) pen += 50;
        pen += (kimLockPosCount.get(p) || 0) * 6;
      }
      return pen;
    };

    if (tryDoubleLock) {
      const pairCandidates = [
        [4, 7],
        [5, 8],
        [4, 8],
        [6, 8],
        [5, 7],
        [4, 6],
      ];
      const pair = pairCandidates[kimHardPairSeq++ % pairCandidates.length];
      for (let dOff = 0; dOff <= 4 && !chosen; dOff++) {
        const tryDists = dOff === 0 ? [targetOpt - 2] : [targetOpt - 2 - dOff, targetOpt - 2 + dOff];
        for (const d of tryDists) {
          const keys = bfsKim.byDist.get(d);
          if (!keys || keys.length === 0) continue;
          const startIdx = Math.floor(rng() * keys.length);
          const sample = [];
          const limit = Math.min(160, keys.length);
          for (let tries = 0; tries < limit; tries++) {
            const k = keys[(startIdx + tries) % keys.length];
            if (usedBoards.has(`kim|${k}`)) continue;
            const b = bfsKim.visited.get(k).board;
            if (pair.some((v) => isLockReqMet(b, 3, v))) continue;
            sample.push({ k, b, pen: scoreKimLockPos(b, pair) });
          }
          sample.sort((a, c) => a.pen - c.pen);
          for (const item of sample.slice(0, 12)) {
            const res = exactForwardBfs3x3WithLocks(item.b, pair, 65000);
            if (!res) continue;
            if (res.optMoves >= 13 && res.optMoves <= 24 && Math.abs(res.optMoves - targetOpt) <= 2) {
              chosen = { board: item.b.slice(), optMoves: res.optMoves, solution_path: res.solutionPath };
              modifiers.locked_tiles = pair.slice();
              usedBoards.add(`kim|${item.k}`);
              break;
            }
          }
          if (chosen) break;
        }
      }
    }

    if (useLock && !chosen) {
      const lockCandidates = isHard ? [4, 5, 6, 7, 8] : [4, 5, 6, 7];
      const lockedVal = isHard
        ? lockCandidates[kimHardSingleSeq++ % lockCandidates.length]
        : lockCandidates[kimEasyLockSeq++ % lockCandidates.length];
      const maxOpt = isHard ? 24 : 12;
      const minOpt = isHard ? 12 : 2;
      const maxDiff = isHard ? 2 : 1;
      for (let dOff = 0; dOff <= 6 && !chosen; dOff++) {
        const tryDists = dOff === 0 ? [targetOpt] : [targetOpt - dOff, targetOpt + dOff];
        for (const d of tryDists) {
          const keys = bfsKim.byDist.get(d);
          if (!keys || keys.length === 0) continue;
          const startIdx = Math.floor(rng() * keys.length);
          const sample = [];
          const limit = Math.min(200, keys.length);
          for (let tries = 0; tries < limit; tries++) {
            const k = keys[(startIdx + tries) % keys.length];
            if (usedBoards.has(`kim|${k}`)) continue;
            const b = bfsKim.visited.get(k).board;
            if (isLockReqMet(b, 3, lockedVal)) continue;
            sample.push({ k, b, pen: scoreKimLockPos(b, [lockedVal]) });
          }
          sample.sort((a, c) => a.pen - c.pen);
          for (const item of sample.slice(0, 14)) {
            const res = exactForwardBfs3x3WithLocks(item.b, [lockedVal], 65000);
            if (!res) continue;
            if (res.optMoves >= minOpt && res.optMoves <= maxOpt && Math.abs(res.optMoves - targetOpt) <= maxDiff) {
              chosen = { board: item.b.slice(), optMoves: res.optMoves, solution_path: res.solutionPath };
              modifiers.locked_tiles = [lockedVal];
              usedBoards.add(`kim|${item.k}`);
              break;
            }
          }
          if (chosen) break;
        }
      }
    }

    if (!chosen) {
      const keys = bfsKim.byDist.get(targetOpt);
      const startIdx = Math.floor(rng() * keys.length);
      for (let tries = 0; tries < keys.length; tries++) {
        const k = keys[(startIdx + tries) % keys.length];
        if (!usedBoards.has(`kim|${k}`)) {
          const b = bfsKim.visited.get(k).board;
          chosen = { board: b.slice(), optMoves: targetOpt, solution_path: bfsKim.reconstruct(k) };
          usedBoards.add(`kim|${k}`);
          break;
        }
      }
    }

    if (modifiers.locked_tiles) {
      kimLastLockPositions = new Set();
      for (const v of modifiers.locked_tiles) {
        const p = chosen.board.indexOf(v);
        kimLastLockPositions.add(p);
        kimLockPosCount.set(p, (kimLockPosCount.get(p) || 0) + 1);
      }
    }

    const kimLimit = computeMoveLimit(chosen.solution_path.length, tier, isHard, "kim", lv, globalLv);
    if (kimLimit > 0) modifiers.move_limit = kimLimit;

    const ver = verifySolution(chosen.board, 3, modifiers, chosen.solution_path);
    if (!ver.ok) throw new Error(`Kim ${mode} lv ${lv} invalid: ${ver.reason}`);

    const md = manhattan(chosen.board, 3);
    kimLevels.push({
      level: lv,
      global_level: globalLv,
      tier,
      size: 3,
      board: chosen.board,
      opt_moves: chosen.optMoves,
      par_moves: computeParMoves(3, md, chosen.solution_path.length, chosen.optMoves),
      manhattan: md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: chosen.solution_path,
    });
  }

  // ---------------- Ch.2 Moc (Easy: 3x3, Hard: 4x4, 35 levels, global 31..65) ----------------
  const mocLevels = [];
  const mocHardObsPool = [0, 3, 12, 1, 2, 4, 8];
  const mocEasyObsPool = [0, 2, 6];
  let mocEasyObsSeq = 0;
  for (let lv = 1; lv <= 35; lv++) {
    const globalLv = 30 + lv;
    const isBoss = lv === 35;
    const tier = computeTier(globalLv, isBoss, isHard);
    const isRelief = tier === "relief";
    const sw = getTierSawtoothWeight(tier, globalLv, isHard);
    const t = (lv - 1) / 34;

    if (isHard) {
      const minMd = 16;
      const maxMd = 30;
      const base = 19.2 + t * 7.4;
      const targetMd = clamp(Math.round(base * sw), minMd, maxMd);
      const obstacles = [mocHardObsPool[(lv - 1) % mocHardObsPool.length]];
      const res = generateScrambledBoard(4, targetMd, minMd, maxMd, obstacles, {}, [], 115, rng, usedBoards);
      const modifiers = { obstacles };
      const lim = computeMoveLimit(res.solution_path.length, tier, isHard, "moc", lv, globalLv);
      if (lim > 0) modifiers.move_limit = lim;
      mocLevels.push({
        level: lv,
        global_level: globalLv,
        tier,
        size: 4,
        board: res.board,
        par_moves: computeParMoves(4, res.md, res.solution_path.length),
        manhattan: res.md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: res.solution_path,
      });
    } else {
      const base = 11.8 + t * 3.8;
      const targetOpt = clamp(Math.round(base * sw), 10, 17);

      const hasObs = lv >= 5 && !isRelief;
      const obstacles = hasObs ? [mocEasyObsPool[mocEasyObsSeq++ % mocEasyObsPool.length]] : [];
      const bfsMoc = get3x3BfsByDist(obstacles);

      let chosen = null;
      for (let dOff = 0; dOff <= 4 && !chosen; dOff++) {
        const d = clamp(targetOpt - dOff, 10, 17);
        const keys = bfsMoc.byDist.get(d);
        if (!keys || keys.length === 0) continue;
        const startIdx = Math.floor(rng() * keys.length);
        for (let tries = 0; tries < keys.length; tries++) {
          const k = keys[(startIdx + tries) % keys.length];
          if (!usedBoards.has(`moc|${k}`)) {
            const b = bfsMoc.visited.get(k).board;
            chosen = { board: b.slice(), optMoves: d, solution_path: bfsMoc.reconstruct(k) };
            usedBoards.add(`moc|${k}`);
            break;
          }
        }
      }

      const modifiers = {};
      if (obstacles.length > 0) modifiers.obstacles = obstacles;
      const ver = verifySolution(chosen.board, 3, modifiers, chosen.solution_path);
      if (!ver.ok) throw new Error(`Moc ${mode} lv ${lv} invalid: ${ver.reason}`);

      const md = manhattan(chosen.board, 3);
      mocLevels.push({
        level: lv,
        global_level: globalLv,
        tier,
        size: 3,
        board: chosen.board,
        opt_moves: chosen.optMoves,
        par_moves: computeParMoves(3, md, chosen.solution_path.length, chosen.optMoves),
        manhattan: md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: chosen.solution_path,
      });
    }
  }

  // ---------------- Ch.3 Thuy (4x4, 35 levels, global 66..100) ----------------
  const thuyLevels = [];
  const thuyRecentLockPos = [];
  let thuyLockSeq = 0;
  for (let lv = 1; lv <= 35; lv++) {
    const globalLv = 65 + lv;
    const isBoss = lv === 35;
    const tier = computeTier(globalLv, isBoss, isHard);
    const isRelief = tier === "relief";
    const sw = getTierSawtoothWeight(tier, globalLv, isHard);
    const t = (lv - 1) / 34;

    const minMd = isHard ? 24 : 8;
    const maxMd = isHard ? 40 : 20;
    const base = isHard ? 27.0 + t * 9.0 : 10.6 + t * 6.0;
    const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

    let lockedTiles = [];
    if (isHard && lv >= 8 && (tier === "hard" || tier === "super_hard" || tier === "ultra_hard" || lv % 3 === 0)) {
      const lockPool = [5, 6, 7, 9, 10, 11, 13, 14, 15];
      lockedTiles = [lockPool[thuyLockSeq++ % lockPool.length]];
    }

    const avoidSet = new Set(thuyRecentLockPos);
    const res = generateScrambledBoard(4, targetMd, minMd, maxMd, [], {}, lockedTiles, 130, rng, usedBoards, avoidSet);
    if (lockedTiles.length > 0) {
      thuyRecentLockPos.push(res.board.indexOf(lockedTiles[0]));
      if (thuyRecentLockPos.length > 4) thuyRecentLockPos.shift();
    }
    const modifiers = { ice_slide: true };
    if (lockedTiles.length > 0) modifiers.locked_tiles = lockedTiles;
    const lim = computeMoveLimit(res.solution_path.length, tier, isHard, "thuy", lv, globalLv);
    if (lim > 0) modifiers.move_limit = lim;

    thuyLevels.push({
      level: lv,
      global_level: globalLv,
      tier,
      size: 4,
      board: res.board,
      par_moves: computeParMoves(4, res.md, res.solution_path.length),
      manhattan: res.md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: res.solution_path,
    });
  }

  // ---------------- Ch.4 Hoa (Easy: 4x4, Hard: 5x5, 40 levels, global 101..140) ----------------
  const hoaLevels = [];
  const hoaObsPool = [0, 4, 20, 1, 3, 5, 10];
  const hoaLockPool = [6, 7, 8, 9, 11, 12, 13, 14, 16, 17, 18, 19, 21, 22, 23];
  const hoaRecentLockPos = [];
  let hoaObsSeq = 0;
  let hoaLockSeq = 0;
  for (let lv = 1; lv <= 40; lv++) {
    const globalLv = 100 + lv;
    const isBoss = lv === 40;
    const tier = computeTier(globalLv, isBoss, isHard);
    const isRelief = tier === "relief";
    const sw = getTierSawtoothWeight(tier, globalLv, isHard);
    const t = (lv - 1) / 39;

    if (isHard) {
      const minMd = 24;
      const maxMd = 44;
      const base = 29.0 + t * 11.4;
      const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

      let obstacles = [];
      let lockedTiles = [];
      const pickSafeLock = () => {
        for (let tries = 0; tries < hoaLockPool.length; tries++) {
          const cand = hoaLockPool[(hoaLockSeq + tries) % hoaLockPool.length];
          if (!obstacles.includes(cand - 1) && !obstacles.includes(cand - 2)) {
            hoaLockSeq = (hoaLockSeq + tries + 1) % hoaLockPool.length;
            return cand;
          }
        }
        return 13;
      };

      if (isRelief) {
        if (lv % 2 === 0) {
          obstacles = [hoaObsPool[hoaObsSeq++ % hoaObsPool.length]];
        } else {
          lockedTiles = [pickSafeLock()];
        }
      } else {
        obstacles = [hoaObsPool[hoaObsSeq++ % hoaObsPool.length]];
        lockedTiles = [pickSafeLock()];
      }

      const avoidSet = new Set(hoaRecentLockPos);
      const res = generateScrambledBoard(5, targetMd, minMd, maxMd, obstacles, {}, lockedTiles, 150, rng, usedBoards, avoidSet);
      if (lockedTiles.length > 0) {
        hoaRecentLockPos.push(res.board.indexOf(lockedTiles[0]));
        if (hoaRecentLockPos.length > 5) hoaRecentLockPos.shift();
      }
      const modifiers = {};
      if (obstacles.length > 0) modifiers.obstacles = obstacles;
      if (lockedTiles.length > 0) modifiers.locked_tiles = lockedTiles;
      const lim = computeMoveLimit(res.solution_path.length, tier, isHard, "hoa", lv, globalLv);
      if (lim > 0) modifiers.move_limit = lim;

      hoaLevels.push({
        level: lv,
        global_level: globalLv,
        tier,
        size: 5,
        board: res.board,
        par_moves: computeParMoves(5, res.md, res.solution_path.length),
        manhattan: res.md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: res.solution_path,
      });
    } else {
      const minMd = 14;
      const maxMd = 28;
      const base = 16.5 + t * 8.2;
      const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

      const res = generateScrambledBoard(4, targetMd, minMd, maxMd, [], {}, [], 115, rng, usedBoards);
      const modifiers = {};
      const lim = computeMoveLimit(res.solution_path.length, tier, isHard, "hoa", lv, globalLv);
      if (lim > 0) modifiers.move_limit = lim;

      hoaLevels.push({
        level: lv,
        global_level: globalLv,
        tier,
        size: 4,
        board: res.board,
        par_moves: computeParMoves(4, res.md, res.solution_path.length),
        manhattan: res.md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: res.solution_path,
      });
    }
  }

  // ---------------- Ch.5 Tho (5x5, 40 levels, global 141..180) ----------------
  const thoLevels = [];
  const thoHardHPoll = [7, 8, 9, 12, 13, 14, 17, 18, 19, 22];
  const thoHardVPoll = [11, 16, 17, 18, 19, 14, 9, 12, 8, 13];
  const thoEasyPool = [7, 8, 9, 11, 12, 13, 14, 16, 17, 18, 19, 22];
  let thoHSeq = 0;
  let thoVSeq = 0;
  let thoEasySeq = 0;
  for (let lv = 1; lv <= 40; lv++) {
    const globalLv = 140 + lv;
    const isBoss = lv === 40;
    const tier = computeTier(globalLv, isBoss, isHard);
    const isRelief = tier === "relief";
    const sw = getTierSawtoothWeight(tier, globalLv, isHard);
    const t = (lv - 1) / 39;

    const minMd = isHard ? 32 : 14;
    const maxMd = isHard ? 54 : 30;
    const base = isHard ? 36.8 + t * 12.6 : 18.0 + t * 8.6;
    const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

    const heavyAxes = {};
    if (isHard) {
      const hTile = thoHardHPoll[thoHSeq++ % thoHardHPoll.length];
      heavyAxes[String(hTile)] = "H";
      if (!isRelief) {
        for (let tries = 0; tries < thoHardVPoll.length; tries++) {
          const vt = thoHardVPoll[(thoVSeq + tries) % thoHardVPoll.length];
          if (!heavyAxes[String(vt)]) {
            heavyAxes[String(vt)] = "V";
            thoVSeq = (thoVSeq + tries + 1) % thoHardVPoll.length;
            break;
          }
        }
      }
    } else {
      if (lv >= 5 && !isRelief) {
        const chosenTile = thoEasyPool[thoEasySeq++ % thoEasyPool.length];
        heavyAxes[String(chosenTile)] = thoEasySeq % 2 === 0 ? "H" : "V";
      }
    }

    const maxPath = isHard ? 180 : 135;
    const res = generateScrambledBoard(5, targetMd, minMd, maxMd, [], heavyAxes, [], maxPath, rng, usedBoards);
    const modifiers = {};
    if (Object.keys(heavyAxes).length > 0) modifiers.heavy_axes = heavyAxes;
    const lim = computeMoveLimit(res.solution_path.length, tier, isHard, "tho", lv, globalLv);
    if (lim > 0) modifiers.move_limit = lim;

    thoLevels.push({
      level: lv,
      global_level: globalLv,
      tier,
      size: 5,
      board: res.board,
      par_moves: computeParMoves(5, res.md, res.solution_path.length),
      manhattan: res.md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: res.solution_path,
    });
  }

  // ---------------- Ch.6 Trai Dat (5x5, 40 levels, global 181..220) ----------------
  const traiDatLevels = [];
  const tdObsPool = [0, 4, 20, 1, 3, 5];
  const tdHPool = [7, 8, 9, 12, 13, 14, 17, 18, 19];
  const tdVPool = [12, 13, 14, 17, 18, 19, 8, 9, 11, 16];
  const tdLockPool = [6, 7, 8, 9, 11, 12, 13, 14, 16, 17, 18, 19, 21, 22, 23];
  const tdRecentLockPos = [];
  let tdObsSeq = 0;
  let tdHSeq = 0;
  let tdVSeq = 0;
  let tdLockSeq = 0;

  for (let lv = 1; lv <= 40; lv++) {
    const globalLv = 180 + lv;
    const isBoss = lv === 40;
    const tier = computeTier(globalLv, isBoss, isHard);
    const isRelief = tier === "relief";
    const sw = getTierSawtoothWeight(tier, globalLv, isHard);
    const t = (lv - 1) / 39;

    const minMd = isHard ? 40 : 20;
    const maxMd = isHard ? 64 : 38;
    const base = isHard ? 44.8 + t * 14.5 : 23.8 + t * 11.4;
    const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

    let obstacles = [];
    const heavyAxes = {};
    let lockedTiles = [];

    const obsConflictH = (tileVal) => {
      const r = Math.floor((tileVal - 1) / 5);
      return obstacles.some((o) => Math.floor(o / 5) === r);
    };
    const obsConflictV = (tileVal) => {
      const c = (tileVal - 1) % 5;
      return obstacles.some((o) => (o % 5) === c);
    };
    const pickH = () => {
      for (let tries = 0; tries < tdHPool.length; tries++) {
        const cand = tdHPool[(tdHSeq + tries) % tdHPool.length];
        if (!obstacles.includes(cand - 1) && !obsConflictH(cand) && !heavyAxes[String(cand)]) {
          tdHSeq = (tdHSeq + tries + 1) % tdHPool.length;
          return cand;
        }
      }
      return 13;
    };
    const pickV = () => {
      for (let tries = 0; tries < tdVPool.length; tries++) {
        const cand = tdVPool[(tdVSeq + tries) % tdVPool.length];
        if (!obstacles.includes(cand - 1) && !obsConflictV(cand) && !heavyAxes[String(cand)]) {
          tdVSeq = (tdVSeq + tries + 1) % tdVPool.length;
          return cand;
        }
      }
      return 18;
    };
    const pickLock = () => {
      for (let tries = 0; tries < tdLockPool.length; tries++) {
        const cand = tdLockPool[(tdLockSeq + tries) % tdLockPool.length];
        if (!obstacles.includes(cand - 1) && !obstacles.includes(cand - 2) && !heavyAxes[String(cand)]) {
          tdLockSeq = (tdLockSeq + tries + 1) % tdLockPool.length;
          return cand;
        }
      }
      return 13;
    };

    if (isHard) {
      obstacles = [tdObsPool[tdObsSeq++ % tdObsPool.length]];
      heavyAxes[String(pickH())] = "H";
      if (!isRelief) {
        heavyAxes[String(pickV())] = "V";
      }
      lockedTiles = [pickLock()];
    } else {
      const phase = lv % 3;
      if (isRelief) {
        obstacles = [tdObsPool[tdObsSeq++ % tdObsPool.length]];
      } else if (phase === 1) {
        obstacles = [tdObsPool[tdObsSeq++ % tdObsPool.length]];
        heavyAxes[String(pickH())] = "H";
      } else if (phase === 2) {
        heavyAxes[String(pickV())] = "V";
        lockedTiles = [pickLock()];
      } else {
        obstacles = [tdObsPool[tdObsSeq++ % tdObsPool.length]];
        lockedTiles = [pickLock()];
      }
    }

    const maxPath = isHard ? 210 : 165;
    const avoidSet = new Set(tdRecentLockPos);
    const res = generateScrambledBoard(5, targetMd, minMd, maxMd, obstacles, heavyAxes, lockedTiles, maxPath, rng, usedBoards, avoidSet);
    if (lockedTiles.length > 0) {
      tdRecentLockPos.push(res.board.indexOf(lockedTiles[0]));
      if (tdRecentLockPos.length > 5) tdRecentLockPos.shift();
    }

    const modifiers = {};
    if (obstacles.length > 0) modifiers.obstacles = obstacles;
    if (Object.keys(heavyAxes).length > 0) modifiers.heavy_axes = heavyAxes;
    if (lockedTiles.length > 0) modifiers.locked_tiles = lockedTiles;
    const lim = computeMoveLimit(res.solution_path.length, tier, isHard, "trai_dat", lv, globalLv);
    if (lim > 0) modifiers.move_limit = lim;

    traiDatLevels.push({
      level: lv,
      global_level: globalLv,
      tier,
      size: 5,
      board: res.board,
      par_moves: computeParMoves(5, res.md, res.solution_path.length),
      manhattan: res.md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: res.solution_path,
    });
  }

  return {
    version: 5,
    difficulty: mode,
    max_grid: 5,
    curve: "playliner_4phase_10cycle",
    tiers: ["relief", "normal", "hard", "super_hard", "ultra_hard"],
    planets: {
      kim: { id: "kim", name: "Hành tinh Kim", mechanic: "metal_lock", total_levels: 30, levels: kimLevels },
      moc: { id: "moc", name: "Hành tinh Mộc", mechanic: "tree_obstacle", total_levels: 35, levels: mocLevels },
      thuy: { id: "thuy", name: "Hành tinh Thủy", mechanic: "ice_slide", total_levels: 35, levels: thuyLevels },
      hoa: { id: "hoa", name: "Hành tinh Hỏa", mechanic: "move_limit", total_levels: 40, levels: hoaLevels },
      tho: { id: "tho", name: "Hành tinh Thổ", mechanic: "heavy_axes", total_levels: 40, levels: thoLevels },
      trai_dat: { id: "trai_dat", name: "Trái Đất", mechanic: "five_elements", total_levels: 40, levels: traiDatLevels },
    },
  };
}

function summarize(db) {
  console.log(`\n=== ${db.difficulty.toUpperCase()} (${db.curve}, v${db.version}) ===`);
  const order = ["kim", "moc", "thuy", "hoa", "tho", "trai_dat"];
  const tierTotals = { relief: 0, normal: 0, hard: 0, super_hard: 0, ultra_hard: 0 };
  for (const pid of order) {
    const lvls = db.planets[pid].levels;
    const is3x3 = lvls[0].size === 3;
    const vals = lvls.map((l) => (is3x3 ? l.opt_moves : l.manhattan));
    const minV = Math.min(...vals);
    const maxV = Math.max(...vals);
    const avgV = vals.reduce((a, b) => a + b, 0) / vals.length;
    const limits = lvls.filter((l) => l.modifiers.move_limit).map((l) => l.modifiers.move_limit);
    const limStr = limits.length > 0 ? `limit=${Math.min(...limits)}..${Math.max(...limits)} (${limits.length} lvls)` : "no limit";
    const tCount = { h: 0, sh: 0, uh: 0 };
    for (const l of lvls) {
      tierTotals[l.tier] = (tierTotals[l.tier] || 0) + 1;
      if (l.tier === "hard") tCount.h++;
      if (l.tier === "super_hard") tCount.sh++;
      if (l.tier === "ultra_hard") tCount.uh++;
    }
    console.log(
      `  ${pid.padEnd(9)} (${lvls[0].size}x${lvls[0].size}, ${lvls.length} lv): ` +
        `${is3x3 ? "opt" : "MD "}=${minV}..${maxV} (avg ${avgV.toFixed(1)}) | H:${tCount.h} SH:${tCount.sh} UH:${tCount.uh} | ${limStr}`
    );
  }
  console.log(`  Tier totals: ${JSON.stringify(tierTotals)}`);
}

const hardOnly = process.argv.includes("--hard-only");
if (!hardOnly) {
  const easyDb = generateMode("easy");
  fs.writeFileSync(path.join(ROOT, "data", "levels_easy.json"), JSON.stringify(easyDb));
  summarize(easyDb);
}

const hardDb = generateMode("hard");
fs.writeFileSync(path.join(ROOT, "data", "levels_hard.json"), JSON.stringify(hardDb));
summarize(hardDb);
console.log(hardOnly ? "\nWrote data/levels_hard.json successfully (levels_easy.json untouched)." : "\nWrote data/levels_easy.json and data/levels_hard.json successfully.");
