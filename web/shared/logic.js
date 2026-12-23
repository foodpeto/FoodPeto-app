/* FoodPeto shared business logic — loaded by the browser apps AND the Node server,
 * so prices, weeks and bills are computed identically on both sides. Pure functions only. */
(function (root, factory) {
  const L = factory();
  if (typeof module === 'object' && module.exports) module.exports = L; else root.FPLogic = L;
})(typeof self !== 'undefined' ? self : this, function () {
  const DAYS = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  const DAY_NAMES = { mon: 'Monday', tue: 'Tuesday', wed: 'Wednesday', thu: 'Thursday', fri: 'Friday', sat: 'Saturday', sun: 'Sunday' };
  /** The weekly menu has one bowl per section per day: menu.days[day][section.id] = recipe id. Section ids match recipe.diet. */
  const SECTIONS = [
    { id: 'nonveg', label: 'Non-veg', emoji: '🍗', sub: 'Chicken, mutton & fish' },
    { id: 'egg', label: 'Egg meal', emoji: '🥚', sub: 'Eggs are always fully cooked' },
    { id: 'veg', label: 'Veg', emoji: '🥦', sub: 'Paneer, dal & wholesome grains' },
  ];
  const SECTION_IDS = SECTIONS.map((s) => s.id);
  /** Cats get their own weekly menu (menu.cats.days[day][section]) with no veg section: cats are meat-eaters. */
  const CAT_SECTIONS = [
    { id: 'nonveg', label: 'Non-veg', emoji: '🍗', sub: 'Chicken, mutton & fish, with very little grain' },
    { id: 'egg', label: 'Egg meal', emoji: '🥚', sub: 'Eggs are always fully cooked' },
  ];
  const CAT_SECTION_IDS = CAT_SECTIONS.map((s) => s.id);
  const CAT_MENU_INFO = 'Cats are meat-eaters, so we do not offer veg bowls for cats. Their bowls have more protein and very little grain.';
  const MENU_SPECIES = ['dog', 'cat'];
  const sectionsFor = (species) => (species === 'cat' ? CAT_SECTIONS : SECTIONS);
  const dietLabel = (diet) => (SECTIONS.find((s) => s.id === diet) || SECTIONS[0]).label;
  const DELIVERY_SLOTS = ['Morning · 8–10 AM', 'Lunch · 12–2 PM', 'Evening · 6–8 PM'];
  const AREAS = [
    { name: 'Malviya Nagar', km: 2.1 }, { name: 'C-Scheme', km: 4.6 }, { name: 'Vaishali Nagar', km: 7.8 },
    { name: 'Mansarovar', km: 6.2 }, { name: 'Raja Park', km: 3.4 }, { name: 'Jagatpura', km: 5.5 }, { name: 'Bani Park', km: 6.9 },
  ];
  const PORTIONS = [
    { id: '250 g', label: '250 g bowl', hint: 'Cats & pets under 10 kg' },
    { id: '500 g', label: '500 g bowl', hint: 'Pets 10 kg and above' },
  ];
  const CUSTOMIZATIONS = ['Mashed / smooth texture', 'Chunky pieces', 'Boneless only', 'Extra protein', 'Less carbs', 'Grain-free', 'Less ghee / oil', 'Serve lukewarm'];
  const ALLERGENS = ['Chicken', 'Fish', 'Dairy', 'Egg', 'Wheat', 'Mutton', 'Rice', 'Peas'];
  const STATUS = {
    placed: { label: 'Order placed', short: 'New', tone: 'b-info', icon: '🧾', cust: 'Waiting for the kitchen to confirm' },
    cooking: { label: 'Cooking fresh', short: 'Cooking', tone: 'b-mustard', icon: '🧑‍🍳', cust: 'Our chefs are cooking your bowl right now' },
    ready: { label: 'Packed & ready', short: 'Ready', tone: 'b-sage', icon: '📦', cust: 'Sealed fresh and waiting for pickup' },
    out: { label: 'Out for delivery', short: 'On the way', tone: 'b-sage', icon: '🛵', cust: 'Your delivery partner is on the way' },
    delivered: { label: 'Delivered', short: 'Delivered', tone: 'b-line', icon: '✅', cust: 'Delivered. Happy tail wags!' },
    cancelled: { label: 'Cancelled', short: 'Cancelled', tone: 'b-danger', icon: '✕', cust: 'This order was cancelled' },
  };
  const FLOW = ['placed', 'cooking', 'ready', 'out', 'delivered'];

  // ---------- dates & ISO weeks ----------
  function startOfDay(d) { const x = new Date(d); x.setHours(0, 0, 0, 0); return x; }
  function mondayOf(d) { const x = startOfDay(d); x.setDate(x.getDate() - ((x.getDay() + 6) % 7)); return x; }
  function weekKey(d = new Date()) {
    const t = startOfDay(d); t.setDate(t.getDate() + 3 - ((t.getDay() + 6) % 7));
    const y = t.getFullYear(); const jan4 = new Date(y, 0, 4);
    const wk = 1 + Math.round(((t - jan4) / 864e5 - 3 + ((jan4.getDay() + 6) % 7)) / 7);
    return `${y}-W${String(wk).padStart(2, '0')}`;
  }
  const isWeekKey = (k) => typeof k === 'string' && /^\d{4}-W\d{2}$/.test(k);
  function weekStart(key) { const [y, w] = key.split('-W').map(Number); const mon = mondayOf(new Date(y, 0, 4)); mon.setDate(mon.getDate() + (w - 1) * 7); return mon; }
  function addWeeks(key, n) { const d = weekStart(key); d.setDate(d.getDate() + 7 * n); return weekKey(d); }
  function dateOf(key, day) { const d = weekStart(key); d.setDate(d.getDate() + DAYS.indexOf(day)); return d; }
  function todayDay() { return DAYS[(new Date().getDay() + 6) % 7]; }
  function weekLabel(key) {
    const s = weekStart(key), e = new Date(s); e.setDate(e.getDate() + 6);
    const f = (d) => d.toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
    return `${f(s)} – ${f(e)}`;
  }

  function uid(p) { return p + Date.now().toString(36).slice(-5) + Math.random().toString(36).slice(2, 6); }
  function referralCode(name) {
    const base = String(name || 'PAW').replace(/[^a-z]/gi, '').toUpperCase().slice(0, 5) || 'PAW';
    return base + Math.random().toString(36).slice(2, 5).toUpperCase().replace(/[^A-Z0-9]/g, 'X');
  }
  function emptyCatDays() { const days = {}; DAYS.forEach((d) => { days[d] = { nonveg: null, egg: null }; }); return days; }
  function emptyMenu() { const days = {}; DAYS.forEach((d) => { days[d] = { nonveg: null, egg: null, veg: null }; }); return { status: 'draft', publishedAt: null, days, note: '', cats: { days: emptyCatDays(), note: '' } }; }
  /** The day → section → recipe id grid for one species ('dog' = the main menu, 'cat' = menu.cats). */
  function menuDays(menu, species) { if (!menu) return null; return species === 'cat' ? (menu.cats && menu.cats.days) || null : menu.days; }
  function menuNote(menu, species) { if (!menu) return ''; return species === 'cat' ? (menu.cats && menu.cats.note) || '' : menu.note || ''; }
  const onSpeciesMenu = (menu, species, day, recipeId) => { const days = menuDays(menu, species); return !!days && !!days[day] && sectionsFor(species).some((s) => days[day][s.id] === recipeId); };
  const onMenu = (menu, day, recipeId) => MENU_SPECIES.some((sp) => onSpeciesMenu(menu, sp, day, recipeId));

  // ---------- pricing ----------
  /** price = 250 g bowl (or one pack), price500 = 500 g bowl. Dishes without a 500 g price yet fall back to 1.45×. */
  function portionPrice(recipe, portion) { return portion === '500 g' ? recipe.price500 || Math.round(recipe.price * 1.45) : recipe.price; }
  /** Plans are priced by section and bowl size (plan.prices[diet][portion]); older plans have one flat price. */
  function planPrice(plan, diet, portion) { return plan.prices ? plan.prices[diet][portion] : plan.price; }
  const planFrom = (plan) => (plan.prices ? Math.min(...SECTION_IDS.flatMap((d) => PORTIONS.map((p) => plan.prices[d][p.id]))) : plan.price);
  const isMeal = (state, i) => (i.course ? i.course === 'meal' : ((state.recipes || []).find((r) => r.id === i.recipeId) || {}).course === 'meal');
  /** Bill for a cart. opts.freeMeal → one meal bowl free (the priciest one, up to settings.freeMealCap). */
  function quote(state, items, couponCode, opts = {}) {
    const s = state.settings || {}; const subtotal = items.reduce((a, i) => a + i.price * i.qty, 0);
    const delivery = subtotal >= s.freeAbove || subtotal === 0 ? 0 : s.deliveryFee;
    const packing = subtotal ? s.packing : 0;
    let freeMeal = 0;
    if (opts.freeMeal) { const meals = items.filter((i) => isMeal(state, i)); if (meals.length) freeMeal = Math.min(Math.max(...meals.map((i) => i.price)), s.freeMealCap || 300); }
    let discount = 0; let couponError = null; let coupon = null;
    if (couponCode) {
      coupon = (state.coupons || []).find((c) => c.code === String(couponCode).toUpperCase() && c.active);
      if (!coupon) couponError = 'Invalid or expired code';
      else if (subtotal < coupon.min) { couponError = `Add ₹${coupon.min - subtotal} more to use ${coupon.code}`; coupon = null; }
      else if (coupon.type === 'pct') discount = Math.min(Math.round(((subtotal - freeMeal) * coupon.value) / 100), coupon.max);
      else if (coupon.type === 'flat') discount = Math.min(coupon.value, subtotal - freeMeal);
      else if (coupon.type === 'delivery') discount = delivery;
    }
    const taxable = Math.max(0, subtotal - freeMeal - (coupon && coupon.type !== 'delivery' ? discount : 0));
    const taxes = Math.round((taxable * (s.gstPct || 0)) / 100);
    const total = Math.max(0, subtotal + delivery + packing + taxes - discount - freeMeal);
    return { subtotal, delivery, packing, taxes, discount, freeMeal, total, coupon: coupon ? coupon.code : null, couponError };
  }
  function status(o) { return STATUS[o.status] || STATUS.placed; }

  // ---------- allergies: free text → menu ingredients ----------
  /** Cooking words dropped from a menu ingredient ("Scrambled eggs" → "eggs"). */
  const ING_DROP = ['scrambled', 'rolled', 'slow', 'cooked', 'simmered', 'ocean', 'wild', 'white', 'brown', 'fresh', 'boiled'];
  /** Words kept inside a phrase ("sweet potato", "coconut oil") but too vague to match on their own. */
  const ING_NOT_ALONE = ['sweet', 'green', 'oil', 'broth', 'flour', 'free', 'honey', 'nutritional', 'calcium', 'and', 'with'];
  const stemWord = (w) => (w.length > 4 && w.endsWith('oes') ? w.slice(0, -2) : w.length > 4 && w.endsWith('ies') ? w.slice(0, -3) + 'y' : w.length > 3 && w.endsWith('s') && !w.endsWith('ss') ? w.slice(0, -1) : w);
  /** Lower-case, singular words of a text: "Scrambled Eggs, rice" → ['scrambled', 'egg', 'rice']. */
  function ingWords(s) { return String(s || '').toLowerCase().split(/[^a-z0-9]+/).filter(Boolean).map(stemWord); }
  const hasSeq = (hay, seq) => { if (!seq.length) return false; for (let i = 0; i + seq.length <= hay.length; i++) if (seq.every((w, j) => hay[i + j] === w)) return true; return false; };
  /** True when `term` appears in `text` as whole words (plurals ignored): mentions('Chickpeas', 'Peas') is false. */
  function mentions(text, term) { return hasSeq(ingWords(text), ingWords(term)); }
  /** Category allergens (kept for pets saved before free-text allergies) and the menu words they cover. */
  const ALLERGEN_RX = { Chicken: /chicken/i, Fish: /fish|tuna|salmon|sardine|rohu/i, Dairy: /paneer|curd|ghee|milk|lactose/i, Egg: /egg/i, Wheat: /wheat/i, Mutton: /mutton/i, Rice: /rice/i, Peas: /\bpeas?\b/i };
  /** Does a dish contain this saved allergy? */
  function dishHasAllergen(recipe, allergy) {
    const text = (recipe.ingredients || '') + ' ' + (recipe.name || '');
    return ALLERGEN_RX[allergy] ? ALLERGEN_RX[allergy].test(text) : mentions(text, allergy);
  }
  /**
   * Picks out of the owner's allergy text the ingredients that our recipes use, spelled as on the menu.
   * "He gets itchy after chicken and sweet potato, maybe paneer" → ['Chicken', 'Sweet potato', 'Paneer'].
   * A category word the app already knows (dairy, fish…) is kept as that category when a recipe contains it.
   */
  function allergensFrom(text, recipes) {
    const said = ingWords(text); if (!said.length) return [];
    const phrases = []; const singles = new Map(); // stem → word as written on the menu
    (recipes || []).forEach((r) => String(r.ingredients || '').split(',').forEach((ing) => {
      const raw = ing.toLowerCase().split(/[^a-z0-9]+/).filter((w) => w && !ING_DROP.includes(w));
      if (!raw.length) return;
      if (raw.length > 1) phrases.push(raw);
      raw.forEach((w) => { const s = stemWord(w); if (s.length >= 3 && !/^\d+$/.test(s) && !ING_NOT_ALONE.includes(s) && !singles.has(s)) singles.set(s, w); });
    }));
    const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);
    const out = []; const covered = new Set();
    const add = (label, stems) => { if (!out.some((x) => x.toLowerCase() === label.toLowerCase())) out.push(label); stems.forEach((s) => covered.add(s)); };
    phrases.sort((a, b) => b.length - a.length).forEach((p) => { const st = p.map(stemWord); if (hasSeq(said, st)) add(cap(p.join(' ')), st); });
    said.forEach((s) => { if (singles.has(s) && !covered.has(s)) add(cap(singles.get(s)), [s]); });
    const rest = said.filter((w) => !covered.has(w)).join(' '); // e.g. "milk" → Dairy
    ALLERGENS.forEach((a) => { const s = stemWord(a.toLowerCase()); if ((rest.split(' ').includes(s) || ALLERGEN_RX[a].test(rest)) && (recipes || []).some((r) => dishHasAllergen(r, a))) add(a, [s]); });
    return out;
  }

  return { DAYS, DAY_NAMES, SECTIONS, SECTION_IDS, CAT_SECTIONS, CAT_SECTION_IDS, CAT_MENU_INFO, MENU_SPECIES, sectionsFor, emptyCatDays, menuDays, menuNote, onSpeciesMenu, dietLabel, DELIVERY_SLOTS, AREAS, PORTIONS, CUSTOMIZATIONS, ALLERGENS, STATUS, FLOW,
    startOfDay, weekKey, isWeekKey, weekStart, addWeeks, dateOf, todayDay, weekLabel, uid, referralCode, emptyMenu, onMenu, portionPrice, planPrice, planFrom, quote, status,
    ALLERGEN_RX, mentions, dishHasAllergen, allergensFrom };
});
