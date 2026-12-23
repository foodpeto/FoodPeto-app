// Every state change goes through one of these actions. The server checks the caller's role,
// validates input and recomputes prices — clients are never trusted with totals.
const L = require('../web/shared/logic');
const P = require('./passwords');

const fail = (msg, status = 400) => { const e = new Error(msg); e.status = status; throw e; };
const str = (v, max = 200) => (typeof v === 'string' ? v.trim().slice(0, max) : '');
const num = (v, min, max, def = 0) => { const n = Number(v); return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : def; };
const strList = (v, maxItems = 12, maxLen = 60) => (Array.isArray(v) ? v.map((x) => str(x, maxLen)).filter(Boolean).slice(0, maxItems) : []);
const ACTIVE = ['placed', 'cooking', 'ready', 'out'];
const VET_SPECIALTIES = ['Dogs', 'Cats', 'Nutrition', 'Vaccination', 'Skin & allergy', 'Surgery', 'Dental', 'Emergency 24×7'];
const VET_MODES = ['clinic', 'home', 'video'];
// Groomer, trainer and kitchen-vendor partners share one shape: name, years of experience, contact,
// address, `specialties` (services offered), `modes` (where the service happens), fee and contract terms.
// Groomers and trainers are shown to customers and take booking requests; kitchen and accessories vendors are internal only.
const SERVICE_KINDS = {
  groomer: { coll: 'groomers', label: 'Groomer', public: true,
    specialties: ['Dogs', 'Cats', 'Bath & blow-dry', 'Haircut & styling', 'Nail trimming', 'Ear cleaning', 'Tick & flea treatment', 'De-shedding', 'Teeth cleaning', 'Paw & pad care'],
    modes: ['spa', 'home', 'van'] },
  trainer: { coll: 'trainers', label: 'Trainer', public: true,
    specialties: ['Dogs', 'Cats', 'Puppy training', 'Basic obedience', 'Leash training', 'Behaviour correction', 'Agility', 'Socialisation', 'Guard & protection', 'Tricks'],
    modes: ['center', 'home', 'online'] },
  kitchen: { coll: 'kitchens', label: 'Kitchen vendor', public: false,
    specialties: ['Non-veg meals', 'Veg meals', 'Egg meals', 'Dog food', 'Cat food', 'Treats & snacks', 'Bulk prep'],
    modes: ['pickup', 'delivery'] },
  accessory: { coll: 'accessories', label: 'Accessories vendor', nameLabel: 'Seller', public: false, shop: true,
    specialties: ['Toys', 'Grooming kits', 'Customized nameplates', 'Pet beds', 'Collars & leashes', 'Harnesses', 'Bowls & feeders', 'Clothing & costumes',
      'Carriers & crates', 'Chews & bones', 'Cat scratchers', 'Litter & litter boxes', 'Shampoo & care', 'Training aids'],
    modes: ['pickup', 'delivery', 'ship'] },
};
const kindOf = (k) => SERVICE_KINDS[k] || fail('Unknown partner type');
/** Everything an accessories seller stocks: the ticked items plus the comma-separated "Other items". */
const shopItems = (v) => [...(v.specialties || []), ...String(v.otherItems || '').split(',').map((x) => x.trim()).filter(Boolean)];

// Pet helpline: customers report a missing pet; customers and riders report sightings. Reports are public
// (minus the owner's phone) for 14 days or until found. "Nearby" riders = approved riders whose area matches (or who have no area set).
const LOST_SPECIES = ['dog', 'cat', 'other'];
const LOST_OPEN_DAYS = 14;
const PHOTO_RX = /^[a-f0-9]{24}\.(jpg|png)$/;
const photoOf = (v) => { const s = str(v, 40); return !s ? '' : PHOTO_RX.test(s) ? s : fail('That photo didn\'t upload — try adding it again'); };
const isLiveLost = (p, now = Date.now()) => p.status === 'open' && !p.hidden && now - p.createdAt < LOST_OPEN_DAYS * 864e5;
const ridersOnDutyIn = (st, area) => st.riders.filter((r) => (r.status || 'approved') === 'approved' && r.online && (!r.area || r.area === area)); // no area set = covers all areas

const findOrder = (st, id) => st.orders.find((o) => o.id === id) || fail('Order not found', 404);
const me = (st, ctx) => st.customers.find((c) => c.id === ctx.sub) || fail('Please complete sign-up first', 403);
const meRider = (st, ctx) => {
  const r = st.riders.find((x) => x.id === ctx.sub) || fail('Partner account not found', 403);
  if ((r.status || 'approved') !== 'approved') fail(r.status === 'pending' ? 'Your application is still under review' : 'Your partner account is not active — contact FoodPeto', 403);
  return r;
};
const phoneOf = (v) => { const p = String(v || '').replace(/\D/g, '').replace(/^91(?=\d{10}$)/, ''); return /^[6-9]\d{9}$/.test(p) ? p : fail('Enter a valid 10-digit mobile number'); };
function credentials(st, role, p) {
  const email = P.normEmail(p.email); if (!P.emailOk(email)) fail('Enter a valid email address');
  const prob = P.passwordProblem(p.password); if (prob) fail(prob);
  if (P.findAccount(st, role, email)) fail('An account with this email already exists — try logging in', 409);
  return email;
}

