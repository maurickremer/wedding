const SUPABASE_URL = 'https://ljtugpmazxzdxpzhtlyd.supabase.co';
const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxqdHVncG1henh6ZHhwemh0bHlkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODcwMDUxMjIsImV4cCI6MjEwMjU4MTEyMn0.tk_Jk5g4Bay0Mq5ibJG9W0AeUcW3rrSnS4brGK8AXts';

const isConfigured = () => SUPABASE_URL !== 'YOUR_SUPABASE_URL';
const isLocalMock = () => {
  const host = window.location.hostname;
  return (host === 'localhost' || host === '127.0.0.1')
    && new URLSearchParams(window.location.search).get('mock') === '1';
};

const MOCK_INVITATION = {
  id: 'mock-guest',
  name: 'Alex & Adam',
  email: 'alex@example.com',
  phone: '+1 303 555 0100',
  notes: '',
  arrival_day: null,
  is_attending: null,
  event_selections: {},
  people: [
    { id: 'p1', full_name: 'Alex', is_primary: true, attending: null, is_child: false, sort_order: 0 },
    { id: 'p2', full_name: 'Adam', is_primary: false, attending: null, is_child: false, sort_order: 1 },
  ],
};

// ========================
// SUPABASE REST HELPERS
// ========================
function dbHeaders() {
  return {
    'apikey': SUPABASE_ANON_KEY,
    'Authorization': `Bearer ${SUPABASE_ANON_KEY}`,
    'Content-Type': 'application/json',
  };
}

async function rpc(fn, body) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: 'POST',
    headers: dbHeaders(),
    body: JSON.stringify(body || {}),
  });
  if (!res.ok) {
    const err = await res.json().catch(() => ({}));
    throw new Error(err.message || `HTTP ${res.status}`);
  }
  if (res.status === 204) return null;
  const text = await res.text();
  return text ? JSON.parse(text) : null;
}

async function dbGet(token) {
  if (isLocalMock()) return structuredClone(MOCK_INVITATION);
  return rpc('get_invitation_by_token', { p_token: token });
}

async function dbSubmit(token, payload) {
  if (isLocalMock()) {
    MOCK_INVITATION.email = payload.p_email;
    MOCK_INVITATION.phone = payload.p_phone;
    MOCK_INVITATION.notes = payload.p_notes;
    MOCK_INVITATION.arrival_day = payload.p_arrival_day;
    MOCK_INVITATION.event_selections = payload.p_event_selections;
    const existing = new Map(MOCK_INVITATION.people.map(p => [p.id, p]));
    payload.p_people.forEach((person, idx) => {
      if (person.id && existing.has(person.id)) {
        Object.assign(existing.get(person.id), person);
      } else {
        MOCK_INVITATION.people.push({
          id: `new-${idx}-${Date.now()}`,
          full_name: person.full_name,
          is_primary: false,
          attending: person.attending,
          is_child: !!person.is_child,
          sort_order: MOCK_INVITATION.people.length,
        });
      }
    });
    const answers = MOCK_INVITATION.people.map(p => p.attending);
    MOCK_INVITATION.is_attending = answers.some(v => v === true)
      ? true
      : answers.some(v => v == null) ? null : false;
    return structuredClone(MOCK_INVITATION);
  }
  return rpc('submit_rsvp', payload);
}

