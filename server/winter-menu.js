// FoodPeto Winter Special: one non-veg, one egg and one veg bowl for every day of the week, plus the 7- and 28-bowl plans.
// applyWinterMenu() runs once per database (new or existing) and also moves menus saved in the old
// morning/evening format to the three sections used now: non-veg, egg, veg.
const L = require('../web/shared/logic');

const PRICES = { nonveg: { '250 g': 230, '500 g': 330 }, egg: { '250 g': 190, '500 g': 290 }, veg: { '250 g': 170, '500 g': 250 } };

const MENU = {
  mon: {
    nonveg: ['Cozy Chicken & Pumpkin Stew', 'Chicken, rice, pumpkin, carrot, green beans', ['🍗', '🎃', '🥕', '#FCE8D4', '#F2C79B']],
    egg: ['Sunrise Khichdi Bowl', 'Fully cooked egg, moong dal, rice, pumpkin, carrot', ['🍳', '🍚', '🎃', '#FFF3D6', '#F6DE9C']],
    veg: ['Winter Warmer Moong Khichdi', 'Moong dal, rice, pumpkin, carrot, peas', ['🍲', '🎃', '🫛', '#FBF0D2', '#F0D98F']],
  },
  tue: {
    nonveg: ['Fish Fest Rohu Bowl', 'Boneless rohu, rice, sweet potato, peas, spinach', ['🐟', '🍠', '🥬', '#E8F0EA', '#C9DBCC']],
    egg: ['Eggs-tra Quinoa Bowl', 'Fully cooked egg, quinoa, spinach, peas, carrot', ['🍳', '🥬', '🫛', '#FFF4DA', '#F4DC9A']],
    veg: ['Quinoa Quest Bowl', 'Quinoa, paneer, pumpkin, spinach, peas', ['🧀', '🌾', '🥬', '#EEF4EC', '#CFE0C9']],
  },
  wed: {
    nonveg: ['Mutton Meadow Bowl', 'Mutton, sweet potato, green beans, rice', ['🍖', '🍠', '🍚', '#F3E0D2', '#E2BFA4']],
    egg: ['Sunny Egg & Oats Bowl', 'Fully cooked eggs, oats, carrot, peas', ['🍳', '🥣', '🥕', '#FFF3D6', '#F3D98E']],
    veg: ['Ragi Rise & Shine Bowl', 'Ragi, paneer, carrot, pumpkin', ['🌾', '🧀', '🥕', '#F7EEDC', '#E8D3AC']],
  },
  thu: {
    nonveg: ['Sardine Splash Bowl', 'Boneless sardine, rice, pumpkin, peas', ['🐠', '🍚', '🎃', '#E6EEF2', '#C5D6DF']],
    egg: ['Sweet Potato Snuggle Egg Bowl', 'Fully cooked egg, sweet potato, rice, spinach, green beans', ['🍳', '🍠', '🥬', '#FFF1D9', '#F1D39C']],
    veg: ['Sweet Potato Snuggle Bowl', 'Paneer, moong dal, sweet potato, spinach', ['🍠', '🧀', '🥬', '#FBE7D7', '#F0C6A4']],
  },
  fri: {
    nonveg: ['Bajra Bonfire Chicken Bowl', 'Chicken, bajra, carrot, peas', ['🍗', '🌾', '🥕', '#F4EAD5', '#E9D3A8']],
    egg: ['Ragi Egg Rise Bowl', 'Fully cooked egg, ragi, carrot, pumpkin, peas', ['🍳', '🌾', '🎃', '#FFF3D6', '#F6DE9C']],
    veg: ['Masoor Dal Cuddle Bowl', 'Masoor dal, paneer, sweet potato, green beans', ['🥘', '🧀', '🍠', '#F7E6D8', '#E8C3A5']],
  },
  sat: {
    nonveg: ['Tuna Treat Bowl', 'Tuna, pumpkin, spinach, rice', ['🐟', '🎃', '🥬', '#E3EEF0', '#BFD8DD']],
    egg: ['Egg-citing Rainbow Bowl', 'Fully cooked eggs, oats, banana, pumpkin, chicken', ['🍳', '🍌', '🎃', '#FFF4DA', '#F4DC9A']],
    veg: ['Rajma Rustle Bowl', 'Well-boiled rajma, paneer, sweet potato, green beans', ['🫘', '🧀', '🍠', '#F5E1DA', '#E3B8A9']],
  },
  sun: {
    nonveg: ['Sunday Roast Chicken & Liver Bowl', 'Chicken, a little liver, rice, carrot, peas', ['🍗', '🍚', '🫛', '#F2E3DC', '#DDBBAA']],
    egg: ['Sunday Egg & Paneer Brunch Bowl', 'Fully cooked egg, paneer, rice, carrot, peas, spinach', ['🍳', '🧀', '🥕', '#FFF1D9', '#F1D39C']],
    veg: ['Winter Garden Paneer Scramble Bowl', 'Paneer, carrot, peas, spinach, rice', ['🧀', '🥕', '🥬', '#E9F2E4', '#C8DDBE']],
  },
};
const idOf = (day, section) => `w-${day}-${section}`;