/** Public sign-up for pet parents. Creates the customer profile and their login together. */
function signupCustomer(st, p = {}) {
  const email = credentials(st, 'customer', p);
  const name = str(p.name, 60) || fail('Name is required');
  const phone = phoneOf(p.phone);
  if (st.customers.some((c) => c.phone === phone)) fail('This mobile number is already registered — try logging in', 409);
  let referredBy = null; const code = str(p.ref, 20).toUpperCase();
  if (code) { const ref = st.customers.find((c) => c.referralCode === code); if (!ref) fail('That referral code is not valid'); referredBy = ref.id; }
  let referralCode; do { referralCode = L.referralCode(name); } while (st.customers.some((c) => c.referralCode === referralCode));
  const c = { id: L.uid('c'), name, phone, email, joined: Date.now(), addresses: [cleanAddress({ label: 'Home', area: p.area, line: p.line })], pets: [], referralCode, referredBy, referralQualified: null, rewards: { earned: 0, used: 0 } };
  st.customers.push(c); P.createAccount(st, { role: 'customer', email, sub: c.id, password: p.password });
  return c.id;
}
/** Public "apply to join" for delivery partners. They can log in but stay pending until approved. */
function applyRider(st, p = {}) {
  const email = credentials(st, 'rider', p);
  const name = str(p.name, 60) || fail('Name is required');
  const phone = phoneOf(p.phone);
  if (st.riders.some((r) => r.phone === phone)) fail('A partner with this mobile number already exists', 409);
  const vehicle = str(p.vehicle, 80) || fail('Tell us your vehicle (e.g. Honda Activa · RJ14 AB 1234)');
  const licence = str(p.licence, 30) || fail('Driving licence number is required');
  const area = L.AREAS.some((a) => a.name === p.area) ? p.area : L.AREAS[0].name;
  const r = { id: L.uid('d'), name, phone, email, vehicle, licence, area, rating: 5, online: false, status: 'pending', appliedAt: Date.now(), joined: new Date().toISOString().slice(0, 7) };
  st.riders.push(r); P.createAccount(st, { role: 'rider', email, sub: r.id, password: p.password });
  return r.id;
}
const recipe = (st, id) => st.recipes.find((r) => r.id === id);
const rewards = (c) => (c.rewards = c.rewards || { earned: 0, used: 0 });

function makeOrder(st, { customer, address, items, petId, slot, payment, coupon, freeMeal, instructions, forDate }) {
  const q = L.quote(st, items, coupon, { freeMeal });
  const pet = customer.pets.find((p) => p.id === petId) || customer.pets[0] || {};
  const km = address.km || 4; const now = Date.now();
  return {
    id: 'FP' + st.meta.seq++, customerId: customer.id, customerName: customer.name, phone: customer.phone,
    petId: pet.id, petName: pet.name, petSpecies: pet.species, petAllergies: pet.allergies || [],
    address: { label: address.label, line: address.line, area: address.area, km },
    items, slot, payment, instructions: instructions || {}, ...q, freeMealUsed: q.freeMeal > 0,
    status: 'placed', otp: String(1000 + Math.floor(Math.random() * 9000)), otpTries: 0,
    riderId: null, declinedBy: [], arrivedAt: null, riderPay: Math.round(30 + km * 8), tip: 0,
    forDate: forDate || now, createdAt: now, timeline: [{ s: 'placed', at: now }], rating: null,
  };
}

// Referral: a friend counts once their first order is delivered. Every N friends → 1 free meal.
function qualifyReferral(st, o) {
  const c = st.customers.find((x) => x.id === o.customerId); if (!c || !c.referredBy || c.referralQualified) return;
  c.referralQualified = Date.now();
  const ref = st.customers.find((x) => x.id === c.referredBy); if (!ref) return;
  const n = st.customers.filter((x) => x.referredBy === ref.id && x.referralQualified).length;
  const r = rewards(ref); r.earned = Math.max(r.earned, Math.floor(n / (st.settings.referralsPerReward || 5)));
}
function setStatus(st, o, s) {
  o.status = s; o.timeline.push({ s, at: Date.now() });
  if (s === 'delivered') qualifyReferral(st, o);
  if (s === 'cancelled' && o.freeMealUsed) { const c = st.customers.find((x) => x.id === o.customerId); if (c) rewards(c).used = Math.max(0, rewards(c).used - 1); o.freeMealUsed = false; }
}
function cleanPet(p, st) {
  const species = p.species === 'cat' ? 'cat' : 'dog';
  if (p.ageY == null && p.ageM == null) fail('Pet age is required');
  const allergyText = str(p.allergyText, 300);
  return { id: str(p.id, 40) || L.uid('p'), name: str(p.name, 40) || fail('Pet name is required'), breed: str(p.breed, 60) || fail('Breed is required'), species,
    ageY: num(p.ageY, 0, 30), ageM: num(p.ageM, 0, 11), weight: num(p.weight, 0.5, 100, species === 'cat' ? 4 : 15),
    // Free-text allergies: keep the owner's words, and match dishes on the menu ingredients found in them.
    allergyText, allergies: allergyText ? L.allergensFrom(allergyText, st.recipes) : strList(p.allergies), diet: ['veg', 'nonveg', 'custom'].includes(p.diet) ? p.diet : 'nonveg' };
}
function cleanAddress(a) {
  const area = L.AREAS.find((x) => x.name === a.area) || fail('We don\'t deliver to that area yet');
  const line = str(a.line, 160) || fail('Street address is required');
  return { id: str(a.id, 40) || L.uid('a'), label: str(a.label, 30) || 'Other', line: line.includes(area.name) ? line : `${line}, ${area.name}`, area: area.name, km: area.km };
}
function isOnMenu(st, week, day, recipeId) {
  const m = st.menus[week]; if (!m || m.status !== 'published') return false;
  return L.onMenu(m, day, recipeId);
}