// ========================
// RSVP EVENTS DATA
// ========================
const RSVP_EVENTS = {
  included: [
    {
      key: 'tren_nieve', icon: '🚂',
      titleEs: 'Tren en la nieve', titleEn: 'Snow train ride',
      descEs: 'Viernes 26 · 1:30–3:30pm', descEn: 'Friday March 26 · 1:30–3:30pm',
    },
    {
      key: 'cena_grupal', icon: '🍷',
      titleEs: 'Cena grupal', titleEn: 'Group dinner',
      descEs: 'Viernes 26 · noche', descEn: 'Friday March 26 · evening',
    },
  ],
  optional: [
    {
      key: 'fiesta_argenta', icon: '🎉',
      titleEs: 'Fiesta argenta', titleEn: 'Argentinian party',
      descEs: 'Jueves 25 · noche', descEn: 'Thursday March 25 · evening',
    },
    {
      key: 'actividades_nieve', icon: '⛷️',
      titleEs: 'Actividades en la nieve', titleEn: 'Snow activities',
      descEs: 'Jueves 25 · Ski · Tubing · Snowmobile', descEn: 'Thursday March 25 · Skiing · Tubing · Snowmobile',
    },
    {
      key: 'ice_fishing', icon: '🎣',
      titleEs: 'Ice Fishing (Mauri y los chicos)', titleEn: 'Ice Fishing (Mauri & the guys)',
      descEs: 'Sábado 27 · mañana', descEn: 'Saturday March 27 · morning',
    },
    {
      key: 'brunch', icon: '🥂',
      titleEs: 'Brunch con los novios', titleEn: 'Brunch with the couple',
      descEs: 'Domingo 28 · mañana', descEn: 'Sunday March 28 · morning',
    },
  ],
  paid: [
    {
      key: 'coors', icon: '🍺',
      titleEs: 'Coors Brewery Tour', titleEn: 'Coors Brewery Tour',
      descEs: 'Lunes 22 · Denver · Costo aprox. $37 por persona', descEn: 'Monday March 22 · Denver · Approx. $37/person',
    },
    {
      key: 'avalanche', icon: '🏒',
      titleEs: 'Avalanche vs Mammoth', titleEn: 'Avalanche vs Mammoth',
      descEs: 'Martes 23 · Denver · Costo aprox. $65 por persona', descEn: 'Tuesday March 23 · Denver · Approx. $65/person',
    },
  ],
};

// ========================
// PEOPLE ON THIS INVITATION
// ========================
let extraGuestSeq = 0;
let invitationPeople = [];

function personGroup(person, idx) {
  return `person_${person.id || `new_${idx}`}`;
}

function renderPeopleList() {
  const list = el('invitation-people-list');
  if (!list) return;
  list.innerHTML = invitationPeople.map((person, idx) => {
    const group = personGroup(person, idx);
    const yesSel = person.attending === true ? 'selected' : '';
    const noSel = person.attending === false ? 'selected' : '';
    const child = person.is_child ? `<span class="person-child">${t('rsvp_child_label')}</span>` : '';
    const remove = person.is_new
      ? `<button type="button" class="guest-remove-btn" onclick="removeNewPerson(${idx})" aria-label="Eliminar">✕</button>`
      : '';
    const nameField = person.is_new
      ? `<input class="form-input person-name-input" type="text" value="${escAttr(person.full_name)}"
           placeholder="${t('rsvp_guest_name_ph')}" oninput="updateNewPersonName(${idx}, this.value)">`
      : `<div class="person-name">${escHtml(person.full_name)}${child}</div>`;
    return `
      <div class="person-row" data-idx="${idx}">
        ${nameField}
        <div class="radio-group person-radios">
          <label class="radio-opt ${yesSel}" data-group="${group}" data-value="yes">
            <input type="radio" name="${group}" value="yes" ${person.attending === true ? 'checked' : ''}>
            <span>${t('rsvp_person_yes')}</span>
          </label>
          <label class="radio-opt ${noSel}" data-group="${group}" data-value="no">
            <input type="radio" name="${group}" value="no" ${person.attending === false ? 'checked' : ''}>
            <span>${t('rsvp_person_no')}</span>
          </label>
        </div>
        ${remove}
      </div>`;
  }).join('');
  initPersonRadios();
  syncAttendanceUi();
}

