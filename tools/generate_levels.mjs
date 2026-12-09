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
 * Forward simulation verifier: checks every move is legal and reaches solved state.
 */
function verifySolution(board, size, modifiers, solutionPath) {
  const b = board.slice();
  let [ex, ey] = findEmpty(b, size);
  const locked = new Set((modifiers.locked_tiles || []).map(Number));
  const heavy = modifiers.heavy_axes || {};

  const checkUnlocks = () => {
    for (const v of Array.from(locked)) {
      const req = Math.max(1, v - 1);
      if (b[req - 1] === req) {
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
function exactForwardBfs3x3WithLocks(board, lockedVals) {
  const size = 3;
  const locks = lockedVals.map(Number);
  const reqs = locks.map((v) => v - 1);
  let initMask = 0;
  for (let i = 0; i < locks.length; i++) {
    if (board[reqs[i] - 1] === reqs[i]) {
      return null; // Every locked tile must start actually locked!
    }
    initMask |= 1 << i;
  }

  const startKey = `${boardKey(board)}|${initMask}`;
  const visited = new Map();
  visited.set(startKey, { dist: 0, parent: null, move: null, board, lockMask: initMask });
  const queue = [startKey];
  let qHead = 0;

  while (qHead < queue.length) {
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
        if ((nm & (1 << i)) !== 0 && nb[reqs[i] - 1] === reqs[i]) {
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
      if (b[v - 2] === v - 1) locked.delete(v);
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
function generateScrambledBoard(size, targetMd, minMd, maxMd, obstacles, heavyAxes, lockedTiles, maxPathLen, rng, usedBoards) {
  const obsSet = new Set(obstacles);
  const hasLock = lockedTiles.length > 0;
  const lockedVal = hasLock ? lockedTiles[0] : -1;

  for (let attempt = 0; attempt < 250; attempt++) {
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
      // Phase 1: move freely (can move lockedVal) for a small number of steps,
      // then ensure reqVal = lockedVal - 1 is at its solved slot reqVal - 1.
      // Actually simplest guaranteed way:
      // In Phase 1, do steps WITHOUT moving reqVal (so reqVal stays at reqVal - 1!),
      // while moving other tiles including lockedVal!
      const reqVal = lockedVal - 1;
      const p1Steps = Math.max(4, Math.floor(targetMd * 0.45));
      for (let s = 0; s < p1Steps; s++) {
        if (!doStep(reqVal, 1)) break;
      }
      // Phase 2: now freeze lockedVal, and allow reqVal to move!
      // Keep stepping until reqVal is NOT at reqVal - 1 and MD is near targetMd.
      const maxTotalSteps = Math.min(maxPathLen, Math.max(targetMd * 2 + 12, 35));
      let bestSnapshot = null;
      let bestDiff = 9999;

      for (let s = 0; s < maxTotalSteps; s++) {
        const curMd = manhattan(b, size);
        const dir = curMd < targetMd ? 1 : (curMd > targetMd ? -1 : 0);
        if (!doStep(lockedVal, dir)) break;

        const md = manhattan(b, size);
        if (b[reqVal - 1] !== reqVal && md >= minMd && md <= maxMd) {
          const diff = Math.abs(md - targetMd);
          if (diff < bestDiff) {
            bestDiff = diff;
            bestSnapshot = { board: b.slice(), revMoves: revMoves.slice(), md };
            if (diff === 0 && revMoves.length >= targetMd) break;
          }
        }
      }

      if (bestSnapshot) {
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

function generateMode(mode) {
  const isHard = mode === "hard";
  const rng = createRng(isHard ? 20260442 : 20260220);
  const sawtooth = isHard
    ? [0.88, 0.94, 1.00, 1.06, 1.12, 0.85]
    : [0.80, 0.90, 0.98, 1.06, 1.12, 0.78];

  const usedBoards = new Set();

  // ---------------- Ch.1 Kim (3x3, 30 levels) ----------------
  const kimLevels = [];
  const bfsKim = get3x3BfsByDist([]);
  for (let lv = 1; lv <= 30; lv++) {
    const isRelief = lv % 6 === 0;
    const isBoss = lv === 30;
    const sw = sawtooth[(lv - 1) % 6];

    let targetOpt;
    if (isHard) {
      const t = (lv - 1) / 29;
      const base = 16.5 + t * 5.2;
      targetOpt = clamp(Math.round(base * sw), 14, 24);
    } else if (lv <= 5) {
      targetOpt = lv + 1; // Easy: 2..6
    } else {
      const t = (lv - 6) / 24;
      const base = 6.7 + t * 4.4;
      targetOpt = clamp(Math.round(base * sw), 2, 12);
    }

    const useLock = isHard ? true : (lv >= 16 && lv % 4 === 0);
    const tryDoubleLock = isHard && lv >= 18 && !isRelief && (lv % 2 === 0 || isBoss);
    let chosen = null;
    const modifiers = {};

    if (tryDoubleLock) {
      const pairCandidates = [
        [5, 8],
        [6, 8],
        [5, 7],
        [4, 7],
      ];
      const pair = pairCandidates[lv % pairCandidates.length];
      for (let dOff = 0; dOff <= 4 && !chosen; dOff++) {
        const tryDists = dOff === 0 ? [targetOpt - 2] : [targetOpt - 2 - dOff, targetOpt - 2 + dOff];
        for (const d of tryDists) {
          const keys = bfsKim.byDist.get(d);
          if (!keys || keys.length === 0) continue;
          const startIdx = Math.floor(rng() * keys.length);
          for (let tries = 0; tries < Math.min(120, keys.length); tries++) {
            const k = keys[(startIdx + tries) % keys.length];
            if (usedBoards.has(`kim|${k}`)) continue;
            const b = bfsKim.visited.get(k).board;
            const res = exactForwardBfs3x3WithLocks(b, pair);
            if (!res) continue;
            if (res.optMoves >= 14 && res.optMoves <= 24 && Math.abs(res.optMoves - targetOpt) <= 2) {
              chosen = { board: b.slice(), optMoves: res.optMoves, solution_path: res.solutionPath };
              modifiers.locked_tiles = pair.slice();
              usedBoards.add(`kim|${k}`);
              break;
            }
          }
          if (chosen) break;
        }
      }
    }

    if (useLock && !chosen) {
      const lockCandidates = [5, 6, 7, 8];
      const lockedVal = lockCandidates[lv % lockCandidates.length];
      const maxOpt = isHard ? 24 : 12;
      const minOpt = isHard ? 14 : 2;
      for (let dOff = 0; dOff <= 6 && !chosen; dOff++) {
        const tryDists = dOff === 0 ? [targetOpt] : [targetOpt - dOff, targetOpt + dOff];
        for (const d of tryDists) {
          const keys = bfsKim.byDist.get(d);
          if (!keys || keys.length === 0) continue;
          const startIdx = Math.floor(rng() * keys.length);
          for (let tries = 0; tries < Math.min(120, keys.length); tries++) {
            const k = keys[(startIdx + tries) % keys.length];
            if (usedBoards.has(`kim|${k}`)) continue;
            const b = bfsKim.visited.get(k).board;
            const res = exactForwardBfs3x3WithLock(b, lockedVal);
            if (!res) continue;
            if (res.optMoves >= minOpt && res.optMoves <= maxOpt && Math.abs(res.optMoves - targetOpt) <= 1) {
              chosen = { board: b.slice(), optMoves: res.optMoves, solution_path: res.solutionPath };
              modifiers.locked_tiles = [lockedVal];
              usedBoards.add(`kim|${k}`);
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

    const ver = verifySolution(chosen.board, 3, modifiers, chosen.solution_path);
    if (!ver.ok) throw new Error(`Kim ${mode} lv ${lv} invalid: ${ver.reason}`);

    kimLevels.push({
      level: lv,
      size: 3,
      board: chosen.board,
      opt_moves: chosen.optMoves,
      par_moves: chosen.optMoves,
      manhattan: manhattan(chosen.board, 3),
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: chosen.solution_path,
    });
  }

  // ---------------- Ch.2 Moc (Easy: 3x3, Hard: 4x4, 35 levels) ----------------
  const mocLevels = [];
  for (let lv = 1; lv <= 35; lv++) {
    const isRelief = lv % 6 === 0;
    const isBoss = lv === 35;
    const sw = sawtooth[(lv - 1) % 6];
    const t = (lv - 1) / 34;

    if (isHard) {
      const minMd = 16;
      const maxMd = 28;
      const base = 19.0 + t * 7.2;
      const targetMd = clamp(Math.round(base * sw), minMd, maxMd);
      const obstacles = lv % 2 === 0 ? [0] : [3];
      const res = generateScrambledBoard(4, targetMd, minMd, maxMd, obstacles, {}, [], 110, rng, usedBoards);
      const par = Math.floor(res.md * 1.45) + 7;
      mocLevels.push({
        level: lv,
        size: 4,
        board: res.board,
        par_moves: par,
        manhattan: res.md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers: { obstacles },
        solution_path: res.solution_path,
      });
    } else {
      const base = 11.8 + t * 4.0;
      const targetOpt = clamp(Math.round(base * sw), 10, 17);

      const hasObs = lv >= 5 && !isRelief;
      const obstacles = hasObs ? (lv % 2 === 0 ? [0] : [2]) : [];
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

      mocLevels.push({
        level: lv,
        size: 3,
        board: chosen.board,
        opt_moves: chosen.optMoves,
        par_moves: chosen.optMoves,
        manhattan: manhattan(chosen.board, 3),
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: chosen.solution_path,
      });
    }
  }

  // ---------------- Ch.3 Thuy (4x4, 35 levels) ----------------
  const thuyLevels = [];
  for (let lv = 1; lv <= 35; lv++) {
    const isRelief = lv % 6 === 0;
    const isBoss = lv === 35;
    const sw = sawtooth[(lv - 1) % 6];
    const t = (lv - 1) / 34;

    const minMd = isHard ? 24 : 8;
    const maxMd = isHard ? 38 : 18;
    const base = isHard ? 27.0 + t * 9.0 : 10.5 + t * 6.0;
    const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

    let lockedTiles = [];
    if (isHard && lv >= 8 && lv % 3 === 0) {
      const lockPool = [9, 10, 11, 13, 14];
      lockedTiles = [lockPool[lv % lockPool.length]];
    }

    const res = generateScrambledBoard(4, targetMd, minMd, maxMd, [], {}, lockedTiles, 125, rng, usedBoards);
    const par = Math.floor(res.md * 1.45) + 7;
    const modifiers = { ice_slide: true };
    if (lockedTiles.length > 0) modifiers.locked_tiles = lockedTiles;

    thuyLevels.push({
      level: lv,
      size: 4,
      board: res.board,
      par_moves: par,
      manhattan: res.md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: res.solution_path,
    });
  }

  // ---------------- Ch.4 Hoa (Easy: 4x4 w/ move_limit, Hard: 5x5 no limit, 40 levels) ----------------
  const hoaLevels = [];
  for (let lv = 1; lv <= 40; lv++) {
    const isRelief = lv % 6 === 0;
    const isBoss = lv === 40;
    const sw = sawtooth[(lv - 1) % 6];
    const t = (lv - 1) / 39;

    if (isHard) {
      const minMd = 24;
      const maxMd = 42;
      const base = 28.5 + t * 11.2;
      const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

      let obstacles = [];
      let lockedTiles = [];
      const lockPool = [12, 13, 14, 18, 19];
      if (isRelief) {
        if (lv % 12 === 0) {
          obstacles = [0];
        } else {
          lockedTiles = [lockPool[lv % lockPool.length]];
        }
      } else if (lv % 3 === 1) {
        obstacles = [0];
        lockedTiles = [lockPool[lv % lockPool.length]];
      } else if (lv % 3 === 2) {
        obstacles = [4];
        lockedTiles = [lockPool[(lv + 2) % lockPool.length]];
      } else {
        obstacles = lv % 2 === 0 ? [0] : [4];
        lockedTiles = [lockPool[(lv + 1) % lockPool.length]];
      }

      const res = generateScrambledBoard(5, targetMd, minMd, maxMd, obstacles, {}, lockedTiles, 145, rng, usedBoards);
      const par = Math.floor(res.md * 1.45) + 10;
      const modifiers = {};
      if (obstacles.length > 0) modifiers.obstacles = obstacles;
      if (lockedTiles.length > 0) modifiers.locked_tiles = lockedTiles;

      hoaLevels.push({
        level: lv,
        size: 5,
        board: res.board,
        par_moves: par,
        manhattan: res.md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: res.solution_path,
      });
    } else {
      const minMd = 14;
      const maxMd = 26;
      const base = 16.2 + t * 8.0;
      const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

      const estPar = Math.floor(targetMd * 1.45) + 7;
      let estLimit = 120;
      if (!isRelief) {
        const mult = isBoss ? 2.15 : 2.35;
        estLimit = Math.floor(estPar * mult) + 24;
      }

      const maxPath = Math.max(30, Math.floor(estLimit * 0.85));
      const res = generateScrambledBoard(4, targetMd, minMd, maxMd, [], {}, [], maxPath, rng, usedBoards);
      const par = Math.floor(res.md * 1.45) + 7;
      const modifiers = {};
      if (!isRelief) {
        const mult = isBoss ? 2.15 : 2.35;
        modifiers.move_limit = Math.max(res.solution_path.length + 8, Math.floor(par * mult) + 24);
      }

      hoaLevels.push({
        level: lv,
        size: 4,
        board: res.board,
        par_moves: par,
        manhattan: res.md,
        is_boss: isBoss,
        is_relief: isRelief,
        modifiers,
        solution_path: res.solution_path,
      });
    }
  }

  // ---------------- Ch.5 Tho (5x5, 40 levels) ----------------
  const thoLevels = [];
  for (let lv = 1; lv <= 40; lv++) {
    const isRelief = lv % 6 === 0;
    const isBoss = lv === 40;
    const sw = sawtooth[(lv - 1) % 6];
    const t = (lv - 1) / 39;

    const minMd = isHard ? 32 : 14;
    const maxMd = isHard ? 52 : 28;
    const base = isHard ? 36.5 + t * 12.6 : 17.8 + t * 8.6;
    const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

    const heavyAxes = {};
    if (isHard) {
      const hTiles = [7, 8, 12, 13];
      heavyAxes[String(hTiles[lv % hTiles.length])] = "H";
      if (!isRelief) {
        const vTiles = [17, 18, 9, 14];
        for (const vt of vTiles) {
          if (!heavyAxes[String(vt)]) {
            heavyAxes[String(vt)] = "V";
            break;
          }
        }
      }
    } else {
      if (lv >= 5 && !isRelief) {
        const tiles = [7, 8, 12, 13, 17, 18];
        const chosenTile = tiles[lv % tiles.length];
        heavyAxes[String(chosenTile)] = lv % 2 === 0 ? "H" : "V";
      }
    }

    const maxPath = isHard ? 175 : 130;
    const res = generateScrambledBoard(5, targetMd, minMd, maxMd, [], heavyAxes, [], maxPath, rng, usedBoards);
    const par = Math.floor(res.md * 1.45) + 10;
    const modifiers = {};
    if (Object.keys(heavyAxes).length > 0) modifiers.heavy_axes = heavyAxes;

    thoLevels.push({
      level: lv,
      size: 5,
      board: res.board,
      par_moves: par,
      manhattan: res.md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: res.solution_path,
    });
  }

  // ---------------- Ch.6 Trai Dat (5x5, 40 levels) ----------------
  const traiDatLevels = [];
  for (let lv = 1; lv <= 40; lv++) {
    const isRelief = lv % 6 === 0;
    const isBoss = lv === 40;
    const sw = sawtooth[(lv - 1) % 6];
    const t = (lv - 1) / 39;

    const minMd = isHard ? 40 : 20;
    const maxMd = isHard ? 62 : 36;
    const base = isHard ? 44.5 + t * 14.5 : 23.5 + t * 11.2;
    const targetMd = clamp(Math.round(base * sw), minMd, maxMd);

    let obstacles = [];
    const heavyAxes = {};
    let lockedTiles = [];

    if (isHard) {
      // Full Five-Elements convergence: obstacles + 2 heavy_axes + safe locked_tiles (no move_limit!)
      obstacles = lv % 2 === 0 ? [0] : [4];
      const hTile = lv % 2 === 0 ? 8 : 7;
      heavyAxes[String(hTile)] = "H";
      const vTile = lv % 2 === 0 ? 17 : 18;
      heavyAxes[String(vTile)] = "V";
      const lockPool = [13, 14, 19, 12];
      for (const cand of lockPool) {
        if (!obstacles.includes(cand - 1) && !obstacles.includes(cand - 2) && !heavyAxes[String(cand)]) {
          lockedTiles = [cand];
          break;
        }
      }
    } else {
      // Easy: cleanly alternate 1-2 mechanics
      const phase = lv % 3;
      if (isRelief) {
        obstacles = lv % 12 === 0 ? [0] : [4];
      } else if (phase === 1) {
        obstacles = [0];
        heavyAxes["8"] = "H";
      } else if (phase === 2) {
        heavyAxes["12"] = "V";
        lockedTiles = [14];
      } else {
        obstacles = [4];
        lockedTiles = [13];
      }
    }

    let maxPath = 205;
    if (!isHard) {
      const estPar = Math.floor(targetMd * 1.45) + 10;
      let estLimit = 160;
      if (lv >= 6 && !isRelief) {
        const mult = isBoss ? 2.15 : 2.35;
        estLimit = Math.floor(estPar * mult) + 32;
      }
      maxPath = Math.max(45, Math.floor(estLimit * 0.85));
    }

    const res = generateScrambledBoard(5, targetMd, minMd, maxMd, obstacles, heavyAxes, lockedTiles, maxPath, rng, usedBoards);
    const par = Math.floor(res.md * 1.45) + 10;

    const modifiers = {};
    if (obstacles.length > 0) modifiers.obstacles = obstacles;
    if (Object.keys(heavyAxes).length > 0) modifiers.heavy_axes = heavyAxes;
    if (lockedTiles.length > 0) modifiers.locked_tiles = lockedTiles;

    if (!isHard && lv >= 6 && !isRelief) {
      const mult = isBoss ? 2.15 : 2.35;
      modifiers.move_limit = Math.max(res.solution_path.length + 10, Math.floor(par * mult) + 32);
    }

    traiDatLevels.push({
      level: lv,
      size: 5,
      board: res.board,
      par_moves: par,
      manhattan: res.md,
      is_boss: isBoss,
      is_relief: isRelief,
      modifiers,
      solution_path: res.solution_path,
    });
  }

  return {
    version: 4,
    difficulty: mode,
    max_grid: 5,
    curve: "sawtooth_6cycle",
    sawtooth_weights: sawtooth,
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
  console.log(`\n=== ${db.difficulty.toUpperCase()} ===`);
  const order = ["kim", "moc", "thuy", "hoa", "tho", "trai_dat"];
  for (const pid of order) {
    const lvls = db.planets[pid].levels;
    const is3x3 = lvls[0].size === 3;
    const vals = lvls.map((l) => (is3x3 ? l.opt_moves : l.manhattan));
    const minV = Math.min(...vals);
    const maxV = Math.max(...vals);
    const avgV = vals.reduce((a, b) => a + b, 0) / vals.length;
    const limits = lvls.filter((l) => l.modifiers.move_limit).map((l) => l.modifiers.move_limit);
    const limStr = limits.length > 0 ? `limit=${Math.min(...limits)}..${Math.max(...limits)} (${limits.length} lvls)` : "no limit";
    console.log(
      `  ${pid.padEnd(9)} (${lvls[0].size}x${lvls[0].size}, ${lvls.length} lv): ` +
        `${is3x3 ? "opt" : "MD "}=${minV}..${maxV} (avg ${avgV.toFixed(1)}) | ${limStr}`
    );
  }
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