const customer = {
  updateProfile(st, ctx, p = {}) {
    const c = me(st, ctx);
    if (p.name !== undefined) c.name = str(p.name, 60) || c.name;
    if (p.phone !== undefined) { const ph = phoneOf(p.phone); if (st.customers.some((x) => x.id !== c.id && x.phone === ph)) fail('That number is used by another account'); c.phone = ph; }
    if (p.pets !== undefined) { const pets = (Array.isArray(p.pets) ? p.pets : []).slice(0, 10).map((x) => cleanPet(x, st)); if (!pets.length) fail('Keep at least one pet on your profile'); c.pets = pets; }
    if (p.addresses !== undefined) { const a = (Array.isArray(p.addresses) ? p.addresses : []).slice(0, 10).map(cleanAddress); if (!a.length) fail('Keep at least one address'); c.addresses = a; }
    return { ok: true };
  },
  placeOrder(st, ctx, p = {}) {
    const c = me(st, ctx);
    const address = c.addresses.find((a) => a.id === p.addressId) || fail('Choose a delivery address');
    const pet = c.pets.find((x) => x.id === p.petId) || fail('Choose which pet this is for');
    if (!L.isWeekKey(p.week) || !L.DAYS.includes(p.day)) fail('Invalid delivery day');
    const date = L.dateOf(p.week, p.day); const today = L.startOfDay(new Date());
    if (date < today) fail('That day has already passed — pick today or a later day');
    if (+date === +today && !st.settings.kitchenOpen) fail('The kitchen is closed for today — pick an upcoming day');
    if (!L.DELIVERY_SLOTS.includes(p.slot)) fail('Choose a delivery slot');
    if (!['UPI', 'Card', 'Cash on delivery'].includes(p.payment)) fail('Choose a payment method');
    if (!Array.isArray(p.items) || !p.items.length || p.items.length > 30) fail('Your cart is empty');
    const items = p.items.map((i) => {
      const r = recipe(st, i.recipeId) || fail('A dish in your cart no longer exists');
      if (!r.available) fail(`${r.name} is sold out`);
      if (!r.species.includes(pet.species)) fail(`${r.name} is made for ${r.species.join(' & ')}s — not suitable for ${pet.name}`);
      if (pet.diet === 'veg' && r.diet !== 'veg') fail(`${r.name} isn't veg — ${pet.name}'s profile is set to veg`);
      if (r.course === 'meal' && !isOnMenu(st, p.week, p.day, r.id)) fail(`${r.name} isn't on ${L.DAY_NAMES[p.day]}'s menu`);
      const portion = r.course === 'meal' ? (L.PORTIONS.some((x) => x.id === i.portion) ? i.portion : fail(`Bowls now come in 250 g and 500 g — add ${r.name} again, or update the app`)) : 'Pack';
      const slot = r.course === 'meal' ? r.diet : 'anytime'; // menu section
      return { recipeId: r.id, name: r.name, diet: r.diet, course: r.course, price: r.course === 'meal' ? L.portionPrice(r, portion) : r.price, qty: Math.round(num(i.qty, 1, 20, 1)), portion, slot, day: p.day };
    });
    if (p.coupon) { const q = L.quote(st, items, p.coupon); if (q.couponError) fail(q.couponError); }
    const r = rewards(c); const freeMeal = !!p.useFreeMeal;
    if (freeMeal && r.earned - r.used <= 0) fail('You have no free meals left');
    if (freeMeal && !items.some((i) => i.course === 'meal')) fail('Add a meal bowl to use your free meal');
    const ins = p.instructions || {};
    const instructions = { comment: str(ins.comment, 500), customization: strList(ins.customization).filter((x) => L.CUSTOMIZATIONS.includes(x)), customText: str(ins.customText, 300), request: str(ins.request, 500), allergies: strList(ins.allergies), allergyText: str(ins.allergyText, 300) };
    const o = makeOrder(st, { customer: c, address, items, petId: pet.id, slot: p.slot, payment: p.payment, coupon: p.coupon || null, freeMeal, instructions, forDate: +date });
    if (o.freeMealUsed) r.used += 1;
    st.orders.push(o); return { id: o.id, total: o.total, slot: o.slot };
  },
  cancelOrder(st, ctx, id) { const o = findOrder(st, id); if (o.customerId !== ctx.sub) fail('Not your order', 403); if (o.status !== 'placed') fail('The kitchen has started cooking — contact support to cancel'); setStatus(st, o, 'cancelled'); return { ok: true }; },
  rateOrder(st, ctx, id, stars, text) { const o = findOrder(st, id); if (o.customerId !== ctx.sub) fail('Not your order', 403); if (o.status !== 'delivered') fail('You can rate after delivery'); o.rating = Math.round(num(stars, 1, 5, 5)); o.review = str(text, 500); return { ok: true }; },
  subscribePlan(st, ctx, p = {}) {
    const c = me(st, ctx); const plan = st.plans.find((x) => x.id === p.planId && x.active) || fail('Plan not available');
    const pet = c.pets.find((x) => x.id === p.petId) || fail('Choose a pet');
    if (!L.DELIVERY_SLOTS.includes(p.slot)) fail('Choose a delivery time');
    if (!L.SECTION_IDS.includes(p.diet)) fail('Choose non-veg, egg or veg bowls');
    if (pet.diet === 'veg' && p.diet !== 'veg') fail(`${pet.name}'s profile is set to veg — choose veg bowls`);
    if (plan.prices && !L.PORTIONS.some((x) => x.id === p.portion)) fail('Choose a bowl size — update the app if you don\'t see the option');
    const portion = plan.prices ? p.portion : null;
    const s = { id: 'S' + (1000 + st.subscriptions.length + 1), customerId: c.id, planId: plan.id, petId: pet.id, diet: p.diet, portion, price: L.planPrice(plan, p.diet, portion), slot: p.slot, start: Date.now(), status: 'active' };
    st.subscriptions.push(s); return { id: s.id };
  },
  requestVet(st, ctx, p = {}) {
    const c = me(st, ctx);
    const vet = st.vets.find((v) => v.id === p.vetId && v.status === 'active' && v.visible) || fail('This vet is not available right now');
    const pet = c.pets.find((x) => x.id === p.petId) || fail('Choose which pet needs the consultation');
    const mode = VET_MODES.includes(p.mode) && vet.modes.includes(p.mode) ? p.mode : vet.modes[0];
    if (st.vetRequests.filter((r) => r.customerId === c.id && r.status === 'new').length >= 3) fail('You already have open requests — the clinic will contact you soon');
    const r = { id: L.uid('vr'), customerId: c.id, customerName: c.name, phone: c.phone, email: c.email, petId: pet.id, petName: pet.name, petSpecies: pet.species, petBreed: pet.breed,
      vetId: vet.id, vetName: vet.name, clinic: vet.clinic, mode, preferred: str(p.preferred, 60), message: str(p.message, 500) || fail('Tell the vet briefly what the visit is about'), status: 'new', createdAt: Date.now() };
    st.vetRequests.push(r); return { id: r.id };
  },
  /** Booking request to a groomer or trainer partner, or a buy request to an accessories seller. */
  requestService(st, ctx, p = {}) {
    const c = me(st, ctx);
    const K = kindOf(p.kind); if (!K.public && !K.shop) fail('Unknown partner type');
    const who = K.shop ? 'FoodPeto team' : K.label.toLowerCase();
    const sp = st[K.coll].find((v) => v.id === p.partnerId && v.status === 'active' && v.visible) || fail(`This ${who} is not available right now`);
    const pet = c.pets.find((x) => x.id === p.petId) || fail('Choose which pet this is for');
    const mode = K.shop ? '' : K.modes.includes(p.mode) && sp.modes.includes(p.mode) ? p.mode : sp.modes[0];
    if (st.serviceRequests.filter((r) => r.customerId === c.id && r.kind === p.kind && r.status === 'new').length >= (K.shop ? 5 : 3)) fail(`You already have open requests — the ${who} will contact you soon`);
    const item = K.shop && (shopItems(sp).find((x) => x === str(p.item, 60)) || fail('Choose an item this seller stocks'));
    const extra = !K.shop ? {} : { item, qty: Math.round(num(p.qty, 1, 50, 1)), price: (sp.prices && sp.prices[item]) || sp.fee || 0 }; // unit price when requested
    const message = str(p.message, 500); if (!message && !K.shop) fail(`Tell the ${who} briefly what you need`);
    const r = { id: L.uid('sr'), kind: p.kind, customerId: c.id, customerName: c.name, phone: c.phone, email: c.email, petId: pet.id, petName: pet.name, petSpecies: pet.species, petBreed: pet.breed,
      partnerId: sp.id, partnerName: K.shop ? sp.shopName || sp.name : sp.name, mode, ...extra, preferred: str(p.preferred, 60), message, status: 'new', createdAt: Date.now() };
    st.serviceRequests.push(r); return { id: r.id };
  },
  setSubStatus(st, ctx, id, status) { const s = st.subscriptions.find((x) => x.id === id && x.customerId === ctx.sub) || fail('Subscription not found', 404); s.status = status === 'paused' ? 'paused' : 'active'; return { ok: true }; },
};