function initPersonRadios() {
  document.querySelectorAll('#invitation-people-list .radio-opt').forEach(btn => {
    btn.addEventListener('click', () => {
      const group = btn.dataset.group;
      document.querySelectorAll(`#invitation-people-list .radio-opt[data-group="${group}"]`).forEach(b => {
        b.classList.remove('selected');
        const input = b.querySelector('input');
        if (input) input.checked = false;
      });
      btn.classList.add('selected');
      const input = btn.querySelector('input');
      if (input) input.checked = true;
      const row = btn.closest('.person-row');
      const idx = Number(row?.dataset.idx);
      if (!Number.isNaN(idx) && invitationPeople[idx]) {
        invitationPeople[idx].attending = btn.dataset.value === 'yes';
      }
      const err = el('rsvp-step1-error');
      if (err && peopleAnswersComplete()) err.classList.add('hidden');
      syncAttendanceUi();
    });
  });
}

function addExtraGuest(name) {
  extraGuestSeq++;
  invitationPeople.push({
    id: null,
    full_name: name || '',
    is_primary: false,
    attending: true,
    is_child: false,
    sort_order: invitationPeople.length,
    is_new: true,
  });
  renderPeopleList();
}

function removeNewPerson(idx) {
  if (!invitationPeople[idx]?.is_new) return;
  invitationPeople.splice(idx, 1);
  renderPeopleList();
}

function updateNewPersonName(idx, value) {
  if (invitationPeople[idx]) invitationPeople[idx].full_name = value;
  const err = el('rsvp-step1-error');
  if (err && peopleAnswersComplete()) err.classList.add('hidden');
}

function peopleAnswersComplete() {
  return invitationPeople.length > 0 && invitationPeople.every(p => {
    const named = (p.full_name || '').trim();
    return named && (p.attending === true || p.attending === false);
  });
}

function anyoneAttending() {
  return invitationPeople.some(p => p.attending === true);
}

function allDeclined() {
  return invitationPeople.length > 0 && invitationPeople.every(p => p.attending === false);
}

function syncAttendanceUi() {
  const attending = anyoneAttending();
  const declined = allDeclined();
  el('plus-one-section')?.classList.toggle('hidden', !attending && !peopleAnswersComplete());
  el('plus-one-divider')?.classList.toggle('hidden', !attending && !peopleAnswersComplete());
  el('attendee-fields')?.classList.toggle('hidden', !attending);
  el('attendee-fields-divider')?.classList.toggle('hidden', !attending);
  if (declined) {
    el('plus-one-section')?.classList.add('hidden');
    el('plus-one-divider')?.classList.add('hidden');
  }
  updateStep1ButtonLabel();
}

function collectPeoplePayload() {
  return invitationPeople
    .map(p => ({
      id: p.id || null,
      full_name: (p.full_name || '').trim(),
      attending: p.attending,
      is_child: !!p.is_child,
    }))
    .filter(p => p.full_name);
}

// ========================
// STATE
// ========================
let guestToken = null;
let guestData = null;
let currentStep = 1;

// ========================
// ELEMENTS
// ========================
const el = (id) => document.getElementById(id);

