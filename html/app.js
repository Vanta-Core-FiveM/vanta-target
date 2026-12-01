// vanta-target page. client.lua sends { response = 'openTarget' | 'closeTarget' | 'foundTarget' |
// 'validTarget' | 'leftTarget', ... }; the page posts selectTarget (option number), leftTarget, closeTarget.

const IN_GAME = typeof window.GetParentResourceName === 'function';
const targetEl = document.getElementById('target');
const eye = document.getElementById('eye');
const menu = document.getElementById('menu');

// laid out for 1080p, zoomed to the real screen height
function fit() { targetEl.style.zoom = window.innerHeight / 1080; }
window.addEventListener('resize', fit);
fit();

function post(name, body) {
    if (!IN_GAME) return;
    fetch(`https://${GetParentResourceName()}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body,
    }).catch((err) => console.error('vanta-target:', err));
}

// Resources give options Font Awesome icon names; map the common ones to our icons, dot for the rest.
const FA = [
    [/id-card|credit-card|card|address-card|id-badge/, 'card'], // before "car": "id-card" contains "car"
    [/car|truck|vehicle|taxi|bus|motorcycle/, 'car'], [/door|dungeon/, 'door'], [/box|archive|parachute-box|dolly/, 'box'],
    [/key/, 'key'], [/hand|grip/, 'hand'], [/user|person|people|id-badge|address/, 'user'], [/money|dollar|coins|wallet|sack/, 'cash'],
    [/cart|basket|store|shop|bag-shopping/, 'cart'], [/shirt|tshirt|vest|clothes|hanger/, 'shirt'], [/wrench|screwdriver|tools|toolbox/, 'wrench'],
    [/hammer|gavel/, 'hammer'], [/phone|mobile/, 'phone'], [/heart|heartbeat|medkit|kit-medical|briefcase-medical|ambulance|hospital|syringe|pills|bandage/, 'cross'],
    [/shield|badge|police|handcuffs|siren/, 'shield'], [/burger|hamburger|utensils|pizza|food|drumstick|cookie/, 'burger'],
    [/glass|bottle|wine|beer|coffee|mug|water|tint/, 'bottle'], [/gas|fuel|oil/, 'fuel'], [/home|house|building|warehouse/, 'home'],
    [/clipboard|file|note|list|sign/, 'sign'], [/eye|search|magnifying/, 'eye'], [/lock/, 'key'], [/paw|dog|cat|horse/, 'paw'],
    [/gun|crosshairs|bullseye|weapon/, 'weapon'], [/gift/, 'gift'], [/star/, 'star'], [/clock|hourglass/, 'clock'], [/map|location|pin|marker/, 'pin'],
    [/radio|walkie/, 'radio'], [/trash|dumpster|recycle/, 'trash'], [/plus/, 'plus'],
];
function optionIcon(name) {
    if (!name) return 'dot';
    if (VANTA_ICONS[name]) return name;
    const n = String(name).toLowerCase();
    for (const [pattern, ic] of FA) if (pattern.test(n)) return ic;
    return 'dot';
}

const escapeText = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

function renderOptions(options) {
    const entries = Object.entries(options || {}).filter(([, o]) => o);
    menu.innerHTML = entries.map(([index, option]) => `
        <div class="v-target-option" data-option="${Number(index) + 1}">${icon(optionIcon(option.icon))}<span>${escapeText(option.label)}</span></div>`).join('');
    menu.classList.toggle('is-on', entries.length > 0);
}

function clearOptions() {
    menu.innerHTML = '';
    menu.classList.remove('is-on');
}

const handlers = {
    openTarget() {
        targetEl.classList.add('is-open');
        targetEl.classList.remove('is-focused');
        eye.classList.remove('is-on');
        clearOptions();
    },
    closeTarget() {
        targetEl.classList.remove('is-open', 'is-focused');
        clearOptions();
    },
    foundTarget(d) {
        eye.classList.add('is-on');
        renderOptions(d.options);
    },
    validTarget(d) {
        targetEl.classList.add('is-focused'); // the cursor is free; options can be clicked
        renderOptions(d.data);
    },
    leftTarget() {
        targetEl.classList.remove('is-focused');
        eye.classList.remove('is-on');
        clearOptions();
    },
};

window.addEventListener('message', (e) => {
    const handler = e.data && handlers[e.data.response];
    if (handler) handler(e.data);
});

window.addEventListener('mousedown', (e) => {
    const option = e.target.closest('.v-target-option');
    if (option && e.button === 0 && targetEl.classList.contains('is-focused')) {
        post('selectTarget', JSON.stringify(option.dataset.option));
        handlers.closeTarget();
        return;
    }
    if (e.button === 2 && !menu.contains(e.target)) {
        handlers.leftTarget();
        post('leftTarget', '');
    }
});

window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' || e.key === 'Backspace') {
        handlers.closeTarget();
        post('closeTarget', '');
    }
});

// Outside the game, show a sample so the look can be checked in a browser
if (!IN_GAME) {
    document.body.style.background = 'linear-gradient(180deg, #0d1020, #1b1413)';
    handlers.openTarget();
    const options = {
        0: { icon: 'fas fa-box-open', label: 'Open trunk' },
        1: { icon: 'fas fa-car', label: 'Open hood' },
        2: { icon: 'fas fa-id-card', label: 'Check plate' },
        3: { icon: 'fas fa-key', label: 'Give keys' },
        4: { icon: 'fas fa-rocket', label: 'An unknown icon' },
    };
    handlers.foundTarget({ options });
    handlers.validTarget({ data: options });
}

// Accent colour: in game, ask the resource for Config.UI.Accent from vanta-core
if (typeof window.GetParentResourceName === 'function') {
    fetch('https://' + GetParentResourceName() + '/vantaAccent', { method: 'POST', body: '{}' })
        .then(function (r) { return r.json(); })
        .then(function (d) {
            if (d && typeof d.accent === 'string' && /^#[0-9a-f]{3,8}$/i.test(d.accent)) {
                document.documentElement.style.setProperty('--v-accent', d.accent);
            }
        })
        .catch(function () { /* keep the default accent */ });
}