const helpline = {
  reportLostPet(st, ctx, p = {}) {
    const c = me(st, ctx);
    if (st.lostPets.filter((x) => x.customerId === c.id && isLiveLost(x)).length >= 3) fail('You already have 3 open reports — mark one as found, or call the helpline');
    const area = (L.AREAS.find((a) => a.name === p.area) || fail('Choose the area where your pet was last seen')).name;
    const r = { id: L.uid('lp'), customerId: c.id, ownerName: c.name, phone: phoneOf(p.phone),
      petName: str(p.petName, 40) || fail('Enter your pet\'s name'), species: LOST_SPECIES.includes(p.species) ? p.species : fail('Choose dog, cat or other'),
      description: str(p.description, 300), lastSeen: str(p.lastSeen, 160) || fail('Tell us where your pet was last seen'), area,
      lastSeenAt: Date.now() - Math.round(num(p.hoursAgo, 0, 72)) * 3600e3, photo: photoOf(p.photo), status: 'open', hidden: false, sightings: 0, createdAt: Date.now() };
    r.alertedRiders = ridersOnDutyIn(st, area).length; // riders on duty there right now; others in the area see it when they open the app
    st.lostPets.push(r); return { id: r.id, alerted: r.alertedRiders, area };
  },
  /** Owner marks their own report as found (or withdraws it). */
  closeLostPet(st, ctx, id, status) {
    const r = st.lostPets.find((x) => x.id === id && x.customerId === ctx.sub) || fail('Report not found', 404);
    r.status = status === 'found' ? 'found' : 'closed'; r.closedAt = Date.now(); return { ok: true };
  },
  reportSighting(st, ctx, p = {}) {
    const who = ctx.role === 'rider' ? meRider(st, ctx) : me(st, ctx);
    const lp = p.lostPetId ? st.lostPets.find((x) => x.id === p.lostPetId && isLiveLost(x)) || fail('This pet is no longer listed as missing') : null;
    if (lp && lp.customerId === ctx.sub) fail('This is your own report — mark it as found instead');
    if (st.petSightings.filter((s) => s.reporterId === ctx.sub && Date.now() - s.createdAt < 864e5).length >= 10) fail('You\'ve sent a lot of sightings today — please call the helpline');
    const s = { id: L.uid('ps'), lostPetId: lp ? lp.id : null, petName: lp ? lp.petName : '', reporterRole: ctx.role, reporterId: who.id, reporterName: who.name, phone: who.phone,
      location: str(p.location, 200) || fail('Tell us where you saw the pet'), area: L.AREAS.some((a) => a.name === p.area) ? p.area : '',
      note: str(p.note, 300), photo: photoOf(p.photo), status: 'new', createdAt: Date.now() };
    if (lp) lp.sightings = (lp.sightings || 0) + 1;
    st.petSightings.push(s); return { id: s.id };
  },
};