function escHtml(s) {
  return String(s ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function escAttr(s) {
  return escHtml(s).replace(/'/g, '&#39;');
}

function showState(state) {
  ['rsvp-loading','rsvp-no-token','rsvp-form-wrap','rsvp-success','rsvp-declined'].forEach(id => {
    const e = el(id);
    if (e) e.classList.add('hidden');
  });
  const target = el(state);
  if (target) target.classList.remove('hidden');
}

// ========================
// STEPPER
// ========================
function goToStep(step) {
  [1, 2, 3].forEach(n => {
    const s = el(`step-${n}`);
    if (s) s.classList.toggle('hidden', n !== step);
    const dot = el(`dot-${n}`);
    if (dot) dot.classList.toggle('active', n <= step);
  });
  currentStep = step;
  const label = el('step-label');
  if (label) label.textContent = t('rsvp_step_of').replace('{n}', step);
  el('rsvp-form-wrap').scrollIntoView({ behavior: 'smooth', block: 'start' });
}

// ========================
// RADIO BUTTONS
// ========================
function initRadios() {
  document.querySelectorAll('.radio-opt').forEach(btn => {
    if (btn.closest('#invitation-people-list')) return;
    btn.addEventListener('click', () => {
      const group = btn.dataset.group;
      document.querySelectorAll(`.radio-opt[data-group="${group}"]`).forEach(b => {
        b.classList.remove('selected');
        const input = b.querySelector('input');
        if (input) input.checked = false;
      });
      btn.classList.add('selected');
      const input = btn.querySelector('input');
      if (input) input.checked = true;
    });
  });
}

function initEventRadios() {
  document.querySelectorAll('.erc-radios .radio-opt').forEach(btn => {
    btn.addEventListener('click', () => {
      const group = btn.dataset.group;
      document.querySelectorAll(`.erc-radios .radio-opt[data-group="${group}"]`).forEach(b => {
        b.classList.remove('selected');
        const input = b.querySelector('input');
        if (input) input.checked = false;
      });
      btn.classList.add('selected');
      const input = btn.querySelector('input');
      if (input) input.checked = true;
    });
  });
}

function setRadio(group, value) {
  const btn = document.querySelector(`.radio-opt[data-group="${group}"][data-value="${value}"]`);
  if (btn) btn.click();
}

function getRadio(group) {
  const selected = document.querySelector(`.radio-opt[data-group="${group}"].selected`);
  return selected ? selected.dataset.value : null;
}

function updateStep1ButtonLabel() {
  const btn = el('step-next-1');
  if (!btn) return;
  btn.textContent = allDeclined() ? t('rsvp_submit') : t('rsvp_next');
}

// ========================
// EVENT CARD RENDERING
// ========================
function renderEventCard(ev, type) {
  const lang = typeof currentLang !== 'undefined' ? currentLang : 'es';
  const title = lang === 'es' ? ev.titleEs : ev.titleEn;
  const desc = lang === 'es' ? ev.descEs : ev.descEn;

  const badgeClass = type === 'included' ? 'badge-included' : type === 'optional' ? 'badge-optional' : 'badge-paid';
  const badgeText = t(`badge_${type}`);

  const yesLabel = type === 'included' ? t('ev_going') : t('ev_joining');
  const noLabel = type === 'included' ? t('ev_not_going') : t('ev_skipping');

  const saved = guestData?.event_selections?.[ev.key];
  const yesSelected = saved === true ? 'selected' : '';
  const noSelected = saved === false ? 'selected' : '';

  return `
    <div class="event-rsvp-card">
      <div class="erc-header">
        <span class="erc-icon">${ev.icon}</span>
        <div class="erc-body">
          <div class="erc-title">${title}</div>
          <div class="erc-desc">${desc}</div>
        </div>
        <span class="event-badge ${badgeClass}">${badgeText}</span>
      </div>
      <div class="radio-group erc-radios">
        <label class="radio-opt ${yesSelected}" data-group="ev_${ev.key}" data-value="yes">
          <input type="radio" name="ev_${ev.key}" value="yes" ${saved === true ? 'checked' : ''}>
          <span>${yesLabel}</span>
        </label>
        <label class="radio-opt ${noSelected}" data-group="ev_${ev.key}" data-value="no">
          <input type="radio" name="ev_${ev.key}" value="no" ${saved === false ? 'checked' : ''}>
          <span>${noLabel}</span>
        </label>
      </div>
    </div>`;
}

function renderEventSteps() {
  const lang = typeof currentLang !== 'undefined' ? currentLang : 'es';

  const step2 = el('step-2-events');
  if (step2) {
    step2.innerHTML = RSVP_EVENTS.included.map(ev => renderEventCard(ev, 'included')).join('');
  }

  const step3 = el('step-3-events');
  if (step3) {
    const paidNote = lang === 'es' ? t('ev_paid_note') : t('ev_paid_note');
    step3.innerHTML = `
      <p class="events-section-label">${t('ev_optional_section')}</p>
      ${RSVP_EVENTS.optional.map(ev => renderEventCard(ev, 'optional')).join('')}
      <p class="events-section-label" style="margin-top:1rem;">${t('ev_paid_section')}</p>
      <p class="events-section-note">${paidNote}</p>
      ${RSVP_EVENTS.paid.map(ev => renderEventCard(ev, 'paid')).join('')}
    `;
  }

  initEventRadios();
}

function getEventSelections() {
  const all = [...RSVP_EVENTS.included, ...RSVP_EVENTS.optional, ...RSVP_EVENTS.paid];
  const selections = {};
  all.forEach(ev => {
    const selected = document.querySelector(`.radio-opt[data-group="ev_${ev.key}"].selected`);
    if (selected) selections[ev.key] = selected.dataset.value === 'yes';
  });
  return selections;
}

// ========================
// PREFILL FORM
// ========================
function prefillForm(guest) {
  const greeting = el('rsvp-greeting');
  if (greeting) {
    greeting.innerHTML = `${t('rsvp_greeting_prefix')} <span></span> 👋`;
    greeting.querySelector('span').textContent = guest.name;
  }
  if (guest.email) el('rsvp-email').value = guest.email;
  if (guest.phone) el('rsvp-phone').value = guest.phone;
  if (guest.notes) el('rsvp-notes').value = guest.notes;
  if (guest.arrival_day) el('rsvp-arrival').value = guest.arrival_day;

  invitationPeople = (guest.people || []).map(p => ({ ...p, is_new: false }));
  if (!invitationPeople.length) {
    invitationPeople = [{
      id: null, full_name: guest.name, is_primary: true,
      attending: guest.is_attending, is_child: false, sort_order: 0, is_new: false,
    }];
  }
  renderPeopleList();

  const sel = guest.event_selections || {};
  if (sel._shuttle_interest === true) setRadio('shuttle', 'yes');
  else if (sel._shuttle_interest === false) setRadio('shuttle', 'no');
  if (sel._accommodation_type) setRadio('accommodation', sel._accommodation_type);
}

// ========================
// SUCCESS STATES
// ========================
function showSuccess(attending) {
  if (attending === false) {
    showState('rsvp-declined');
    return;
  }
  showState('rsvp-success');
  const editBtn = el('rsvp-edit-btn');
  if (editBtn) {
    editBtn.onclick = () => showEditForm();
  }
}

function showEditForm() {
  showState('rsvp-form-wrap');
  goToStep(1);
}

// ========================
// SUBMIT
// ========================
async function submitRsvp() {
  if (!guestToken && !isLocalMock()) return;

  const submitBtn = currentStep === 1 ? el('step-next-1') : el('rsvp-submit-btn');
  if (submitBtn) {
    submitBtn.disabled = true;
    submitBtn.textContent = t('rsvp_saving');
  }

  if (!peopleAnswersComplete()) {
    if (submitBtn) {
      submitBtn.disabled = false;
      updateStep1ButtonLabel();
    }
    const err = el('rsvp-step1-error');
    if (err) {
      err.textContent = t('rsvp_people_incomplete');
      err.classList.remove('hidden');
    }
    goToStep(1);
    return;
  }

  const attending = anyoneAttending();
  const shuttleVal = getRadio('shuttle');
  const payload = {
    p_token: guestToken || '00000000-0000-0000-0000-000000000000',
    p_people: collectPeoplePayload(),
    p_phone: attending ? (el('rsvp-phone').value.trim() || '') : (guestData?.phone || ''),
    p_email: attending ? (el('rsvp-email').value.trim() || '') : (guestData?.email || ''),
    p_arrival_day: attending ? (el('rsvp-arrival').value || null) : (guestData?.arrival_day || null),
    p_notes: el('rsvp-notes').value.trim() || '',
    p_event_selections: attending ? {
      ...getEventSelections(),
      _shuttle_interest: shuttleVal === 'yes' ? true : shuttleVal === 'no' ? false : null,
      _accommodation_type: getRadio('accommodation') || null,
    } : (guestData?.event_selections || null),
  };

  try {
    const saved = await dbSubmit(guestToken, payload);
    guestData = saved || guestData;
    showSuccess(attending);
  } catch (err) {
    console.error('RSVP submit error:', err);
    if (submitBtn) {
      submitBtn.disabled = false;
      updateStep1ButtonLabel();
      if (currentStep === 3) submitBtn.textContent = t('rsvp_submit');
    }
    alert(t('rsvp_error'));
  }
}

// ========================
// INIT RSVP
// ========================
async function initRsvp() {
  const params = new URLSearchParams(window.location.search);
  const token = params.get('t') || params.get('token');

  if (!token && !isLocalMock()) {
    showState('rsvp-no-token');
    return;
  }

  if (!isConfigured() && !isLocalMock()) {
    showState('rsvp-no-token');
    const noToken = el('rsvp-no-token');
    if (noToken) {
      noToken.querySelector('h3').setAttribute('data-override', 'true');
      noToken.querySelector('h3').textContent = '🔧 RSVP en construcción';
      const p = noToken.querySelector('p');
      if (p) p.textContent = 'El sistema de confirmación estará disponible muy pronto.';
    }
    return;
  }

  showState('rsvp-loading');

  try {
    guestToken = token || 'mock-token';
    guestData = await dbGet(guestToken);

    if (!guestData) {
      showState('rsvp-no-token');
      const noToken = el('rsvp-no-token');
      if (noToken) {
        const p = noToken.querySelector('p');
        if (p) p.textContent = t('rsvp_not_found');
      }
      return;
    }

    if (guestData.is_attending !== null) {
      showSuccess(guestData.is_attending);
      prefillForm(guestData);
      return;
    }

    showState('rsvp-form-wrap');
    goToStep(1);
    prefillForm(guestData);

  } catch (err) {
    console.error('RSVP load error:', err);
    showState('rsvp-no-token');
    const noToken = el('rsvp-no-token');
    if (noToken) {
      const p = noToken.querySelector('p');
      if (p) p.textContent = t('rsvp_error');
    }
  }
}

// ========================
// INIT STEPPER NAV
// ========================
function initRsvpSubmit() {
  el('step-next-1')?.addEventListener('click', () => {
    const err = el('rsvp-step1-error');
    if (!peopleAnswersComplete()) {
      if (err) {
        err.textContent = t('rsvp_people_incomplete');
        err.classList.remove('hidden');
      }
      return;
    }
    if (err) err.classList.add('hidden');
    if (allDeclined()) {
      submitRsvp();
      return;
    }
    renderEventSteps();
    goToStep(2);
  });

  el('step-back-2')?.addEventListener('click', () => goToStep(1));
  el('step-next-2')?.addEventListener('click', () => goToStep(3));
  el('step-back-3')?.addEventListener('click', () => goToStep(2));
  el('rsvp-submit-btn')?.addEventListener('click', () => submitRsvp());
}

function updateRsvpLang() {
  const greeting = el('rsvp-greeting');
  if (greeting && guestData) {
    greeting.innerHTML = `${t('rsvp_greeting_prefix')} <span></span> 👋`;
    greeting.querySelector('span').textContent = guestData.name;
  }
  const label = el('step-label');
  if (label) label.textContent = t('rsvp_step_of').replace('{n}', currentStep);

  if (invitationPeople.length) renderPeopleList();
  updateStep1ButtonLabel();

  const step2 = el('step-2');
  const step3 = el('step-3');
  if ((step2 && !step2.classList.contains('hidden')) || (step3 && !step3.classList.contains('hidden'))) {
    renderEventSteps();
  }

  const submitBtn = el('rsvp-submit-btn');
  if (submitBtn && !submitBtn.disabled) {
    submitBtn.textContent = t('rsvp_submit');
  }
}
