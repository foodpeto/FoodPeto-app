// FoodPeto Winter Special for cats: one non-veg and one egg bowl for every day of the week.
// Cats are meat-eaters, so the cat menu has no veg section. The bowls live in menu.cats.days next to the dog menu.
// applyCatMenu() runs once per database (new or existing).
const L = require('../web/shared/logic');

const PRICES = { nonveg: { '250 g': 230, '500 g': 330 }, egg: { '250 g': 190, '500 g': 290 } };

const MENU = {
  mon: {
    nonveg: ['Whisker Wellness Chicken Bowl', 'Chicken, a little pumpkin', ['🍗', '🎃', '🐱', '#FCE8D4', '#F2C79B']],
    egg: ['Sunrise Egg Bowl', 'Fully cooked egg, chicken, pumpkin', ['🍳', '🍗', '🎃', '#FFF3D6', '#F6DE9C']],
  },
  tue: {
    nonveg: ['Purrfect Rohu Bowl', 'Boneless rohu, a little pumpkin', ['🐟', '🎃', '🐱', '#E8F0EA', '#C9DBCC']],
    egg: ['Eggs-tra Purr Bowl', 'Fully cooked egg, chicken, soft carrot', ['🍳', '🍗', '🥕', '#FFF4DA', '#F4DC9A']],
  },
  wed: {
    nonveg: ['Mutton Mew Bowl', 'Mutton, a little pumpkin', ['🍖', '🎃', '🐱', '#F3E0D2', '#E2BFA4']],
    egg: ['Sunny Egg Bowl', 'Fully cooked eggs, chicken, a little oats', ['🍳', '🍗', '🥣', '#FFF3D6', '#F3D98E']],
  },
  thu: {
    nonveg: ['Sardine Sunbeam Bowl', 'Boneless sardine, a little pumpkin', ['🐠', '🎃', '🐱', '#E6EEF2', '#C5D6DF']],
    egg: ['Snuggle Egg Bowl', 'Fully cooked egg, mutton, a little sweet potato', ['🍳', '🍖', '🍠', '#FFF1D9', '#F1D39C']],
  },
  fri: {
    nonveg: ['Chicken Cuddle Bowl', 'Chicken, soft carrot', ['🍗', '🥕', '🐱', '#F4EAD5', '#E9D3A8']],
    egg: ['Egg & Rohu Bowl', 'Fully cooked egg, boneless rohu, a little pumpkin', ['🍳', '🐟', '🎃', '#FFF3D6', '#F6DE9C']],
  },
  sat: {
    nonveg: ['Tuna Treat Bowl', 'Tuna, chicken, a little pumpkin', ['🐟', '🍗', '🎃', '#E3EEF0', '#BFD8DD']],
    egg: ['Egg-citing Rainbow Bowl', 'Fully cooked eggs, chicken, pumpkin', ['🍳', '🍗', '🎃', '#FFF4DA', '#F4DC9A']],
  },
  sun: {
    nonveg: ['Sunday Chicken & Liver Bowl', 'Chicken, a very little liver', ['🍗', '🍖', '🐱', '#F2E3DC', '#DDBBAA']],
    egg: ['Sunday Egg Brunch Bowl', 'Fully cooked egg, chicken, soft green beans', ['🍳', '🍗', '🫛', '#FFF1D9', '#F1D39C']],
  },
};
const idOf = (day, section) => `cat-${day}-${section}`;
const CAT_NOTE = 'Winter Special — warm, fresh and homemade bowls for cats ❄️';

// kcal 0 = not measured yet, so the apps leave it out until it's filled in from Admin → Recipe library.
function catRecipes() {
  return L.DAYS.flatMap((day) => L.CAT_SECTION_IDS.map((section) => {
    const [name, ingredients, art] = MENU[day][section];
    return { id: idOf(day, section), name, ingredients, diet: section, course: 'meal', price: PRICES[section]['250 g'], price500: PRICES[section]['500 g'], kcal: 0, art,
      species: ['cat'], tags: ['Winter special'], rating: 4.5, ratings: 0, available: true };
  }));
}
function catDays() {
  return Object.fromEntries(L.DAYS.map((day) => [day, Object.fromEntries(L.CAT_SECTION_IDS.map((s) => [s, idOf(day, s)]))]));
}

/** Runs once per database: adds the cat dishes and puts them on the cat menu for this week and next week. */
function applyCatMenu(st) {
  if (st.meta.catMenu) return; st.meta.catMenu = true;
  // The existing weekly menu is now the dog menu, so its winter bowls are for dogs only.
  st.recipes.forEach((r) => { if (/^w-/.test(r.id)) r.species = ['dog']; });
  const have = new Set(st.recipes.map((r) => r.id));
  st.recipes = [...catRecipes().filter((r) => !have.has(r.id)), ...st.recipes];
  Object.values(st.menus).forEach((m) => { if (!m.cats) m.cats = { days: L.emptyCatDays(), note: '' }; });
  const wk = L.weekKey();
  [wk, L.addWeeks(wk, 1)].forEach((k) => {
    if (!st.menus[k]) st.menus[k] = L.emptyMenu(); // a week with no menu yet stays a draft
    st.menus[k].cats = { days: catDays(), note: CAT_NOTE };
  });
}

module.exports = { applyCatMenu, catRecipes, catDays };