const rider = {
  setOnline(st, ctx, on) { const r = meRider(st, ctx); if (!on && st.orders.some((o) => o.riderId === r.id && ACTIVE.includes(o.status))) fail('Finish your current delivery first'); r.online = !!on; return { ok: true }; },
  acceptOrder(st, ctx, id) {
    const r = meRider(st, ctx); const o = findOrder(st, id);
    if (!r.online) fail('Go on duty to accept orders');
    if (st.orders.some((x) => x.riderId === r.id && ACTIVE.includes(x.status))) fail('Finish your current delivery first');
    if (o.riderId) fail('Sorry, this order was already taken');
    if (!['cooking', 'ready'].includes(o.status)) fail('This order is no longer available');
    o.riderId = r.id; o.acceptedAt = Date.now(); return { ok: true };
  },
  declineOrder(st, ctx, id) { const o = findOrder(st, id); o.declinedBy = [...new Set([...(o.declinedBy || []), ctx.sub])]; return { ok: true }; },
  markArrived(st, ctx, id) { const o = findOrder(st, id); if (o.riderId !== ctx.sub) fail('Not your order', 403); o.arrivedAt = o.arrivedAt || Date.now(); return { ok: true }; },
  pickUp(st, ctx, id) { const o = findOrder(st, id); if (o.riderId !== ctx.sub) fail('Not your order', 403); if (o.status !== 'ready') fail('The kitchen hasn\'t packed this order yet'); setStatus(st, o, 'out'); return { ok: true }; },
  deliver(st, ctx, id, code) {
    const o = findOrder(st, id); if (o.riderId !== ctx.sub) fail('Not your order', 403); if (o.status !== 'out') fail('Order is not out for delivery');
    if ((o.otpTries || 0) >= 8) fail('Too many wrong attempts — call FoodPeto support');
    if (String(code) !== o.otp) { o.otpTries = (o.otpTries || 0) + 1; fail('Wrong OTP. Ask the customer again.'); }
    setStatus(st, o, 'delivered'); return { ok: true, pay: o.riderPay + (o.tip || 0) };
  },
};

