#!/usr/bin/env node
// Generates test/fixtures/logic_fixtures.json by running the REAL web/shared/logic.js (the file the server uses)
// on a fixed set of inputs. test/logic_parity_test.dart checks the Dart port gives identical results.
//
//   node mobile/tool/gen_logic_fixtures.js
const fs = require('fs');
const path = require('path');
const L = require('../../web/shared/logic.js');

const settings = { city: 'Jaipur', deliveryFee: 29, freeAbove: 499, packing: 10, gstPct: 5, kitchenOpen: true, referralsPerReward: 5, freeMealCap: 300 };
const coupons = [
  { code: 'WELCOME50', desc: '', type: 'pct', value: 50, max: 100, min: 199, active: true },
  { code: 'FRESHPAW', desc: '', type: 'flat', value: 75, max: 75, min: 399, active: true },
  { code: 'FREEDEL', desc: '', type: 'delivery', value: 0, max: 0, min: 0, active: true },
  { code: 'OLD', desc: '', type: 'flat', value: 50, max: 50, min: 0, active: false },
];
const recipes = [
  { id: 'r1', course: 'meal', price: 179, price500: 259 }, { id: 'r2', course: 'meal', price: 249 }, { id: 't1', course: 'treat', price: 99 }, { id: 'a1', course: 'addon', price: 49 },
];
const line = (recipeId, portion, qty, course) => { const r = recipes.find((x) => x.id === recipeId); return { recipeId, course, price: course === 'meal' ? L.portionPrice(r, portion) : r.price, qty }; };
const carts = [
  [],
  [line('r1', '250 g', 1, 'meal')],
  [line('r1', '500 g', 2, 'meal'), line('t1', 'Pack', 1, 'treat')],
  [line('r2', '500 g', 1, 'meal'), line('r1', '250 g', 3, 'meal'), line('a1', 'Pack', 2, 'addon')],
  [line('t1', 'Pack', 1, 'treat')],
  [line('r2', '250 g', 1, 'meal')],
  [{ recipeId: 'r2', price: 349, qty: 1 }], // no course on the line → looked up from recipes
];
const quotes = [];
for (const items of carts) for (const coupon of [null, 'WELCOME50', 'freshpaw', 'FREEDEL', 'OLD', 'NOPE']) for (const freeMeal of [false, true]) {
  quotes.push({ items, coupon, freeMeal, out: L.quote({ settings, coupons, recipes }, items, coupon, { freeMeal }) });
}
const portions = [];
for (const base of [49, 99, 179, 185, 249, 263, 349]) for (const price500 of [null, 290]) for (const p of ['250 g', '500 g', 'Pack']) portions.push({ base, price500, portion: p, out: L.portionPrice({ price: base, price500 }, p) });
const dates = [];
for (let i = 0; i < 800; i += 3) {
  const d = new Date(2024, 11, 20); d.setDate(d.getDate() + i);
  const k = L.weekKey(d);
  dates.push({ y: d.getFullYear(), m: d.getMonth() + 1, d: d.getDate(), key: k, start: L.weekStart(k).toDateString(), next: L.addWeeks(k, 1), prev: L.addWeeks(k, -1), label: L.weekLabel(k), wed: L.dateOf(k, 'wed').toDateString() });
}
const out = path.join(__dirname, '..', 'test', 'fixtures', 'logic_fixtures.json');
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, JSON.stringify({ settings, coupons, recipes, quotes, portions, dates }, null, 1));
console.log(`wrote ${path.relative(process.cwd(), out)}: ${quotes.length} quotes, ${portions.length} portions, ${dates.length} dates`);
