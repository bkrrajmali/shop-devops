const $ = (s) => document.querySelector(s);
const rupees = (paise) => "₹" + (paise / 100).toLocaleString("en-IN");
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const color = (c) => (/^#[0-9a-f]{6}$/i.test(c) ? c : "#6f9e3f");

let teas = [];
let basket = {};
try { basket = JSON.parse(localStorage.getItem("basket")) || {}; } catch {}

async function api(path, options) {
  const r = await fetch("/api" + path, options);
  if (!r.ok) throw new Error(r.status);
  return r.json();
}
const send = (method, data) => ({ method, headers: { "Content-Type": "application/json" }, body: JSON.stringify(data) });

/* ---------- tins ---------- */
const W = "#fff";
const grid = (dx, dy, draw) => {
  let out = "";
  for (let r = 0, y = 86; y < 222; y += dy, r++)
    for (let x = 30 + (r % 2 ? dx / 2 : 0); x < 180; x += dx) out += draw(x, y);
  return out;
};
const patterns = {
  peaks: () => [0, 1, 2, 3].map((i) => `<path d="M20 ${150 + i * 24} 62 ${104 + i * 24} 88 ${132 + i * 24} 122 ${92 + i * 24} 180 ${150 + i * 24}" fill="none" stroke="${W}" stroke-width="${7 - i}"/>`).join(""),
  stripes: () => [0, 1, 2, 3, 4, 5, 6].map((i) => `<rect x="${32 + i * 21}" y="76" width="${3 + i * 1.6}" height="150" fill="${W}"/>`).join(""),
  rings: () => [12, 26, 40, 54, 68].map((r) => `<circle cx="100" cy="151" r="${r}" fill="none" stroke="${W}" stroke-width="6"/>`).join(""),
  leaves: () => grid(34, 30, (x, y) => `<path d="M${x} ${y + 12}C${x - 11} ${y} ${x - 4} ${y - 12} ${x + 8} ${y - 14}C${x + 12} ${y - 2} ${x + 8} ${y + 8} ${x} ${y + 12}Z" fill="${W}"/>`),
  stars: () => grid(36, 32, (x, y) => `<path d="M${x} ${y - 13}L${x + 3.5} ${y - 3.5} ${x + 13} ${y} ${x + 3.5} ${y + 3.5} ${x} ${y + 13} ${x - 3.5} ${y + 3.5} ${x - 13} ${y} ${x - 3.5} ${y - 3.5}Z" fill="${W}"/>`),
  dots: () => grid(24, 19, (x, y) => `<circle cx="${x}" cy="${y}" r="${2 + (y - 80) / 22}" fill="${W}"/>`),
  petals: () => grid(48, 42, (x, y) => [0, 72, 144, 216, 288].map((a) => `<ellipse cx="${x}" cy="${y - 10}" rx="5.5" ry="9" transform="rotate(${a} ${x} ${y})" fill="${W}"/>`).join("")),
  waves: () => [0, 1, 2, 3, 4, 5, 6].map((i) => `<path d="M10 ${92 + i * 21}q20-18 40 0t40 0 40 0 40 0 40 0" fill="none" stroke="${W}" stroke-width="${2 + i}"/>`).join(""),
};
let uid = 0;
function tin(tea) {
  const id = "t" + uid++, c = color(tea.color);
  const draw = Object.hasOwn(patterns, tea.pattern) ? patterns[tea.pattern] : patterns.stripes;
  return `<svg viewBox="10 20 180 232" preserveAspectRatio="xMidYMax meet" aria-hidden="true">
    <defs><clipPath id="${id}"><path d="M28 70V236Q28 244 100 244T172 236V70Z"/></clipPath>
    <linearGradient id="${id}s"><stop offset="0" stop-opacity=".3"/><stop offset=".22" stop-opacity="0"/><stop offset=".7" stop-opacity="0"/><stop offset="1" stop-opacity=".38"/></linearGradient></defs>
    <ellipse cx="100" cy="242" rx="84" ry="8" fill="#10291f" opacity=".22"/>
    <g clip-path="url(#${id})"><rect x="20" y="60" width="160" height="190" fill="${c}"/><g opacity=".92">${draw()}</g>
      <rect x="20" y="226" width="160" height="30" fill="${c}"/><rect x="20" y="60" width="160" height="190" fill="url(#${id}s)"/></g>
    <path d="M24 38V66Q24 74 100 74T176 66V38Z" fill="#123a2c"/><path d="M24 38V66Q24 74 100 74T176 66V38Z" fill="url(#${id}s)"/>
    <ellipse cx="100" cy="38" rx="76" ry="9" fill="#2a5c49"/><ellipse cx="100" cy="37" rx="62" ry="6" fill="#1b4737"/>
  </svg>`;
}

/* ---------- shop and basket ---------- */
const stepper = (t) => `<span class="step"><button data-id="${t.id}" data-by="-1" aria-label="One less ${esc(t.name)}">−</button><output>${basket[t.id]}</output><button data-id="${t.id}" data-by="1" aria-label="One more ${esc(t.name)}" ${basket[t.id] >= 20 ? "disabled" : ""}>+</button></span>`;
const buy = (t) => basket[t.id] ? stepper(t) : `<button class="add" data-id="${t.id}" data-by="1" aria-label="Add ${esc(t.name)} to basket">Add</button>`;

async function loadShop() {
  try {
    teas = await api("/products");
    $("#shelf").innerHTML = teas.map((t) => `<article class="tea" style="--c:${color(t.color)}">${tin(t)}
      <div class="words"><h3>${esc(t.name)}</h3><p>${esc(t.taste)}</p><p>${esc(t.origin)}</p></div>
      <div class="buy"><span class="price">${rupees(t.price)}</span><span data-buy="${t.id}"></span></div></article>`).join("");
  } catch {
    $("#shelf").innerHTML = `<p class="bad">The teas didn't load. Check that the products service is running, then refresh.</p>`;
  }
  drawBasket();
}

function drawBasket() {
  const chosen = teas.filter((t) => basket[t.id]);
  const total = chosen.reduce((sum, t) => sum + t.price * basket[t.id], 0);
  document.querySelectorAll("[data-buy]").forEach((el) => { el.innerHTML = buy(teas.find((t) => t.id == el.dataset.buy)); });
  $("#count").textContent = chosen.reduce((n, t) => n + basket[t.id], 0);
  $("#lines").innerHTML = chosen.map((t) => `<div class="line">${tin(t)}<div><b>${esc(t.name)}</b><span class="num">${rupees(t.price * basket[t.id])}</span></div>${stepper(t)}</div>`).join("")
    || `<p class="empty">Nothing here yet. Add a tin from the shop.</p>`;
  $("#total").textContent = rupees(total);
  $("#checkout").disabled = !chosen.length;
  try { localStorage.setItem("basket", JSON.stringify(basket)); } catch {}
}

function say(text, bad) { $("#message").textContent = text; $("#message").className = bad ? "bad" : ""; }

let ordering = false;
document.addEventListener("click", (e) => {
  const b = e.target.closest("[data-by]");
  if (!b || ordering) return;
  const { id, by } = b.dataset, inBasket = !!b.closest("dialog");
  basket[id] = Math.min(20, (basket[id] || 0) + Number(by));
  if (basket[id] <= 0) delete basket[id];
  say("");
  drawBasket();
  // Redrawing replaces the button, so put keyboard focus back.
  const root = inBasket ? $("#lines") : $(`[data-buy="${id}"]`);
  (root.querySelector(`[data-id="${id}"][data-by="${by}"]:enabled`) || root.querySelector("button") || $("#close-basket")).focus();
});

$("#open-basket").onclick = () => { say(""); $("#basket").showModal(); };
$("#close-basket").onclick = () => $("#basket").close();
$("#basket").onclick = (e) => { if (e.target === e.currentTarget) e.currentTarget.close(); };

$("#checkout").onclick = async () => {
  ordering = true;
  $("#checkout").disabled = true;
  $("#checkout").textContent = "Placing order…";
  say("");
  const slow = setTimeout(() => say("Payment is taking longer than usual. Please wait."), 1500);
  let result;
  try {
    const items = teas.filter((t) => basket[t.id]).map((t) => ({ product_id: t.id, quantity: basket[t.id] }));
    const order = await api("/orders", send("POST", { items }));
    basket = {};
    result = [`Order ${order.id} is placed. Thank you!`];
  } catch {
    result = ["The order didn't go through. Your basket is still here, so you can try again.", true];
  }
  clearTimeout(slow);
  ordering = false;
  $("#checkout").textContent = "Place order";
  drawBasket();
  say(...result);
};

/* ---------- orders ---------- */
async function loadOrders() {
  const box = $("#order-list");
  try {
    const orders = await api("/orders");
    box.innerHTML = orders.map((o) => `<div class="order"><b class="num">No. ${o.id}</b>
      <div>${o.items.map((i) => `${i.quantity} × ${esc(i.name)}`).join(", ")}<time>${new Date(o.created_at).toLocaleString("en-IN", { dateStyle: "medium", timeStyle: "short" })}</time></div>
      <span class="num">${rupees(o.total)}</span>
      <span class="status ${o.status === "failed" ? "bad" : ""}">${{ paid: "Paid", failed: "Failed", pending: "Pending" }[o.status] || ""}</span></div>`).join("")
      || `<p class="empty">No orders yet. <a href="#shop">Choose a tea</a> to place the first one.</p>`;
  } catch {
    box.innerHTML = `<p class="bad">Orders didn't load. Check that the orders service is running, then refresh.</p>`;
  }
}

/* ---------- break it ---------- */
async function loadBreak() {
  const names = ["products", "orders", "payments"];
  const up = await Promise.all(names.map((n) => api("/ready/" + n).then(() => true, () => false)));
  $("#services").innerHTML = names.map((n, i) => `<li><b>${n}</b><span class="${up[i] ? "" : "bad"}">${up[i] ? "Running" : "Not responding"}</span></li>`).join("");
  try {
    const m = await api("/payments/mode");
    $(`#modes [value=${m.mode}]`).checked = true;
    $("#modes").disabled = !m.can_change;
    $("#mode-note").textContent = m.can_change ? "" : "Changing this is turned off here.";
  } catch { $("#modes").disabled = true; }
}
$("#modes").onchange = async (e) => {
  try {
    const m = await api("/payments/mode", send("PUT", { mode: e.target.value }));
    $("#mode-note").textContent = m.mode === "normal" ? "Payments are back to normal." : `Payments are now ${m.mode}. Place an order to see what happens.`;
  } catch {
    await loadBreak();
    $("#mode-note").textContent = "That didn't save. Check that the payments service is running.";
  }
};

/* ---------- pages ---------- */
const load = { shop: loadShop, orders: loadOrders, break: loadBreak };
function show() {
  const page = Object.hasOwn(load, location.hash.slice(1)) ? location.hash.slice(1) : "shop";
  document.querySelectorAll("main > section").forEach((s) => { s.hidden = s.id !== page; });
  document.querySelectorAll("nav a").forEach((a) => a.hash === "#" + page ? a.setAttribute("aria-current", "page") : a.removeAttribute("aria-current"));
  scrollTo(0, 0);
  load[page]();
}
addEventListener("hashchange", show);
if (location.hash && location.hash !== "#shop") loadShop(); // the basket needs the teas on every page
show();