const SETTINGS_SCHEMA = { city: 'str', deliveryFee: 'num', freeAbove: 'num', packing: 'num', gstPct: 'num', phone: 'str', kitchen: 'str', cutoff: 'str', referralsPerReward: 'num', freeMealCap: 'num', kitchenOpen: 'bool' };
const admin = {
  advance(st, ctx, id) { const o = findOrder(st, id); const i = L.FLOW.indexOf(o.status); if (i < 0 || i > 1) fail('Only new or cooking orders can be advanced here'); setStatus(st, o, L.FLOW[i + 1]); return { status: o.status }; },
  setOrderStatus(st, ctx, id, s) { const o = findOrder(st, id); if (!L.STATUS[s]) fail('Unknown status'); setStatus(st, o, s); return { ok: true }; },
  assignRider(st, ctx, id, riderId) { const o = findOrder(st, id); if (o.status === 'out' || o.status === 'delivered') fail('Order already picked up'); if (riderId && !st.riders.some((r) => r.id === riderId && r.status !== 'deleted')) fail('Unknown partner'); o.riderId = riderId || null; return { ok: true }; },
  setRiderOnline(st, ctx, riderId, on) { const r = st.riders.find((x) => x.id === riderId) || fail('Unknown partner'); r.online = !!on; return { ok: true }; },
  addRider(st, ctx, p = {}) {
    const phone = phoneOf(p.phone);
    if (st.riders.some((r) => r.phone === phone)) fail('A partner with this number already exists');
    const email = P.normEmail(p.email); if (!P.emailOk(email)) fail('Enter a valid email address');
    const temp = P.tempPassword();
    const r = { id: L.uid('d'), name: str(p.name, 60) || fail('Name is required'), phone, email, vehicle: str(p.vehicle, 80) || 'Two-wheeler', licence: str(p.licence, 30), area: (L.AREAS.find((a) => a.name === p.area) || { name: '' }).name, rating: 5, online: false, status: 'approved', joined: new Date().toISOString().slice(0, 7) };
    P.createAccount(st, { role: 'rider', email, sub: r.id, password: temp, mustChange: true });
    st.riders.push(r); return { tempPassword: temp, email };
  },
  /** The area a partner usually rides in — they get lost-pet alerts for it. */
  setRiderArea(st, ctx, id, area) { const r = st.riders.find((x) => x.id === id) || fail('Unknown partner'); r.area = area ? (L.AREAS.find((a) => a.name === area) || fail('Unknown area')).name : ''; return { ok: true }; },
  setRiderStatus(st, ctx, id, status, reason) {
    const r = st.riders.find((x) => x.id === id) || fail('Unknown partner');
    if (!['approved', 'rejected', 'suspended'].includes(status)) fail('Unknown status');
    if (status !== 'approved' && st.orders.some((o) => o.riderId === id && ACTIVE.includes(o.status))) fail('This partner has an active delivery — reassign it first');
    r.status = status; r.statusReason = str(reason, 200); r.reviewedAt = Date.now(); r.reviewedBy = ctx.staffName || 'Admin';
    if (status !== 'approved') r.online = false;
    return { ok: true, _revoke: status === 'approved' ? null : { role: 'rider', sub: id, keepSessions: status === 'rejected' } };
  },
  resetUserPassword(st, ctx, role, sub) {
    if (!['customer', 'rider'].includes(role)) fail('Use the Staff page for staff passwords');
    const acc = P.accountOf(st, role, sub) || fail('This user has no login yet');
    const temp = P.tempPassword(); P.setPassword(acc, temp, { mustChange: true });
    return { tempPassword: temp, email: acc.email, _revoke: { role, sub } };
  },
  addStaff(st, ctx, p = {}) {
    const email = P.normEmail(p.email); if (!P.emailOk(email)) fail('Enter a valid email address');
    const role = ['owner', 'manager', 'kitchen'].includes(p.role) ? p.role : 'kitchen';
    const s = { id: L.uid('s'), name: str(p.name, 60) || fail('Name is required'), email, role, active: true, createdAt: Date.now(), createdBy: ctx.staffName };
    const temp = P.tempPassword(); P.createAccount(st, { role: 'admin', email, sub: s.id, password: temp, mustChange: true });
    st.staff.push(s); return { tempPassword: temp, email };
  },
  updateStaff(st, ctx, id, patch = {}) {
    const s = st.staff.find((x) => x.id === id) || fail('Unknown staff member');
    const next = { role: ['owner', 'manager', 'kitchen'].includes(patch.role) ? patch.role : s.role, active: patch.active === undefined ? s.active : !!patch.active };
    const ownersLeft = st.staff.filter((x) => x.active && x.role === 'owner' && !(x.id === id && (next.role !== 'owner' || !next.active))).length;
    if (!ownersLeft) fail('Keep at least one active owner');
    if (id === ctx.sub && !next.active) fail('You can\'t deactivate yourself');
    Object.assign(s, next); return { ok: true, _revoke: next.active ? null : { role: 'admin', sub: id } };
  },
  saveVet(st, ctx, v = {}) {
    const clean = {
      id: str(v.id, 40) || L.uid('v'), name: str(v.name, 80) || fail('Vet\'s name is required'), clinic: str(v.clinic, 100) || fail('Clinic name is required'),
      phone: phoneOf(v.phone), email: str(v.email, 120), area: str(v.area, 60), address: str(v.address, 200),
      specialties: strList(v.specialties, 10, 30).filter((s) => VET_SPECIALTIES.includes(s)), modes: strList(v.modes, 3, 20).filter((m) => VET_MODES.includes(m)),
      consultFee: Math.round(num(v.consultFee, 0, 100000)), discountPct: Math.round(num(v.discountPct, 0, 100)), commissionPct: Math.round(num(v.commissionPct, 0, 100)),
      partnerSince: str(v.partnerSince, 10), contractEnd: str(v.contractEnd, 10), hours: str(v.hours, 80), notes: str(v.notes, 500),
      status: v.status === 'paused' ? 'paused' : 'active', visible: v.visible !== false, updatedAt: Date.now(),
    };
    if (!clean.modes.length) clean.modes = ['clinic'];
    if (clean.email && !P.emailOk(P.normEmail(clean.email))) fail('Enter a valid email or leave it blank');
    const i = st.vets.findIndex((x) => x.id === clean.id);
    if (i >= 0) st.vets[i] = { ...st.vets[i], ...clean }; else st.vets.push({ ...clean, createdAt: Date.now() });
    return { id: clean.id };
  },
  deleteVet(st, ctx, id) {
    if (st.vetRequests.some((r) => r.vetId === id && r.status === 'new')) fail('This vet has open requests — close them or pause the vet instead');
    st.vets = st.vets.filter((v) => v.id !== id); return { ok: true };
  },
  setVetRequestStatus(st, ctx, id, status) {
    const r = st.vetRequests.find((x) => x.id === id) || fail('Request not found');
    if (!['new', 'contacted', 'booked', 'closed'].includes(status)) fail('Unknown status');
    r.status = status; r.updatedAt = Date.now(); r.updatedBy = ctx.staffName; return { ok: true };
  },
  /** Groomer / trainer / kitchen-vendor partner (kind picks the list). */
  savePartner(st, ctx, kind, v = {}) {
    const K = kindOf(kind);
    const clean = {
      id: str(v.id, 40) || L.uid(kind[0] + 'p'), kind, name: str(v.name, 80) || fail(`${K.nameLabel || (K.label === 'Kitchen vendor' ? 'Kitchen owner' : K.label)}'s name is required`),
      experienceYears: Math.round(num(v.experienceYears, 0, 80)), phone: phoneOf(v.phone), email: str(v.email, 120), area: str(v.area, 60), address: str(v.address, 200),
      specialties: strList(v.specialties, 20, 30).filter((s) => K.specialties.includes(s)), modes: strList(v.modes, 3, 20).filter((m) => K.modes.includes(m)),
      fee: Math.round(num(v.fee, 0, 100000)), discountPct: K.public ? Math.round(num(v.discountPct, 0, 100)) : 0, commissionPct: Math.round(num(v.commissionPct, 0, 100)),
      partnerSince: str(v.partnerSince, 10), contractEnd: str(v.contractEnd, 10), hours: str(v.hours, 80), notes: str(v.notes, 500),
      status: v.status === 'paused' ? 'paused' : 'active', visible: (K.public || !!K.shop) && v.visible !== false, updatedAt: Date.now(),
    };
    if (kind === 'kitchen') Object.assign(clean, { kitchenName: str(v.kitchenName, 100), fssai: str(v.fssai, 20), capacity: Math.round(num(v.capacity, 0, 100000)) });
    if (kind === 'accessory') {
      Object.assign(clean, { shopName: str(v.shopName, 100), gstin: str(v.gstin, 15).toUpperCase(), otherItems: str(v.otherItems, 300), minOrder: Math.round(num(v.minOrder, 0, 1000000)) });
      // one price per item sold; sellers saved before per-item prices fall back to their old average price
      const given = v.prices && typeof v.prices === 'object' ? v.prices : {};
      clean.prices = Object.fromEntries(shopItems(clean).map((it) => {
        const price = Math.round(num(given[it], 0, 1000000)) || Math.round(num(v.fee, 0, 1000000));
        return [it, price || fail(`Enter a price for ${it}`)];
      }));
      const all = Object.values(clean.prices); clean.fee = all.length ? Math.min(...all) : 0; // lowest price, for summaries
    }
    if (!clean.modes.length) clean.modes = [K.modes[0]];
    if (clean.email && !P.emailOk(P.normEmail(clean.email))) fail('Enter a valid email or leave it blank');
    const list = st[K.coll]; const i = list.findIndex((x) => x.id === clean.id);
    if (i >= 0) list[i] = { ...list[i], ...clean }; else list.push({ ...clean, createdAt: Date.now() });
    return { id: clean.id };
  },
  deletePartner(st, ctx, kind, id) {
    const K = kindOf(kind);
    if (st.serviceRequests.some((r) => r.kind === kind && r.partnerId === id && r.status === 'new')) fail('This partner has open requests — close them or pause the partner instead');
    st[K.coll] = st[K.coll].filter((v) => v.id !== id); return { ok: true };
  },
  setServiceRequestStatus(st, ctx, id, status) {
    const r = st.serviceRequests.find((x) => x.id === id) || fail('Request not found');
    if (!['new', 'contacted', 'booked', 'closed'].includes(status)) fail('Unknown status');
    r.status = status; r.updatedAt = Date.now(); r.updatedBy = ctx.staffName; return { ok: true };
  },
  removeStaff(st, ctx, id) {
    const s = st.staff.find((x) => x.id === id) || fail('Unknown staff member');
    if (id === ctx.sub) fail('You can\'t remove yourself');
    if (s.role === 'owner' && st.staff.filter((x) => x.active && x.role === 'owner').length < 2) fail('Keep at least one active owner');
    st.staff = st.staff.filter((x) => x.id !== id); st.accounts = st.accounts.filter((a) => !(a.role === 'admin' && a.sub === id));
    return { ok: true, _revoke: { role: 'admin', sub: id } };
  },
  resetStaffPassword(st, ctx, id) {
    const s = st.staff.find((x) => x.id === id) || fail('Unknown staff member');
    const acc = P.accountOf(st, 'admin', s.id) || fail('No login for this staff member');
    const temp = P.tempPassword(); P.setPassword(acc, temp, { mustChange: true });
    return { tempPassword: temp, email: acc.email, _revoke: { role: 'admin', sub: id } };
  },
  saveMenu(st, ctx, week, menu, publish) {
    if (!L.isWeekKey(week)) fail('Invalid week');
    const clean = L.emptyMenu(); const days = (menu && menu.days) || {};
    if (L.DAYS.some((d) => days[d] && (days[d].morning || days[d].evening))) fail('The menu now has Non-veg, Egg meal and Veg sections — update the app to edit it');
    L.DAYS.forEach((d) => L.SECTION_IDS.forEach((s) => { const r = days[d] && recipe(st, days[d][s]); clean.days[d][s] = r && r.course === 'meal' && r.diet === s ? r.id : null; }));
    const prev = st.menus[week];
    clean.note = str(menu && menu.note, 200);
    // Cat menu: non-veg and egg only, cat-safe recipes only. Apps that don't know about it yet send no `cats`: keep what's saved.
    if (menu && menu.cats && typeof menu.cats === 'object') {
      const catDays = menu.cats.days || {};
      L.DAYS.forEach((d) => L.CAT_SECTION_IDS.forEach((s) => { const r = catDays[d] && recipe(st, catDays[d][s]); clean.cats.days[d][s] = r && r.course === 'meal' && r.diet === s && (r.species || []).includes('cat') ? r.id : null; }));
      clean.cats.note = str(menu.cats.note, 200);
    } else if (prev && prev.cats) clean.cats = prev.cats;
    clean.status = publish === undefined ? (prev ? prev.status : 'draft') : publish ? 'published' : 'draft';
    clean.publishedAt = publish ? Date.now() : prev ? prev.publishedAt : null;
    st.menus[week] = clean; return { ok: true };
  },
  unpublishMenu(st, ctx, week) { const m = st.menus[week] || fail('No menu for that week', 404); m.status = 'draft'; return { ok: true }; },
  saveRecipe(st, ctx, r = {}) {
    const clean = { id: str(r.id, 40) || L.uid('x'), name: str(r.name, 80) || fail('Name is required'), ingredients: str(r.ingredients, 300) || fail('Ingredients are required'),
      diet: ['veg', 'nonveg', 'egg'].includes(r.diet) ? r.diet : 'nonveg', course: ['meal', 'treat', 'addon'].includes(r.course) ? r.course : 'meal',
      price: Math.round(num(r.price, 1, 10000, 100)), kcal: Math.round(num(r.kcal, 0, 5000)), species: strList(r.species, 2).filter((s) => ['dog', 'cat'].includes(s)),
      tags: strList(r.tags, 3, 30), art: Array.isArray(r.art) ? r.art.slice(0, 5).map((x) => str(x, 12)) : ['🍲', '', '', '#F4EAD5', '#E7CF9F'], available: r.available !== false };
    if (r.price500 !== undefined) clean.price500 = r.price500 ? Math.round(num(r.price500, 1, 10000, clean.price)) : null;
    if (!clean.species.length) fail('Pick at least one species');
    const i = st.recipes.findIndex((x) => x.id === clean.id);
    if (i >= 0) st.recipes[i] = { ...st.recipes[i], ...clean }; else st.recipes.push({ ...clean, rating: 4.5, ratings: 0 });
    return { id: clean.id };
  },
  deleteRecipe(st, ctx, id) {
    st.recipes = st.recipes.filter((r) => r.id !== id);
    Object.values(st.menus).forEach((m) => L.MENU_SPECIES.forEach((sp) => { const days = L.menuDays(m, sp); if (days) L.DAYS.forEach((d) => Object.keys(days[d] || {}).forEach((s) => { if (days[d][s] === id) days[d][s] = null; })); }));
    return { ok: true };
  },
  updateSettings(st, ctx, patch = {}) {
    for (const [k, v] of Object.entries(patch)) {
      const t = SETTINGS_SCHEMA[k]; if (!t) continue;
      st.settings[k] = t === 'num' ? num(v, 0, 100000) : t === 'bool' ? !!v : str(v, 200);
    }
    st.settings.referralsPerReward = Math.max(1, st.settings.referralsPerReward || 5);
    return { ok: true };
  },
  addCoupon(st, ctx, c = {}) {
    const code = str(c.code, 20).toUpperCase().replace(/[^A-Z0-9]/g, ''); if (!code) fail('Code is required');
    if (st.coupons.some((x) => x.code === code)) fail('That code already exists');
    const type = ['pct', 'flat', 'delivery'].includes(c.type) ? c.type : 'pct'; const value = num(c.value, 0, 10000);
    st.coupons.push({ code, desc: str(c.desc, 120) || fail('Description is required'), type, value, max: type === 'flat' ? value : num(c.max, 0, 10000), min: num(c.min, 0, 100000), active: true });
    return { ok: true };
  },
  toggleCoupon(st, ctx, code) { const c = st.coupons.find((x) => x.code === code) || fail('Unknown coupon'); c.active = !c.active; return { ok: true }; },
  saveBanner(st, ctx, b = {}) {
    const clean = { id: str(b.id, 40) || L.uid('b'), title: str(b.title, 80) || fail('Headline is required'), sub: str(b.sub, 120), cta: str(b.cta, 30) || 'Order now', emoji: str(b.emoji, 8) || '🐾', tone: ['pine', 'mustard', 'sage'].includes(b.tone) ? b.tone : 'pine' };
    const i = st.banners.findIndex((x) => x.id === clean.id); if (i >= 0) st.banners[i] = clean; else st.banners.push(clean); return { ok: true };
  },
  deleteBanner(st, ctx, id) { st.banners = st.banners.filter((b) => b.id !== id); return { ok: true }; },
  updatePlan(st, ctx, id, patch = {}) {
    const p = st.plans.find((x) => x.id === id) || fail('Unknown plan');
    if (patch.price !== undefined) p.price = Math.round(num(patch.price, 1, 100000, p.price));
    if (patch.prices && p.prices) {
      L.SECTION_IDS.forEach((d) => L.PORTIONS.forEach(({ id: size }) => { const v = patch.prices[d] && patch.prices[d][size]; if (v !== undefined) p.prices[d][size] = Math.round(num(v, 1, 100000, p.prices[d][size])); }));
      p.price = L.planFrom(p);
    }
    if (patch.mrp !== undefined) p.mrp = Math.round(num(patch.mrp, 1, 100000, p.mrp));
    if (patch.active !== undefined) p.active = !!patch.active; return { ok: true };
  },
  setLostPetStatus(st, ctx, id, status) {
    const r = st.lostPets.find((x) => x.id === id) || fail('Report not found', 404);
    if (!['open', 'found', 'closed'].includes(status)) fail('Unknown status');
    r.status = status; if (status === 'open') { r.createdAt = Math.max(r.createdAt, Date.now() - (LOST_OPEN_DAYS - 7) * 864e5); delete r.closedAt; } else r.closedAt = Date.now(); // reopening gives it at least 7 more days
    return { ok: true };
  },
  setLostPetHidden(st, ctx, id, hidden) { const r = st.lostPets.find((x) => x.id === id) || fail('Report not found', 404); r.hidden = !!hidden; return { ok: true }; },
  setSightingStatus(st, ctx, id, status) { const s = st.petSightings.find((x) => x.id === id) || fail('Sighting not found', 404); s.status = status === 'handled' ? 'handled' : 'new'; return { ok: true }; },
  saveRescueContacts(st, ctx, list) {
    if (!Array.isArray(list)) fail('Contacts must be a list');
    st.settings.rescueContacts = list.slice(0, 15).filter((x) => x && (str(x.name) || str(x.phone))).map((x) => ({
      name: str(x.name, 60) || fail('Every contact needs a name'), phone: phoneOf(x.phone), whatsapp: !!x.whatsapp }));
    return { ok: true };
  },
  grantFreeMeal(st, ctx, customerId) { const c = st.customers.find((x) => x.id === customerId) || fail('Unknown customer'); rewards(c).earned += 1; return { ok: true }; },
};