// Like the rest of the library: veg bowls are for dogs (cats need meat or egg), the others suit both.
// kcal 0 = not measured yet, so the apps leave it out until it's filled in from Admin → Recipe library.
function winterRecipes() {
  return L.DAYS.flatMap((day) => L.SECTION_IDS.map((section) => {
    const [name, ingredients, art] = MENU[day][section];
    return { id: idOf(day, section), name, ingredients, diet: section, course: 'meal', price: PRICES[section]['250 g'], price500: PRICES[section]['500 g'], kcal: 0, art,
      species: section === 'veg' ? ['dog'] : ['dog', 'cat'], tags: ['Winter special'], rating: 4.5, ratings: 0, available: true };
  }));
}
function winterDays() {
  return Object.fromEntries(L.DAYS.map((day) => [day, Object.fromEntries(L.SECTION_IDS.map((s) => [s, idOf(day, s)]))]));
}
const WINTER_NOTE = 'Winter Special — warm, fresh and homemade bowls, cooked in small batches in Jaipur ❄️';

const plan = (id, days, name, badge, desc, prices) => ({ id, name, days, mealsPerDay: 1, badge, desc, prices, price: L.planFrom({ prices }), mrp: 0, active: true });
const winterPlans = () => [
  plan('bowls7', 7, 'Weekly Bowls', 'Most popular', 'One fresh bowl a day for a week, delivery included.',
    { nonveg: { '250 g': 1800, '500 g': 2400 }, egg: { '250 g': 1500, '500 g': 2100 }, veg: { '250 g': 1300, '500 g': 1800 } }),
  plan('bowls28', 28, 'Monthly Bowls', 'Best value', 'One fresh bowl a day for four weeks, delivery included.',
    { nonveg: { '250 g': 6900, '500 g': 9500 }, egg: { '250 g': 5800, '500 g': 8200 }, veg: { '250 g': 5000, '500 g': 7000 } }),
];

/** Old menus had morning/evening slots. Keep the morning dish (or evening if empty) per section; the original stays in legacyDays. */
function convertMenu(st, m) {
  if (!L.DAYS.some((d) => m.days[d] && (m.days[d].morning || m.days[d].evening))) return;
  const dietOf = (id) => (st.recipes.find((r) => r.id === id) || {}).diet;
  const days = L.emptyMenu().days;
  L.DAYS.forEach((d) => {
    const old = m.days[d] || {}; const ids = ['morning', 'evening'].flatMap((s) => (old[s] ? [old[s].nonveg, old[s].veg] : [])).filter(Boolean);
    L.SECTION_IDS.forEach((s) => { days[d][s] = ids.find((id) => dietOf(id) === s) || null; });
  });
  m.legacyDays = m.days; m.days = days;
}

/** Runs once per database: adds the winter dishes and plans and publishes the menu for this week and next week. */
function applyWinterMenu(st) {
  if (st.meta.winterMenu) return; st.meta.winterMenu = true;
  const r2 = st.recipes.find((r) => r.id === 'r2' && /^egg/i.test(r.name)); if (r2) r2.diet = 'egg'; // was filed under non-veg before there was an egg section
  Object.values(st.menus).forEach((m) => convertMenu(st, m));
  st.recipes = [...winterRecipes(), ...st.recipes];
  const wk = L.weekKey();
  [wk, L.addWeeks(wk, 1)].forEach((k) => { st.menus[k] = { status: 'published', publishedAt: Date.now(), days: winterDays(), note: WINTER_NOTE }; });
  // The old two-meals-a-day plans are hidden, not deleted: people already subscribed keep theirs.
  st.plans.forEach((p) => { p.active = false; });
  st.plans = [...winterPlans(), ...st.plans];
  const b = st.banners.find((x) => x.id === 'b1' && /diwali/i.test(x.title));
  if (b) Object.assign(b, { title: 'Winter Special menu is live', sub: 'Warm non-veg, egg & veg bowls every day', emoji: '❄️' });
}

module.exports = { applyWinterMenu, winterRecipes, winterDays };
