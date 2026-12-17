/* FoodPeto pet helpline: pieces shared by the customer and partner apps —
 * rescue contacts, missing-pet cards, photo upload and the "I spotted a pet" sighting form. */
(function () {
  const { esc, toast, sheet, closeSheet } = UI;
  const api = () => FP.api;
  const SPECIES = { dog: '🐶', cat: '🐱', other: '🐾' };
  const PHONE_RX = /^[6-9]\d{9}$/;

  const photoUrl = (p) => `/api/photo/${encodeURIComponent(p)}`;
  const digits = (v) => String(v || '').replace(/\D/g, '').replace(/^91(?=\d{10}$)/, '');
  function ago(ts) {
    const m = Math.max(0, Math.round((Date.now() - ts) / 6e4));
    if (m < 60) return m < 2 ? 'just now' : `${m} min ago`;
    const h = Math.round(m / 60); if (h < 24) return `${h} h ago`;
    const d = Math.round(h / 24); return `${d} day${d === 1 ? '' : 's'} ago`;
  }

  /** Shrinks a picked image to at most 1024 px and re-encodes it as JPEG, so uploads stay ~100–200 KB. */
  function shrinkImage(file, max = 1024) {
    return new Promise((resolve, reject) => {
      if (!file || !/^image\//.test(file.type)) return reject(new Error('Choose a photo (JPG or PNG)'));
      const url = URL.createObjectURL(file); const img = new Image();
      img.onload = () => {
        const k = Math.min(1, max / Math.max(img.naturalWidth, img.naturalHeight));
        const c = document.createElement('canvas'); c.width = Math.round(img.naturalWidth * k); c.height = Math.round(img.naturalHeight * k);
        c.getContext('2d').drawImage(img, 0, 0, c.width, c.height); URL.revokeObjectURL(url);
        resolve(c.toDataURL('image/jpeg', 0.8));
      };
      img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('That photo couldn\'t be read — try another one')); };
      img.src = url;
    });
  }
  /** Resize + upload. Resolves to { photo, preview } or throws an Error with a friendly message. */
  async function uploadPhoto(file) {
    const preview = await shrinkImage(file);
    const photo = await api().uploadPhoto(preview);
    return { photo, preview };
  }

  // ---------- pieces of the screen ----------
  function contactsHtml(list) {
    if (!list || !list.length) return '<div class="card empty" style="padding:24px">No rescue contacts yet — call the helpline above.</div>';
    return `<div class="card hl-list">${list.map((c) => {
      const href = c.whatsapp ? `https://wa.me/91${esc(c.phone)}` : `tel:+91${esc(c.phone)}`;
      return `<a class="hl-contact" href="${href}" ${c.whatsapp ? 'target="_blank" rel="noopener"' : ''}><span class="hl-ic ${c.whatsapp ? 'wa' : ''}">${c.whatsapp ? UI.icons.whatsapp : UI.icons.phone}</span>
        <span class="grow"><b>${esc(c.name)}</b><span class="small muted" style="display:block">+91 ${esc(c.phone)}${c.whatsapp ? ' · WhatsApp call' : ''}</span></span><span class="hl-call">${c.whatsapp ? 'Chat' : 'Call'}</span></a>`;
    }).join('')}</div>`;
  }
  function petCard(p, { seen = true } = {}) {
    const pic = p.photo ? `<img class="hl-pic" src="${photoUrl(p.photo)}" alt="Photo of ${esc(p.petName)}" loading="lazy">` : `<span class="hl-pic hl-nopic" aria-hidden="true">${SPECIES[p.species] || '🐾'}</span>`;
    return `<div class="card hl-pet">${pic}<div class="grow" style="min-width:0">
      <div class="row between" style="gap:8px"><b style="font-size:16px">${esc(p.petName)}</b>${p.mine ? '<span class="badge b-mustard">Your report</span>' : p.near ? '<span class="badge b-mustard">Your area</span>' : ''}</div>
      ${p.description ? `<div class="small" style="color:var(--olive-ink)">${esc(p.description)}</div>` : ''}
      <div class="small muted">📍 ${esc(p.lastSeen)}, ${esc(p.area)}</div>
      <div class="tiny muted">🕒 Last seen ${ago(p.lastSeenAt)}${p.sightings ? ` · ${p.sightings} sighting${p.sightings === 1 ? '' : 's'}` : ''}</div>
      ${seen && !p.mine ? `<button class="btn hl-btn hl-btn-olive" style="margin-top:8px" data-act="hl-seen" data-id="${esc(p.id)}">👀 Seen</button>` : ''}</div></div>`;
  }
  const stepsHtml = () => `<div class="card hl-steps">${[
    ['🔔', 'Riders near the last-seen spot get your alert.'],
    ['📍', 'A rider who sees your pet shares the location.'],
    ['📞', 'Our team calls you so you can go to your pet.']].map(([i, t], n) => `<div class="hl-step"><span class="hl-num">${n + 1}</span><span class="grow">${t}</span><span aria-hidden="true">${i}</span></div>`).join('')}</div>`;

  // ---------- sighting form (customers and partners) ----------
  function sightingSheet(lp) {
    const st = { location: '', area: '', note: '', photo: '', preview: '', uploading: false, busy: false, error: '' };
    const draw = () => `<h3 style="font-size:20px">${lp ? `Seen ${esc(lp.petName)}?` : 'I spotted a lost pet'}</h3>
      <p class="small muted" style="margin:2px 0 12px">${lp ? 'Tell us where — our team will call the owner right away.' : 'Tell us where you saw it. Our team checks it against missing-pet reports and calls the owner.'}</p>
      ${lp && lp.photo ? `<img src="${photoUrl(lp.photo)}" alt="" style="width:100%;max-height:160px;object-fit:cover;border-radius:14px;margin-bottom:10px">` : ''}
      <div class="field"><label for="hs-loc">Where did you see it? *</label><input class="input" id="hs-loc" value="${esc(st.location)}" maxlength="200" placeholder="e.g. Near Gaurav Tower, JLN Marg" autocomplete="off"></div>
      <div class="field" style="margin-top:10px"><label for="hs-area">Area</label><select class="input" id="hs-area"><option value="">Not sure</option>${FP.AREAS.map((a) => `<option ${st.area === a.name ? 'selected' : ''}>${a.name}</option>`).join('')}</select></div>
      <div class="field" style="margin-top:10px"><label>Photo (optional)</label>${photoField('hs', st)}</div>
      <div class="field" style="margin-top:10px"><label for="hs-note">Note (optional)</label><textarea class="input" id="hs-note" maxlength="300" placeholder="Which way it went, collar colour, is it hurt…">${esc(st.note)}</textarea></div>
      ${st.error ? `<div class="hl-error" role="alert">${esc(st.error)}</div>` : ''}
      <button class="btn btn-primary btn-block hl-btn" style="margin-top:14px" data-x="send" ${st.busy || st.uploading ? 'disabled' : ''}>${st.busy ? 'Sending…' : 'Share sighting'}</button>`;
    const el = sheet(`<div id="hls">${draw()}</div>`);
    const redraw = () => { el.querySelector('#hls').innerHTML = draw(); };
    el.addEventListener('input', (e) => { const t = e.target; if (t.id === 'hs-loc') st.location = t.value; if (t.id === 'hs-area') st.area = t.value; if (t.id === 'hs-note') st.note = t.value; });
    el.addEventListener('change', async (e) => {
      if (e.target.id !== 'hs-file') return; const file = e.target.files[0]; if (!file) return;
      st.uploading = true; st.error = ''; redraw();
      try { Object.assign(st, await uploadPhoto(file)); } catch (err) { st.error = err.message; }
      st.uploading = false; redraw();
    });
    el.addEventListener('click', async (e) => {
      const b = e.target.closest('[data-x]'); if (!b) return;
      if (b.dataset.x === 'hs-remove') { st.photo = ''; st.preview = ''; redraw(); return; }
      if (b.dataset.x !== 'send') return;
      if (!st.location.trim()) { st.error = 'Tell us where you saw the pet'; redraw(); el.querySelector('#hs-loc').focus(); return; }
      st.busy = true; st.error = ''; redraw();
      try {
        await api().callOrThrow('reportSighting', { lostPetId: lp ? lp.id : null, location: st.location, area: st.area, note: st.note, photo: st.photo });
        closeSheet(); toast('Thank you! Our team will call the owner 🐾', 3500);
      } catch (err) { st.busy = false; st.error = err.message; redraw(); }
    });
  }
  /** A photo picker: preview + remove when a photo is attached, otherwise an "Add a photo" button. */
  function photoField(prefix, st) {
    if (st.uploading) return '<div class="hl-photo"><span class="small muted">Uploading photo…</span></div>';
    if (st.preview || st.photo) return `<div class="hl-photo"><img src="${st.preview || photoUrl(st.photo)}" alt="Your photo"><button type="button" class="btn btn-ghost hl-btn" data-x="${prefix}-remove" data-act="${prefix}-remove">Remove</button></div>`;
    return `<label class="btn btn-ghost hl-btn hl-photo-add">📷 Add a photo<input type="file" id="${prefix}-file" accept="image/*" style="position:absolute;opacity:0;width:1px;height:1px"></label>`;
  }

  window.Helpline = { SPECIES, PHONE_RX, photoUrl, digits, ago, uploadPhoto, contactsHtml, petCard, stepsHtml, sightingSheet, photoField };
})();