const ACTIONS = {};
Object.entries(customer).forEach(([k, fn]) => { ACTIONS[k] = { roles: ['customer'], fn }; });
Object.entries(rider).forEach(([k, fn]) => { ACTIONS[k] = { roles: ['rider'], fn }; });
Object.entries(helpline).forEach(([k, fn]) => { ACTIONS[k] = { roles: k === 'reportSighting' ? ['customer', 'rider'] : ['customer'], fn }; });
// Staff permissions: owner → everything; manager → everything except staff accounts; kitchen → orders, menus, recipes.
const OWNER_ONLY = new Set(['addStaff', 'updateStaff', 'resetStaffPassword', 'removeStaff']);
const KITCHEN = new Set(['advance', 'setOrderStatus', 'assignRider', 'setRiderOnline', 'setRiderArea', 'saveMenu', 'unpublishMenu', 'saveRecipe']);
Object.entries(admin).forEach(([k, fn]) => { ACTIONS[k] = { roles: ['admin'], staff: OWNER_ONLY.has(k) ? ['owner'] : KITCHEN.has(k) ? ['owner', 'manager', 'kitchen'] : ['owner', 'manager'], fn }; });

module.exports = { ACTIONS, makeOrder, setStatus, fail, signupCustomer, applyRider, VET_SPECIALTIES, VET_MODES, SERVICE_KINDS, isLiveLost, PHOTO_RX };
