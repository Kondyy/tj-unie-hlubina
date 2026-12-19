/* TJ Unie Hlubina – 4/5 doplňky: místa, počasí, spolujízda, plán tréninku, turnaje, zástup, offline… */
/* =====================================================================
   8b. DOPLŇKY – místa a navigace, počasí, co s sebou, spolujízda,
       plán tréninku, turnaje, zástup trenéra, měsíční výkaz, deník s připomínkami, šablony zpráv,
       docházka bez internetu, offline režim, hlášení chyb, využití tarifu, ochrana přihlášení
   ===================================================================== */

/* ---------------------------------------------------------------------
   Venues – místa s adresou (hřiště, hala, hřiště soupeřů) a odkazy na navigaci
   --------------------------------------------------------------------- */
class Venues {
  static list()   { return DB.venues && DB.venues.length ? DB.venues : CONFIG.venues.map(n => ({name: n, address: ''})); }
  static names()  { return Venues.list().map(v => v.name); }
  static find(n)  { return Venues.list().find(v => v.name == n); }
  /** Cíl navigace: uložená adresa, jinak název místa (+ Ostrava u domácích hřišť). */
  static target(n) { const v = Venues.find(n); return (v && v.address) || (CONFIG.venues.includes(n) ? CLUB + ', ' + n : n); }
  static navLinks(n) {
    if (!n) return '';
    const t = encodeURIComponent(Venues.target(n));
    return `<div class="row" style="margin-top:8px"><a class="btn" target="_blank" rel="noopener" href="https://www.google.com/maps/dir/?api=1&destination=${t}">🧭 Navigovat</a></div>`;
  }
  /** Výběr místa ve formuláři; poslední volba „Nové místo…“ založí místo s adresou. */
  static select(id, cur) {
    const L = Venues.names(); if (cur && !L.includes(cur)) L.unshift(cur);
    return `<select id="${id}" onchange="if(this.value=='__new')Venues.add(this)">${L.map(v => `<option ${v == cur ? 'selected' : ''}>${esc(v)}</option>`).join('')}<option value="__new">➕ Nové místo…</option></select>`;
  }
  /** Trenér: změna místa u konkrétního tréninku / zápasu (navigace jen u zápasů). */
  static placeBox(e) {
    if (e.x) return '';
    return `<div class="row" style="margin-top:8px;align-items:center"><span style="flex:none">📍 Místo</span>${Venues.select('pl-' + e.id, e.pl)}
      <button class="btn" style="flex:none" onclick="event.stopPropagation();Venues.setPlace(${e.id})">Uložit</button></div>${e.k == 'z' ? Venues.navLinks(e.pl) : ''}`;
  }
  static async setPlace(id) {
    const e = Model.event(id), s = $('#pl-' + id), place = s && s.value;
    if (!e || !place || place == '__new' || place == e.pl) return;
    if (await Sync.write('Místo se nepodařilo změnit', sb.from('events').update({place}).eq('id', id))) { e.pl = place; Sync.toast('✔ Místo uloženo.', true); App.render(); }
  }
  static async add(sel) {
    const name = (prompt('Název místa (např. Hřiště Vítkovice):') || '').trim().slice(0, 80);
    if (!name) { sel.value = Venues.names()[0]; return; }
    const address = (prompt('Adresa pro navigaci (ulice, město) – nepovinné:') || '').trim().slice(0, 200);
    const r = await Sync.write('Místo se nepodařilo uložit', sb.from('venues').upsert({name, address}, {onConflict: 'name'}));
    if (r) await Sync.loaders.venues();
    UI.skipKeep = [sel.id]; App.render();
    const s = $('#' + sel.id); if (s) s.value = r ? name : Venues.names()[0];
  }
  static msg(t, ok) { UI.vnMsg = t; UI.vnOk = !!ok; App.render(); }
  /** Správa a Nastavení trenéra: adresy míst pro navigaci (mazat může jen vedení). */
  static adminCard() {
    const del = Model.mgmt(UI.user);
    return `<div class="card"><b>📍 Místa pro navigaci</b><div class="mut">Adresa se použije pro tlačítko „Navigovat“ u zápasů. Místo konkrétní akce změníte v jejím detailu.</div>
      ${Venues.list().map(v => `<div class="row" style="margin-top:6px;align-items:center"><b style="flex:0 0 34%">${esc(v.name)}</b>
        <input id="vn-${v.id}" value="${esc(v.address)}" placeholder="Adresa" autocomplete="off">
        ${v.id ? `<button class="btn" style="flex:none" onclick="Venues.save(${v.id})">Uložit</button>${del ? `<button class="chip" style="flex:none;color:var(--r)" onclick="Venues.del(${v.id})">🗑</button>` : ''}` : ''}</div>`).join('')}
      <div class="row" style="margin-top:10px"><input id="vn-new-n" placeholder="Nové místo" autocomplete="off"><input id="vn-new-a" placeholder="Adresa" autocomplete="off"><button class="btn" style="flex:none" onclick="Venues.create()">+ Přidat</button></div>
      ${UI.vnMsg ? `<div class="${UI.vnOk ? 'cg' : 'warn'}" style="margin-top:8px">${esc(UI.vnMsg)}</div>` : ''}</div>`;
  }
  static async save(id) {
    const address = ($('#vn-' + id).value || '').trim().slice(0, 200);
    if (await Sync.write('Adresu se nepodařilo uložit', sb.from('venues').update({address}).eq('id', id))) { await Sync.loaders.venues(); Venues.msg('✔ Adresa uložena.', true); }
  }
  static async create() {
    const name = ($('#vn-new-n').value || '').trim().slice(0, 80), address = ($('#vn-new-a').value || '').trim().slice(0, 200);
    if (!name) return Venues.msg('⚠ Zadejte název místa.');
    if (await Sync.write('Místo se nepodařilo přidat', sb.from('venues').insert({name, address}))) { await Sync.loaders.venues(); UI.skipKeep = ['vn-new-n', 'vn-new-a']; Venues.msg('✔ Místo přidáno.', true); }
  }
  static async del(id) {
    if (!confirm('Smazat místo? Už založené akce si název ponechají.')) return;
    if (await Sync.write('Místo se nepodařilo smazat', sb.from('venues').delete().eq('id', id))) { await Sync.loaders.venues(); Venues.msg('✔ Místo smazáno.', true); }
  }
}


/* ---------------------------------------------------------------------
   Weather – předpověď počasí u akce (Open-Meteo, zdarma a bez klíče), jen na domácích hřištích a 0–3 dny dopředu;
   v hale se neukazuje vůbec, u zápasu / turnaje jen když ji trenér nechal zapnutou (sloupec events.weather)
   --------------------------------------------------------------------- */
class Weather {
  static data = null; static busy = false;
  static coords() { return [+DB.settings.weather_lat || 49.8246, +DB.settings.weather_lon || 18.2716]; }   // výchozí: Gajdošova, Ostrava
  static load() {
    if (Weather.data || Weather.busy) return;
    Weather.busy = true;
    try { const c = JSON.parse(sessionStorage.getItem('unie-wx') || 'null'); if (c && Date.now() - c.t < 3 * 36e5) { Weather.data = c.d; return; } } catch (e) {}
    const [la, lo] = Weather.coords();
    fetch(`https://api.open-meteo.com/v1/forecast?latitude=${la}&longitude=${lo}&hourly=temperature_2m,precipitation_probability,weather_code&timezone=Europe%2FPrague&forecast_days=7`)
      .then(r => r.json()).then(d => {
        if (!d || !d.hourly) return;
        Weather.data = d.hourly;
        try { sessionStorage.setItem('unie-wx', JSON.stringify({t: Date.now(), d: d.hourly})); } catch (e) {}
        App.refresh();
      }).catch(() => {});
  }
  static icon(c) { return c == 0 ? '☀️' : c <= 2 ? '🌤' : c == 3 ? '☁️' : c <= 48 ? '🌫' : c <= 67 ? '🌧' : c <= 77 ? '🌨' : c <= 82 ? '🌦' : c <= 86 ? '🌨' : '⛈'; }
  /** Dá se u akce počasí vůbec ukázat? Jen venku na hřištích klubu (předpověď je pro jejich souřadnice), v hale ne. */
  static allowed(e) { return !e.x && CONFIG.venues.includes(e.pl) && !/hala/i.test(e.pl); }
  /** Trenér u zápasu / turnaje: přepínač, zda rodičům ukazovat počasí. */
  static toggle(e) {
    return Weather.allowed(e) ? `<label class="pl"><span>🌤 Zobrazit počasí</span><input type="checkbox" ${e.wx ? 'checked' : ''} onchange="Weather.set(${e.id}, this.checked)"></label>` : '';
  }
  static async set(id, on) {
    const e = Model.event(id); if (!e) return;
    if (!await Sync.write('Nastavení počasí se nepodařilo uložit', sb.from('events').update({weather: on}).eq('id', +id))) return App.render();
    e.wx = on ? 1 : 0; App.render();
  }
  static line(e) {
    if (!Weather.allowed(e) || (e.k == 'z' && !e.wx)) return '';        // hala / cizí hřiště / trenér počasí u zápasu vypnul
    const day = Util.dayDate(e.d), diff = Math.round((day - new Date().setHours(0, 0, 0, 0)) / 864e5);
    if (diff < 0 || diff > 3) return '';
    Weather.load();
    const h = Weather.data; if (!h || !h.time) return '';
    const i = h.time.indexOf(Util.iso(day) + 'T' + String(parseInt(e.t) || 16).padStart(2, '0') + ':00');
    if (i < 0) return '';
    const p = h.precipitation_probability[i], t = Math.round(h.temperature_2m[i]);
    return `<div class="mut" style="margin-top:4px">${Weather.icon(h.weather_code[i])} ${t} °C · srážky ${p} %${p >= 60 ? ' · ☔ vezměte bundu do deště' : ''}${t <= 8 ? ' · 🧤 teplé oblečení' : ''}</div>`;
  }
}


/* ---------------------------------------------------------------------
   Bring – co s sebou: trenér napíše poznámku, rodič ji u akce jen vidí
   --------------------------------------------------------------------- */
class Bring {
  static DEF = 'Kopačky, chrániče, láhev s pitím, mikina';
  static parent(e) {
    const t = String(e.br || '').trim(); if (!t || e.x) return '';
    return `<div style="margin-top:8px"><b>🎒 S sebou:</b> <span style="white-space:pre-line">${esc(t)}</span></div>`;
  }
  static coach(e) {
    if (Model.ro(UI.user)) { const t = String(e.br || '').trim(); return t ? `<div class="card" style="margin-top:10px"><b>🎒 Co s sebou</b><div style="white-space:pre-line">${esc(t)}</div></div>` : ''; }
    return `<div class="card" style="margin-top:10px"><b>🎒 Co s sebou</b><div class="mut">Rodiče to uvidí u akce jako poznámku.</div>
      <div class="row" style="margin-top:6px"><input id="br-${e.id}" value="${esc(e.br || '')}" placeholder="${esc(Bring.DEF)}" autocomplete="off"><button class="btn" style="flex:none" onclick="Bring.save(${e.id})">Uložit</button></div>
      ${e.br ? '' : `<button class="chip" style="margin-top:6px" onclick="$('#br-${e.id}').value=Bring.DEF">Vložit výchozí seznam</button>`}</div>`;
  }
  static async save(id) {
    const e = Model.event(id), v = ($('#br-' + id).value || '').trim().slice(0, 300);
    if (await Sync.write('Seznam se nepodařilo uložit', sb.from('events').update({bring: v}).eq('id', id))) { e.br = v; Sync.toast('✔ Seznam uložen.', true); }
  }
}


/* ---------------------------------------------------------------------
   Carpool – kdo u zápasu nabízí místa v autě a kdo hledá odvoz; rodiče si můžou napsat soukromou zprávu
   --------------------------------------------------------------------- */
class Carpool {
  static list(e) {
    if (e.k != 'z' || e.x) return '';
    const L = DB.cpool[e.id];
    if (L === undefined) { DB.cpool[e.id] = null; Carpool.load(e.id); return ''; }
    if (!L || !L.length) return '';
    const me = UI.user.id, off = L.filter(x => x.carpool[0] == 'o'), need = L.filter(x => x.carpool == 's');
    const who = x => `${esc(x.parent_name || 'Rodič')} <span class="mut">(${esc(x.kid)})</span>${x.parent_id != me && UI.user.r == 'p' ? ` <button class="chip" onclick="Carpool.write('${x.parent_id}','${Util.q(x.parent_name || 'Rodič')}')">✉ Napsat</button>` : ''}`;
    const seats = n => n + (n == 1 ? ' místo' : ' místa');
    return `<div style="margin-top:8px"><b>🚗 Spolujízda</b>
      ${off.length ? `<div class="mut" style="margin-top:4px">Nabízí místa v autě:</div>${off.map(x => `<div class="pl"><span>${who(x)}</span><span class="pill ok">${seats(+x.carpool.slice(1))}</span></div>`).join('')}` : ''}
      ${need.length ? `<div class="mut" style="margin-top:4px">Hledá odvoz:</div>${need.map(x => `<div class="pl"><span>${who(x)}</span><span class="pill wa" style="white-space:nowrap">hledá</span></div>`).join('')}` : ''}</div>`;
  }
  static async load(id) {
    try { const r = await sb.rpc('event_carpool', {eid: +id}); DB.cpool[id] = r.error ? [] : r.data || []; } catch (e) { DB.cpool[id] = []; }
    (DB.cpool[id] || []).forEach(x => { if (x.parent_id != Sync.me) DB.cpPeers[x.parent_id] = x.parent_name || 'Rodič'; });
    App.refresh();
  }
  static write(pid, name) { DB.cpPeers[pid] = name; UI.tab = 'chat'; UI.chatSub = 'dm'; UI.dmWith = pid; UI.focusChat = true; App.render(); }
}


/* ---------------------------------------------------------------------
   TPlan – plán (náplň) konkrétního tréninku + šablony plánů trenérů kategorie
   --------------------------------------------------------------------- */
class TPlan {
  static tpls() { return (DB.ttpl || []).filter(t => t.team == UI.user.team); }
  static card(e) {
    const T = TPlan.tpls();
    return `<div class="card" style="margin-top:10px"><b>📋 Plán tréninku</b><div class="mut">Vidí ho trenéři kategorie a případný zástup.</div>
      <textarea id="tp-${e.id}" rows="5" style="margin-top:6px" placeholder="Rozcvička 10 min&#10;Přihrávky ve dvojicích 15 min&#10;Hra 4+1 20 min">${esc(DB.eplans[e.id] || '')}</textarea>
      <div class="row" style="margin-top:6px"><button class="btn ok" onclick="TPlan.save(${e.id})">Uložit plán</button><button class="btn" onclick="TPlan.saveTpl(${e.id})">⭐ Uložit jako šablonu</button></div>
      ${T.length ? `<div class="mut" style="margin-top:8px">Šablony (klepnutím vložíte do plánu):</div><div class="row" style="gap:4px">${T.map(t => `<span style="display:inline-flex;gap:2px;flex:none"><button class="chip" onclick="TPlan.use(${e.id},${t.id})">${esc(t.name)}</button><button class="chip" title="Smazat šablonu" onclick="TPlan.delTpl(${t.id})">✕</button></span>`).join('')}</div>` : ''}</div>`;
  }
  static async save(id) {
    const body = ($('#tp-' + id).value || '').slice(0, 4000);
    if (await Sync.write('Plán se nepodařilo uložit', sb.from('event_plans').upsert({event_id: +id, body, updated_at: new Date().toISOString()}, {onConflict: 'event_id'}))) { DB.eplans[id] = body; Sync.toast('✔ Plán uložen.', true); }
  }
  static use(id, tid) { const t = TPlan.tpls().find(x => x.id == tid), a = $('#tp-' + id); if (t && a) a.value = a.value.trim() ? a.value.trim() + '\n' + t.body : t.body; }
  static async saveTpl(id) {
    const body = ($('#tp-' + id).value || '').trim(); if (!body) return alert('Nejdřív napište plán.');
    const name = (prompt('Název šablony (např. Přihrávky + hra):') || '').trim().slice(0, 80); if (!name) return;
    const r = await Sync.write('Šablonu se nepodařilo uložit', sb.from('training_templates').insert({team: UI.user.team, name, body}).select().single());
    if (r) { DB.ttpl.push({id: r.data.id, team: r.data.team, name, body}); App.render(); }
  }
  static async delTpl(tid) {
    if (!confirm('Smazat šablonu?')) return;
    if (await Sync.write('Šablonu se nepodařilo smazat', sb.from('training_templates').delete().eq('id', tid))) { DB.ttpl = DB.ttpl.filter(t => t.id != tid); App.render(); }
  }
}


/* ---------------------------------------------------------------------
   Tour – turnaj: jedna akce (zápas označený jako turnaj), u ní víc utkání, souhrn a umístění
   --------------------------------------------------------------------- */
class Tour {
  static games(e) { return DB.results.filter(r => r.eid == e.id).slice().reverse(); }
  static stats(G) {
    const w = G.filter(r => r.s[0] > r.s[1]).length, d = G.filter(r => r.s[0] == r.s[1]).length, sc = {};
    G.forEach(r => Object.entries(r.g || {}).forEach(([n, c]) => sc[n] = (sc[n] || 0) + c));
    return {w, d, l: G.length - w - d, gf: G.reduce((a, r) => a + r.s[0], 0), ga: G.reduce((a, r) => a + r.s[1], 0), sc};
  }
  static summary(e) {
    const G = Tour.games(e); if (!G.length && !e.rank) return '';
    const s = Tour.stats(G), kid = UI.user.r == 'p' ? UI.kid : '';
    return `<div style="margin-top:8px"><b>🏅 Výsledky turnaje</b>${e.rank ? ` <span class="pill ok">${esc(e.rank)}. místo</span>` : ''}
      <div class="mut">${G.length} utkání · ${s.w}V ${s.d}R ${s.l}P · skóre ${s.gf}:${s.ga}${kid && s.sc[kid] ? ` · ⚽ ${esc(kid)} ${s.sc[kid]}×` : ''}</div>
      ${G.map(r => `<div class="pay" style="margin-top:4px"><span>vs. ${esc(r.o)}</span><span class="pill ${r.s[0] > r.s[1] ? 'ok' : r.s[0] == r.s[1] ? 'wa' : 'no'}">${r.s[0]}:${r.s[1]}</span></div>${Tour.scorers(r) ? `<div class="mut" style="font-size:13px">⚽ ${Tour.scorers(r)}</div>` : ''}`).join('')}</div>`;
  }
  /** Střelci jednoho utkání jako text „Adam 2, Lukáš 1“. */
  static scorers(r) {
    return Object.entries(r.g || {}).filter(([, g]) => g > 0).sort((a, b) => b[1] - a[1]).map(([n, g]) => esc(n) + ' ' + g).join(', ');
  }
  /** Karta turnaje pro trenéra: utkání (každé jde upravit nebo smazat), střelci, zápis dalšího utkání a umístění. */
  static box(e) {
    const G = Tour.games(e), s = Tour.stats(G), open = UI.resEvent == e.id;
    return `<div class="card" style="margin-top:10px"><div class="pay"><b>🏅 Turnaj: ${esc(e.o)}</b>${e.rank ? `<span class="pill ok">${esc(e.rank)}. místo</span>` : ''}</div>
      <div class="mut">${G.length} utkání · ${s.w}V ${s.d}R ${s.l}P · skóre ${s.gf}:${s.ga}</div>
      ${G.map(r => open && UI.resEdit == r.id ? Events.resultBox(e, r) : `<div style="margin-top:8px;border-top:1px solid var(--bd);padding-top:6px">
        <div class="pay"><span>vs. ${esc(r.o)}</span><span class="pill ${r.s[0] > r.s[1] ? 'ok' : r.s[0] == r.s[1] ? 'wa' : 'no'}">${r.s[0]}:${r.s[1]}</span></div>
        <div class="pay" style="margin-top:2px"><span class="mut">${Tour.scorers(r) ? '⚽ ' + Tour.scorers(r) : 'Bez střelců'}</span>
          <span style="display:flex;gap:6px;flex:none"><button class="btn" style="flex:none;min-height:36px" onclick="Events.toggleResult('${e.id}',${r.id})" aria-label="Upravit utkání vs. ${esc(r.o)}">✏</button><button class="btn" style="flex:none;min-height:36px;color:var(--r)" onclick="Events.removeResult(${r.id})" aria-label="Smazat utkání vs. ${esc(r.o)}">🗑</button></span></div></div>`).join('')}
      ${Object.keys(s.sc).length ? `<div class="mut" style="margin-top:8px">⚽ Střelci celkem: ${Object.entries(s.sc).sort((a, b) => b[1] - a[1]).map(([n, c]) => esc(n) + ' ' + c).join(', ')}</div>` : ''}
      ${open && !UI.resEdit ? Events.resultBox(e) : `<button class="btn" style="width:100%;margin-top:8px" onclick="Events.toggleResult('${e.id}')">+ Zapsat utkání</button>`}
      <div class="row" style="margin-top:8px"><input id="tr-rank-${e.id}" type="number" min="1" max="99" placeholder="Konečné umístění (např. 2)" value="${esc(e.rank || '')}"><button class="btn" style="flex:none" onclick="Tour.saveRank(${e.id})">Uložit umístění</button></div></div>`;
  }
  static async saveRank(id) {
    const e = Model.event(id), v = String(parseInt($('#tr-rank-' + id).value) || '');
    if (!await Sync.write('Umístění se nepodařilo uložit', sb.from('events').update({placement: v}).eq('id', id))) return;
    e.rank = v; App.render();
    if (v && confirm('Poslat rodičům kategorie upozornění na umístění?')) Notifs.send('P', `🏅 Turnaj ${e.o} (${e.tm}): ${v}. místo`, {team: e.tm, tab: 'cal'});
  }
}


/* ---------------------------------------------------------------------
   SubCoach – zástup: trenér vybere kolegu, který ho na akci zastoupí (i z jiné kategorie).
   Zastupující akci uvidí, dostane upozornění, zapíše docházku a vidí plán tréninku.
   --------------------------------------------------------------------- */
class SubCoach {
  static coaches() { return Dm.contacts().filter(c => (c.role == 'c' || c.role == 'a') && c.id != UI.user.id); }
  static card(e) {
    if (e.x || Model.ro(UI.user)) return '';                          // šéftrenér mládeže zástup nenastavuje
    const L = SubCoach.coaches();
    return `<div class="card" style="margin-top:10px"><b>🙋 Zástup</b><div class="mut">Nemůžete přijít? Vyberte trenéra, který vás zastoupí. Dostane upozornění, uvidí akci, plán a zapíše docházku.</div>
      <select id="sc-${e.id}" onchange="SubCoach.set(${e.id},this.value)"><option value="">— bez zástupu —</option>${L.map(c => `<option value="${c.id}" ${c.id == e.sc ? 'selected' : ''}>${esc(c.name)}${c.team ? ' (' + esc(c.team) + ')' : ''}</option>`).join('')}</select></div>`;
  }
  static async set(id, uid) {
    const e = Model.event(id), c = SubCoach.coaches().find(x => x.id == uid), coach = c ? c.name : UI.user.name;
    if (!await Sync.write('Zástup se nepodařilo uložit', sb.from('events').update({sub_coach: uid || null, coach}).eq('id', id))) return;
    e.sc = uid || null; e.c = coach;
    UI.skipKeep = ['sc-' + id]; Sync.toast(c ? '✔ ' + c.name + ' dostal(a) upozornění.' : '✔ Zástup zrušen.', true);
  }
  /** Akce jiných kategorií, na kterých přihlášený trenér zastupuje. */
  static list() {
    const L = DB.events.filter(e => e.sc == UI.user.id && e.tm != UI.user.team && !e.x);
    if (!L.length) return '';
    return `<h2>🙋 Zastupuji</h2><div class="g2">${L.map(e => `<div class="card ev ${e.k}" style="cursor:pointer" onclick="SubCoach.open(${e.id})">
      <div class="pay"><b>${e.k == 'z' ? '🏆 ' + esc(e.o) : '⚽ Trénink'} · ${esc(e.tm)}</b><span class="pill z">${Util.date(e.d)}</span></div><div class="mut">${esc(Util.timeRange(e))} · 📍 ${esc(e.pl)}</div></div>`).join('')}</div>`;
  }
  static open(id)  { UI.subEvent = id; DB.subPl = null; SubCoach.load(id); App.render(); }
  static close()   { UI.subEvent = 0; App.render(); }
  static async load(id) { const r = await sb.rpc('sub_event_players', {eid: +id}); DB.subPl = r.error ? [] : r.data || []; App.render(); }
  static detail(e) {
    const L = DB.subPl;
    return `<button class="btn back" onclick="SubCoach.close()">← Tréninky</button><h2>🙋 Zástup ${esc(e.tm)} · ${Util.date(e.d)} · ${esc(Util.timeRange(e))}</h2>
      <div class="card ev ${e.k}"><div class="mut">📍 ${esc(e.pl)}${e.m ? ' · 🤝 Sraz: ' + Events.meet(e) : ''}</div>${Weather.line(e)}</div>
      ${DB.eplans[e.id] ? `<div class="card"><b>📋 Plán tréninku</b><div style="white-space:pre-wrap;margin-top:6px">${esc(DB.eplans[e.id])}</div></div>` : ''}
      ${L == null ? Look.skeleton(3) : `<div class="g2">${L.map(p => `<div class="card"><b>${esc(p.full_name || p.short_name)}</b>
         <div class="mut">${p.response == 'y' ? '✔ potvrdil účast' : p.response == 'n' ? '✖ omluven' + (p.reason ? ' – ' + esc(p.reason) : '') : '⏳ bez odpovědi'}</div>
         <div class="row" style="margin-top:6px">${CONFIG.attStates.map(([c, l, k]) => `<button class="btn ${p.state == c ? k : ''}" onclick="SubCoach.mark(${e.id},'${p.id}','${c}')">${l}</button>`).join('')}</div></div>`).join('') || '<div class="card mut">Kategorie nemá hráče.</div>'}</div>`}`;
  }
  static async mark(eid, pid, st) {
    const p = (DB.subPl || []).find(x => x.id == pid); if (p) p.state = st; App.render();
    const r = await sb.rpc('sub_mark', {eid: +eid, pid, st});
    if (r.error) { Sync.toast('Docházku se nepodařilo uložit: ' + r.error.message); SubCoach.load(eid); }
  }
}


/* ---------------------------------------------------------------------
   Report – měsíční výkaz trenéra (tréninky a zápasy s potvrzenou účastí, odhad hodin) + export do Excelu
   --------------------------------------------------------------------- */
class Report {
  static T = 90; static Z = 120;                                       // délka tréninku / zápasu v minutách pro výpočet hodin
  static MONTHS = ['leden','únor','březen','duben','květen','červen','červenec','srpen','září','říjen','listopad','prosinec'];
  static label(x) { const [y, m] = x.split('-'); return Report.MONTHS[m - 1] + ' ' + y; }
  static months() { const d = new Date(), L = []; for (let i = 0; i < 12; i++) L.push(Util.iso(new Date(d.getFullYear(), d.getMonth() - i, 1)).slice(0, 7)); return L; }
  static coaches() {
    const u = UI.user;
    return Model.mgmt(u) || Model.ro(u) ? Object.values(DB.users).filter(x => x.r == 'c' || (x.r == 'a' && x.id == u.id)).sort((a, b) => (a.team || '').localeCompare(b.team || '') || a.name.localeCompare(b.name, 'cs')) : [u];
  }
  static row(c, m) {
    let t = 0, z = 0; const days = [];
    Object.keys(DB.coachAtt).forEach(k => {
      if (!k.startsWith(c.id + '|') || DB.coachAtt[k] != 'y') return;
      const ev = DB.coachEv[k] || {}; if (!String(ev.d || '').startsWith(m)) return;
      if (ev.k == 'z') z++; else t++;
      days.push(ev.d + ' ' + (ev.k == 'z' ? 'zápas' : 'trénink'));
    });
    return {name: c.name, team: c.team || '', t, z, h: Math.round((t * Report.T + z * Report.Z) / 6) / 10, days: days.sort()};
  }
  static card() {
    const u = UI.user; if (!(Model.coachLike(u) || Model.mgmt(u))) return '';
    const m = UI.repMonth || Report.months()[0], rows = Report.coaches().map(c => Report.row(c, m));
    return `<div class="card"><b>🧾 Měsíční výkaz trenéra</b>
      <div class="mut">Tréninky a zápasy, u kterých trenér potvrdil „Zúčastním se“. Hodiny: trénink ${Report.T} min, zápas ${Report.Z} min.</div>
      <select style="margin-top:6px" onchange="UI.repMonth=this.value;App.render()">${Report.months().map(x => `<option value="${x}" ${x == m ? 'selected' : ''}>${Report.label(x)}</option>`).join('')}</select>
      ${rows.map(r => `<div class="pl"><span><b>${esc(r.name)}</b> <span class="mut">${esc(r.team)}</span></span><span>${r.t} tr. · ${r.z} záp. · <b>${String(r.h).replace('.', ',')} h</b></span></div>`).join('') || '<div class="mut">Žádní trenéři.</div>'}
      <button class="btn" style="width:100%;margin-top:8px" onclick="Report.export()">⬇ Výkaz do Excelu</button></div>`;
  }
  static export() {
    if (!window.XLSX) return Settings.msg('⚠ Knihovnu pro Excel se nepodařilo načíst.');
    const m = UI.repMonth || Report.months()[0], rows = Report.coaches().map(c => Report.row(c, m)), wb = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(rows.map(r => ({'Trenér': r.name, 'Kategorie': r.team, 'Tréninky': r.t, 'Zápasy': r.z, 'Hodiny': r.h}))), 'Souhrn');
    XLSX.utils.book_append_sheet(wb, XLSX.utils.json_to_sheet(rows.flatMap(r => r.days.map(d => ({'Trenér': r.name, 'Datum': d.slice(0, 10), 'Akce': d.slice(11)})))), 'Akce');
    XLSX.writeFile(wb, 'vykaz-treneru-' + m + '.xlsx');
    Settings.msg('✔ Výkaz stažen.', true);
  }
}


/* ---------------------------------------------------------------------
   HeadNotif – šéftrenér mládeže si v Nastavení vybere kategorie a druhy upozornění (user_prefs.notif.hd).
   Rozesílá je databáze (head_wants, events_head_notify, results_head_notify ve schema.sql).
   --------------------------------------------------------------------- */
class HeadNotif {
  static KINDS = [['new', '📅 Nové tréninky a zápasy', 'ručně přidané; tréninky z rozvrhu hřišť ne'], ['chg', '❌ Zrušení a změna času', ''],
                  ['res', '🏁 Výsledky zápasů a turnajů', ''], ['exc', '🩹 Omluvenky hráčů', ''], ['coach', '⚠ Trenér nepřijde', 'na trénink nebo zápas']];
  static get() { const h = (DB.prefs || {}).hd; return h && typeof h == 'object' ? {teams: [], ...h} : {teams: []}; }
  static save(h) { Settings.pref('hd', h); }
  static card() {
    const h = HeadNotif.get(), teams = CONFIG.planner.teams;
    return `<div class="card"><b>🔔 Upozornění z kategorií</b>
      <div class="mut" style="margin-top:4px">Vyberte kategorie a co z nich chcete dostávat (do zvonku i do telefonu).</div>
      <div class="row" style="margin-top:8px">${teams.map(t => `<button class="chip ${h.teams.includes(t) ? 'on' : ''}" onclick="HeadNotif.team('${Util.q(t)}')">${h.teams.includes(t) ? '✔ ' : ''}${esc(t)}</button>`).join('')}</div>
      ${h.teams.length ? '' : '<div class="mut" style="margin-top:6px">Zatím žádná kategorie – z kategorií nic nechodí.</div>'}
      <div style="margin-top:8px;border-top:1px solid var(--bd);padding-top:6px">${HeadNotif.KINDS.map(([k, l, d]) =>
        `<label class="pl"><span>${l}${d ? `<span class="mut" style="display:block;font-size:12px">${d}</span>` : ''}</span><input type="checkbox" ${h[k] ? 'checked' : ''} onchange="HeadNotif.kind('${k}',this.checked)"></label>`).join('')}</div></div>`;
  }
  static team(t) { const h = HeadNotif.get(); h.teams = h.teams.includes(t) ? h.teams.filter(x => x != t) : [...h.teams, t]; HeadNotif.save(h); }
  static kind(k, on) { const h = HeadNotif.get(); h[k] = !!on; HeadNotif.save(h); }
}


/* ---------------------------------------------------------------------
   CoachMonth – záložka „Trenéři“ šéftrenéra mládeže: docházka trenérů za zvolený měsíc (šipkami ‹ › jiný měsíc)
   Účast = tréninky, kde trenér potvrdil „Zúčastním se“; proběhlý trénink jeho kategorie bez potvrzení = absence
   (stejně jako v kartě „Moje absence a docházka“ trenéra). Zápasy a hodiny jako v měsíčním výkazu (Report).
   --------------------------------------------------------------------- */
class CoachMonth {
  static now() { return Util.iso(new Date()).slice(0, 7); }
  static month() { return UI.coMonth || CoachMonth.now(); }
  /** '2026-11' posunutý o d měsíců. */
  static shift(m, d) { const [y, mo] = m.split('-').map(Number); return Util.iso(new Date(y, mo - 1 + d, 1)).slice(0, 7); }
  static coaches() {
    return Object.values(DB.users).filter(x => x.r == 'c' && (!UI.coTeam || x.team == UI.coTeam))
      .sort((a, b) => (a.team || '').localeCompare(b.team || '', 'cs', {numeric: true}) || a.name.localeCompare(b.name, 'cs'));
  }
  static view() {
    const m = CoachMonth.month(), cur = CoachMonth.now();
    const L = CoachMonth.coaches().map(x => ({x, st: Model.coachStats(x.id, m), r: Report.row(x, m)}));
    const W = L.filter(o => o.st.t), avg = W.length ? Math.round(W.reduce((s, o) => s + o.st.pct, 0) / W.length) : 0;
    const teams = [...new Set(Object.values(DB.users).filter(x => x.r == 'c' && x.team).map(x => x.team))].sort((a, b) => a.localeCompare(b, 'cs', {numeric: true}));
    if (UI.coTeam && !teams.includes(UI.coTeam)) UI.coTeam = '';
    return `<div class="col cmn"><div class="card"><div class="pay"><b>🧢 Docházka trenérů</b><span class="pill z">${L.length} trenérů</span></div>
        <div class="mut">Účast = tréninky, u kterých trenér potvrdil „Zúčastním se“. Proběhlý trénink jeho kategorie bez potvrzení se počítá jako absence.</div></div>
      <div class="wknav"><button class="ib" onclick="CoachMonth.go(-1)" aria-label="Předchozí měsíc">‹</button>
        <div class="wkt"><b>${esc(Report.label(m))}</b><span>${W.length ? 'průměrná účast ' + avg + ' %' : 'bez údajů'}</span></div>
        <button class="ib" ${m >= cur ? 'disabled' : ''} onclick="CoachMonth.go(1)" aria-label="Další měsíc">›</button></div>
      ${m != cur ? '<button class="chip wkback" onclick="CoachMonth.set(\'\')">↩ Zpět na tento měsíc</button>' : ''}
      ${teams.length > 1 ? `<div class="row" style="margin:0 0 6px">${['', ...teams].map(t => `<button class="chip ${(UI.coTeam || '') == t ? 'on' : ''}" onclick="CoachMonth.team('${Util.q(t)}')">${t ? esc(t) : 'Všechny kategorie'}</button>`).join('')}</div>` : ''}
      ${L.map(CoachMonth.card).join('') || '<div class="card mut">Zatím žádní trenéři.</div>'}
      <button class="btn" style="width:100%;margin-top:8px" onclick="CoachMonth.export()">⬇ Výkaz za ${esc(Report.label(m))} do Excelu</button></div>`;
  }
  static card({x, st, r}) {
    const abs = st.abs.filter(Boolean);
    return `<div class="card"><div class="cmrow">${Util.userAvatar(x, 40)}<div style="flex:1;min-width:0"><b>${esc(x.name)}</b> <span class="mut">${esc(x.team || '')}</span>
        ${st.t ? `<div class="bar"><i style="width:${st.pct}%;background:${Util.attBg(st.pct)}"></i></div>` : ''}</div>
        <div style="text-align:right">${st.t ? `<b class="${Util.attCls(st.pct)}">${st.pct} %</b><div class="mut">${st.p}/${st.t} tréninků</div>` : '<span class="mut">bez tréninků</span>'}</div></div>
      <div class="mut cmabs">${r.z ? r.z + (r.z == 1 ? ' zápas' : r.z < 5 ? ' zápasy' : ' zápasů') + ' · ' : ''}${String(r.h).replace('.', ',')} h
        ${abs.length ? ` · <span class="cr">absence: ${abs.slice().sort().map(d => esc(Util.isoShort(d))).join(', ')}</span>` : st.t ? ' · <span class="cg">bez absence</span>' : ''}</div></div>`;
  }
  static go(d) { const m = CoachMonth.shift(CoachMonth.month(), d); CoachMonth.set(m > CoachMonth.now() ? '' : m); }
  static set(m) { UI.coMonth = m == CoachMonth.now() ? '' : m; App.render(); }
  static team(t) { UI.coTeam = t; App.render(); }
  static export() { UI.repMonth = CoachMonth.month(); Report.export(); }
}


/* ---------------------------------------------------------------------
   Progress – vývoj hráče pro rodiče: docházka po měsících, zápasy a góly, poznámky, které trenér zpřístupnil
   --------------------------------------------------------------------- */
class Progress {
  static months(m) {
    const by = {};
    DB.pastT.filter(e => e.tm == m.t).forEach(e => {
      const s = DB.att[e.id + '|' + m.n]; if (!s) return;                // počítají se jen tréninky se zapsanou docházkou
      const k = e.d.slice(0, 7), o = by[k] = by[k] || {p: 0, t: 0}; o.t++; if (s == 'P') o.p++;
    });
    return Object.keys(by).sort().slice(-6).map(k => ({k, ...by[k], pct: Math.round(by[k].p / by[k].t * 100)}));
  }
  static card(m) {
    const M = Progress.months(m), N = (DB.notes[m.n] || []).filter(n => n.sh).slice().reverse();
    return `<div class="card"><b>📈 Vývoj</b>
      ${M.length ? `<div class="mut" style="margin-top:4px">Docházka na tréninky po měsících</div>${Charts.bars(M.map(x => ({l: Charts.MON[+x.k.slice(5) - 1], sub: `${x.p}/${x.t}`, v: x.pct, top: x.pct + ' %', c: {g: '', y: 'y', r: 'r'}[Util.attLvl(x.pct)]})))}` : '<div class="mut" style="margin-top:4px">Docházka po měsících se ukáže, jakmile trenér zapíše první tréninky.</div>'}
      <div class="row" style="margin-top:10px"><div class="card stat"><b>${m.mp}</b><span class="mut">Zápasy</span></div><div class="card stat"><b>${m.gl}</b><span class="mut">Góly</span></div>
        <div class="card stat"><b>${m.mp ? (m.gl / m.mp).toFixed(1).replace('.', ',') : '0'}</b><span class="mut">Gólů na zápas</span></div></div>
      ${N.length ? `<div style="margin-top:10px"><b>💬 Od trenéra</b>${N.map(n => `<div class="pl"><span>${CONFIG.noteTags[n.g].slice(0, 2)} ${esc(n.x)}</span><span class="mut">${esc(n.d)}</span></div>`).join('')}</div>` : ''}</div>`;
  }
}


/* ---------------------------------------------------------------------
   KidEdit – rodič sám upraví kontakty a zdravotní údaje dítěte (trenéři dostanou upozornění)
   --------------------------------------------------------------------- */
class KidEdit {
  static card(m) {
    if (!UI.kidEdit) return `<div class="card"><div class="pay"><b>📇 Kontakty a zdraví</b><button class="chip" style="flex:none" onclick="UI.kidEdit=true;App.render()">✏️ Upravit</button></div>
      ${(m.par || []).filter(p => p.n || p.ph || p.em).map(p => `<div class="pl"><span>${esc(p.n || 'Rodič')}</span><span class="mut">${esc([p.ph, p.em].filter(Boolean).join(' · '))}</span></div>`).join('') || '<div class="mut">Kontakty nejsou vyplněné.</div>'}
      <div class="pl"><span class="mut">Alergie</span><b>${esc(m.al || '—')}</b></div><div class="pl"><span class="mut">Zdravotní omezení</span><b>${esc(m.lim || '—')}</b></div></div>`;
    const P = (m.par || []).slice(0, 3); while (P.length < 2) P.push({n: '', ph: '', em: ''});
    return `<div class="card"><b>📇 Kontakty a zdraví</b><div class="mut">Uvidí je trenéři kategorie (kvůli bezpečí dítěte na trénincích).</div>
      ${P.map((p, i) => `<div style="margin-top:8px"><b class="mut">Kontakt ${i + 1}</b><input id="ke-n-${i}" value="${esc(p.n)}" placeholder="Jméno (např. Jana Nováková – máma)" autocomplete="off">
        <div class="row"><input id="ke-ph-${i}" type="tel" value="${esc(p.ph)}" placeholder="Telefon" autocomplete="off"><input id="ke-em-${i}" type="email" value="${esc(p.em)}" placeholder="E-mail" autocomplete="off"></div></div>`).join('')}
      <label class="mut" style="margin-top:8px">Alergie<input id="ke-al" value="${esc(m.al || '')}" placeholder="např. pyl, ořechy" autocomplete="off"></label>
      <label class="mut">Zdravotní omezení<input id="ke-lim" value="${esc(m.lim || '')}" placeholder="např. astma – inhalátor v tašce" autocomplete="off"></label>
      <div class="row" style="margin-top:8px"><button class="btn" onclick="UI.kidEdit=false;App.render()">Zrušit</button><button class="btn ok" onclick="KidEdit.save('${m.id}',${P.length})">Uložit</button></div></div>`;
  }
  static async save(id, n) {
    const m = Model.byId(id), v = k => ($('#' + k).value || '').trim();
    const par = [...Array(n).keys()].map(i => ({n: v('ke-n-' + i), ph: v('ke-ph-' + i), em: v('ke-em-' + i)})).filter((p, i) => i == 0 || p.n || p.ph || p.em);
    const r = await sb.rpc('parent_update_kid', {pid: id, p_parents: par, p_allergies: v('ke-al'), p_limitations: v('ke-lim')});
    if (r.error) return Sync.toast('Údaje se nepodařilo uložit: ' + r.error.message);
    Object.assign(m, {par, al: v('ke-al'), lim: v('ke-lim')}); UI.kidEdit = false;
    Sync.toast('✔ Uloženo. Trenéři dostali upozornění.', true); App.render();
  }
}


/* ---------------------------------------------------------------------
   Tpl – šablony rychlých zpráv (chat a soukromé zprávy); každý si je upraví v Nastavení
   --------------------------------------------------------------------- */
class Tpl {
  static DEF = {p: ['Dnes dorazíme o pár minut později.', 'Dnes nemůžeme, omlouváme se.', 'Děkujeme!', 'Můžu prosím poprosit o odvoz?'],
                c: ['Trénink proběhne podle plánu.', 'Prosím o potvrzení účasti v aplikaci.', 'Dnes trénink končí o 15 minut dřív.', 'Děkuji všem za účast!']};
  static list() { return DB.tpls && DB.tpls.length ? DB.tpls : Tpl.DEF[UI.user.r == 'p' ? 'p' : 'c']; }
  static chips() { return `<div class="row" style="margin-top:6px;gap:4px">${Tpl.list().map((t, i) => `<button class="chip" style="flex:none" onclick="Tpl.use(${i})">${esc(t.length > 30 ? t.slice(0, 30) + '…' : t)}</button>`).join('')}</div>`; }
  static use(i) { const t = Tpl.list()[i], a = $('#chat-input'); if (a && t) { a.value = a.value.trim() ? a.value.trim() + ' ' + t : t; a.focus(); } }
  static card() {
    return `<div class="card"><b>⚡ Rychlé zprávy</b><div class="mut">Hotové věty pod polem pro zprávu v chatu (klepnutím je vložíte). Jedna věta na řádek.</div>
      <textarea id="tpl-edit" rows="4" style="margin-top:6px">${esc(Tpl.list().join('\n'))}</textarea>
      <button class="btn ok" style="width:100%;margin-top:6px" onclick="Tpl.save()">Uložit rychlé zprávy</button></div>`;
  }
  static async save() {
    const L = ($('#tpl-edit').value || '').split('\n').map(s => s.trim().slice(0, 200)).filter(Boolean).slice(0, 12);
    const r = await sb.from('user_prefs').upsert({user_id: UI.user.id, templates: L}, {onConflict: 'user_id'});
    if (r.error) return Settings.msg('⚠ Rychlé zprávy se nepodařilo uložit.');
    DB.tpls = L; UI.skipKeep = ['tpl-edit']; Settings.msg('✔ Rychlé zprávy uloženy.', true);
  }
}


/* ---------------------------------------------------------------------
   OfflineQ – docházka zapsaná bez internetu (na hřišti): uloží se do telefonu a odešle se, až bude spojení
   --------------------------------------------------------------------- */
class OfflineQ {
  static KEY = 'unie-offq';
  static get()  { try { return JSON.parse(localStorage.getItem(OfflineQ.KEY) || '[]'); } catch (e) { return []; } }
  static set(L) { try { localStorage.setItem(OfflineQ.KEY, JSON.stringify(L)); } catch (e) {} }
  static mine() { return OfflineQ.get().filter(x => x.uid == Sync.me); }
  static isNet(e) { return !navigator.onLine || /fetch|network|load failed|timeout|offline/i.test(String(e && (e.message || e))); }
  static push(rows) {
    const L = OfflineQ.get().filter(x => !rows.some(r => r.event_id == x.event_id && r.player_id == x.player_id));
    OfflineQ.set(L.concat(rows.map(r => Object.assign({uid: Sync.me}, r))));
  }
  /** Zapíše značky docházky; bez spojení je zařadí do fronty v telefonu. */
  static async save(rows, quiet) {                                   // quiet: překreslí jen když se změní počet čekajících značek
    const n0 = OfflineQ.mine().length;
    if (!navigator.onLine) { OfflineQ.push(rows); return quiet && OfflineQ.mine().length == n0 ? null : App.render(); }
    Sync.pending++;
    try { const r = await sb.from('attendance').upsert(rows, {onConflict: 'event_id,player_id'}); if (r.error) throw r.error; }
    catch (e) {
      if (OfflineQ.isNet(e)) OfflineQ.push(rows);
      else { Sync.toast('Docházku se nepodařilo uložit: ' + (e.message || e)); Sync.queueReload(['attendance']); }
    } finally { Sync.pending--; }
    if (!quiet || OfflineQ.mine().length != n0 || UI.toast) App.refresh();
  }
  static async flush() {
    const mine = OfflineQ.mine(); if (!mine.length || !navigator.onLine || !UI.user || OfflineQ.busy) return;
    OfflineQ.busy = true;
    try {
      const r = await sb.from('attendance').upsert(mine.map(({uid, ...x}) => x), {onConflict: 'event_id,player_id'});
      if (r.error && OfflineQ.isNet(r.error)) return;
      OfflineQ.set(OfflineQ.get().filter(x => x.uid != Sync.me));
      Sync.toast(r.error ? 'Část docházky zapsané bez internetu se nepodařilo uložit: ' + r.error.message : '✔ Docházka zapsaná bez internetu je uložena (' + mine.length + ').', !r.error);
    } finally { OfflineQ.busy = false; }
  }
  /** Po načtení docházky ze serveru znovu ukáže čekající značky (aby nezmizely). */
  static reapply() { OfflineQ.mine().forEach(x => { const m = Model.byId(x.player_id); if (m && x.state) DB.att[x.event_id + '|' + m.n] = x.state; }); }
  static badge() { const n = OfflineQ.mine().length; return n ? `<div class="warn" style="margin-top:8px">📴 ${n} ${n == 1 ? 'značka docházky čeká' : n < 5 ? 'značky docházky čekají' : 'značek docházky čeká'} na internet – ${n == 1 ? 'uloží se sama' : 'uloží se samy'}, jakmile bude spojení.</div>` : ''; }
}


/* ---------------------------------------------------------------------
   Offline – poslední načtená data se uloží v telefonu; bez internetu se aplikace otevře s nimi (jen pro čtení).
   Ukládá se jen při „Zůstat přihlášený“ a po odhlášení se smaže.
   --------------------------------------------------------------------- */
class Offline {
  static KEY = 'unie-snap';
  static save() {
    if (!authStorage.keep()) return;
    clearTimeout(Offline.t);
    Offline.t = setTimeout(() => {
      if (!UI.user || UI.offlineAt) return;
      try { localStorage.setItem(Offline.KEY, JSON.stringify({uid: Sync.me, at: Date.now(), teams: CONFIG.planner.teams, account: CONFIG.account, db: DB})); }
      catch (e) { try { localStorage.removeItem(Offline.KEY); } catch (x) {} }         // plná paměť → raději nic
    }, 1500);
  }
  static load(uid) {
    try {
      const s = JSON.parse(localStorage.getItem(Offline.KEY) || 'null');
      if (!s || s.uid != uid || !s.db || !s.db.users || !s.db.users[uid]) return false;
      Object.assign(DB, s.db); CONFIG.planner.teams = s.teams || CONFIG.planner.teams; CONFIG.account = s.account || CONFIG.account; UI.offlineAt = s.at;
      return true;
    } catch (e) { return false; }
  }
  static clear() { clearTimeout(Offline.t); try { localStorage.removeItem(Offline.KEY); } catch (e) {} }
  static banner() { return UI.offlineAt ? `<div class="warn" style="margin:0 0 10px">📴 Jste bez internetu – zobrazuji data uložená ${esc(Util.stamp(UI.offlineAt))}. Docházka se uloží později, ostatní změny teď nejdou.</div>` : ''; }
  /** Vrátil se internet: načíst čerstvá data a zapnout Realtime. */
  static async online() {
    OfflineQ.flush();
    if (!UI.offlineAt || !UI.user) return;
    try { await Sync.loadAll(); UI.offlineAt = 0; UI.user = DB.users[Sync.me] || UI.user; Sync.subscribe(); Sync.toast('✔ Jste zpět online.', true); App.render(); } catch (e) {}
  }
}
window.addEventListener('online', () => Offline.online());


/* ---------------------------------------------------------------------
   ErrLog – chyby v aplikaci se tiše zapíšou do databáze (max. 10 za spuštění), správce je vidí v Správě
   --------------------------------------------------------------------- */
class ErrLog {
  static sent = new Set(); static n = 0;
  static init() {
    window.addEventListener('error', e => { if (e.target && e.target.tagName) return; ErrLog.send(e.message, (e.filename || '').split('/').pop() + ':' + (e.lineno || '') + ':' + (e.colno || ''), e.error && e.error.stack); });
    window.addEventListener('unhandledrejection', e => ErrLog.send('Promise: ' + ((e.reason && e.reason.message) || e.reason), '', e.reason && e.reason.stack));
  }
  static send(msg, src, stack) {
    msg = String(msg || 'Neznámá chyba').slice(0, 1000);
    if (!UI.user || UI.offlineAt || ErrLog.n >= 10 || ErrLog.sent.has(msg)) return;
    ErrLog.sent.add(msg); ErrLog.n++;
    try { sb.from('client_errors').insert({message: msg, source: String(src || '').slice(0, 300), stack: String(stack || '').slice(0, 4000), ua: navigator.userAgent.slice(0, 300), version: APP_VERSION}).then(() => {}, () => {}); } catch (e) {}
  }
  static card() {
    if (UI.errs === undefined) { UI.errs = null; ErrLog.load(); }
    const L = UI.errs;
    return `<div class="card"><div class="pay"><b>🐞 Chyby v aplikaci</b>${L && L.length && UI.user.r == 'a' ? `<button class="chip" style="flex:none" onclick="ErrLog.clear()">Smazat vše</button>` : ''}</div>
      <div class="mut">Když u někoho aplikace spadne, zapíše se sem chyba (bez osobních údajů kromě jména účtu). Starší než 60 dní se mažou samy.</div>
      ${L == null ? '<div class="mut">Načítám…</div>' : L.length ? L.map(x => `<details style="margin-top:6px"><summary><span class="mut">${esc(Util.stamp(x.created_at))} · ${esc((DB.users[x.user_id] || {}).name || '—')}</span> ${esc(x.message.slice(0, 90))}</summary>
        <pre style="white-space:pre-wrap;font-size:11px;margin:6px 0 0">${esc([x.source, x.version, x.ua, x.stack].filter(Boolean).join('\n'))}</pre></details>`).join('') : '<div class="cg" style="margin-top:6px">Žádné chyby 👍</div>'}</div>`;
  }
  static async load() { const r = await sb.from('client_errors').select('*').order('id', {ascending: false}).limit(30); UI.errs = r.error ? [] : r.data; App.render(); }
  static async clear() {
    if (!confirm('Smazat všechny zapsané chyby?')) return;
    if (await Sync.write('Chyby se nepodařilo smazat', sb.from('client_errors').delete().gt('id', 0))) { UI.errs = []; App.render(); }
  }
}


/* ---------------------------------------------------------------------
   Usage – využití bezplatného tarifu Supabase (databáze 500 MB, úložiště fotek 1 GB)
   --------------------------------------------------------------------- */
class Usage {
  static mb(b) { return b >= 1e9 ? (b / 1e9).toFixed(2).replace('.', ',') + ' GB' : (b / 1e6).toFixed(1).replace('.', ',') + ' MB'; }
  static card() {
    if (UI.usage === undefined) { UI.usage = null; Usage.load(); }
    const s = UI.usage;
    const bar = (v, max, l) => { const p = Math.min(100, Math.round(v / max * 100)); return `<div class="pay" style="margin-top:8px"><span>${l}</span><b>${Usage.mb(v)} z ${Usage.mb(max)} · ${p} %</b></div>
      <div class="bar"><i style="width:${Math.max(p, 1)}%;background:var(--${p > 80 ? 'r' : p > 60 ? 'y' : 'g'})"></i></div>`; };
    return `<div class="card"><b>📈 Využití bezplatného tarifu</b>
      ${!s ? '<div class="mut">Načítám…</div>' : s.err ? `<div class="warn">${esc(s.err)}</div>` : `${bar(s.db_bytes, 500e6, '🗄 Databáze')}${bar(s.storage_bytes, 1e9, '🖼 Fotky a přílohy (' + s.storage_files + ' souborů)')}
        <div class="mut" style="margin-top:8px">${s.players} hráčů · ${s.users} účtů · ${s.events} akcí · ${s.attendance} záznamů docházky · ${s.chat} zpráv chatu · ${s.dm} soukromých zpráv · ${s.notifications} upozornění</div>
        <div class="mut" style="margin-top:6px">Přenos dat (limit 5 GB měsíčně) ukazuje Supabase → Project → Usage.</div>`}</div>`;
  }
  static async load() {
    const r = await sb.rpc('usage_stats');
    UI.usage = r.error ? {err: 'Údaje se nepodařilo načíst' + (/usage_stats|function/.test(r.error.message) ? ' – nejdřív spusťte aktualizované SQL v Supabase.' : '.')} : r.data;
    App.render();
  }
}


/* ---------------------------------------------------------------------
   Captcha – ochrana přihlášení a obnovy hesla před roboty (Cloudflare Turnstile, zdarma).
   Zapne se, až správce v Správě vloží veřejný klíč (site key) a v Supabase zapne CAPTCHA (viz README).
   --------------------------------------------------------------------- */
class Captcha {
  static key = ''; static token = ''; static wid = null; static loading = false;
  static async init() {
    try { const r = await sb.rpc('login_config'); Captcha.key = (!r.error && r.data && r.data.turnstile) || ''; } catch (e) {}
    if (Captcha.key && !UI.user) App.render();
  }
  static html() { return Captcha.key ? '<div id="ts-box" style="margin-top:10px;min-height:65px"></div>' : ''; }
  /** Po každém vykreslení přihlašovací obrazovky znovu vloží ověření (překreslení ho smaže). */
  static mount() {
    const box = document.getElementById('ts-box'); if (!box || !Captcha.key) return;
    if (window.turnstile) { Captcha.token = ''; Captcha.wid = turnstile.render(box, {sitekey: Captcha.key, theme: 'dark', language: 'cs', callback: t => Captcha.token = t, 'expired-callback': () => Captcha.token = ''}); return; }
    if (Captcha.loading) return;
    Captcha.loading = true;
    const s = document.createElement('script'); s.src = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit'; s.async = true; s.dataset.optional = '1';
    s.onload = () => { Captcha.loading = false; Captcha.mount(); };
    s.onerror = () => { Captcha.loading = false; };
    document.head.appendChild(s);
  }
  static need() { if (!Captcha.key || Captcha.token) return false; UI.authMsg = 'Potvrďte prosím ověření „nejsem robot“.'; return true; }
  static opts() { return Captcha.key ? {captchaToken: Captcha.token} : {}; }
  static reset() { Captcha.token = ''; try { if (window.turnstile && Captcha.wid != null) turnstile.reset(Captcha.wid); } catch (e) {} }
  static adminCard() {
    return `<div class="card"><b>🛡 Ochrana přihlášení (Cloudflare Turnstile)</b>
      <div class="mut">Zdarma. Na přihlášení se objeví ověření „nejsem robot“. Postup je v README (sekce Ochrana přihlášení): nejdřív sem vložte <b>Site key</b>, potom v Supabase zapněte CAPTCHA se <b>Secret key</b>. Prázdné = vypnuto.</div>
      <div class="row" style="margin-top:6px"><input id="ad-ts" value="${esc(DB.settings.turnstile_sitekey || '')}" placeholder="0x4AAAAAAA…" autocomplete="off"><button class="btn ok" style="flex:none" onclick="Captcha.save()">Uložit</button></div></div>`;
  }
  static async save() {
    const v = ($('#ad-ts').value || '').trim();
    if (v && !/^[0-9A-Za-z_-]{10,80}$/.test(v)) return Admin.msg('⚠ Klíč nevypadá správně (zkopírujte Site key z Cloudflare).');
    const { error } = await sb.from('settings').upsert({key: 'turnstile_sitekey', value: v}, {onConflict: 'key'});
    if (error) return Admin.msg('⚠ ' + error.message);
    DB.settings.turnstile_sitekey = v; Captcha.key = v; Admin.msg(v ? '✔ Klíč uložen. Teď zapněte CAPTCHA v Supabase (viz README).' : '✔ Ochrana vypnuta – nezapomeňte ji vypnout i v Supabase.', true);
  }
}


/* ---------------------------------------------------------------------
   Week – přepínání týdnů ‹ › v Přehledu (rodič), Trénincích a Zápasech (trenér).
   Výchozí je aktuální týden Po–Ne; dopředu i dozadu lze až 4 týdny.
   --------------------------------------------------------------------- */
class Week {
  static MAX = 4;                           // nejvýš 4 týdny dopředu
  static MIN = -4;                          // nejvýš 4 týdny dozadu
  static TABS = ['cal', 'att', 'ev'];       // záložky s přepínačem; jinde se aplikace vrátí na aktuální týden
  static seq = 0;
  static label(n) { return n == 0 ? 'Tento týden' : n == 1 ? 'Příští týden' : n == -1 ? 'Minulý týden' : n < 0 ? `Před ${-n} týdny` : `Za ${n} ${n < 5 ? 'týdny' : 'týdnů'}`; }
  /** Lišta ‹ Tento týden 16. 11. – 22. 11. › (+ návrat na aktuální týden). */
  static bar() {
    const n = UI.wk, a = Util.dayDate(0), b = Util.dayDate(6), f = x => `${x.getDate()}. ${x.getMonth() + 1}.`;
    return `<div class="wknav"><button class="ib" ${n <= Week.MIN ? 'disabled' : ''} onclick="Week.go(${n - 1})" aria-label="Předchozí týden">‹</button>
      <div class="wkt"><b>${Week.label(n)}</b><span>${f(a)} – ${f(b)}</span></div>
      <button class="ib" ${n >= Week.MAX ? 'disabled' : ''} onclick="Week.go(${n + 1})" aria-label="Další týden">›</button></div>
      ${n ? '<button class="chip wkback" onclick="Week.go(0)">↩ Zpět na tento týden</button>' : ''}`;
  }
  /** Místo prázdného seznamu při načítání týdne. */
  static empty() { return UI.wkBusy ? '<div class="card mut">⏳ Načítám týden…</div>' : ''; }
  /** Přepne na týden n (0 = aktuální, záporné = minulé) a načte jeho tréninky a zápasy. */
  static async go(n) {
    n = Math.max(Week.MIN, Math.min(Week.MAX, n));
    if (n == UI.wk && !UI.wkBusy) return;
    const my = ++Week.seq, back = {wk: UI.wk, ev: DB.events, ep: DB.eplans};
    UI.wk = n; UI.wkBusy = true; UI.attEvent = 0; UI.matchEvent = 0; UI.nomEvent = 0; UI.meetEdit = 0;
    DB.events = []; App.render();
    try { await Promise.all([Sync.loaders.events(), Sync.loaders.eplans()]); }
    catch (e) {
      if (my != Week.seq) return;
      Object.assign(UI, {wk: back.wk, wkBusy: false}); DB.events = back.ev; DB.eplans = back.ep;   // bez internetu zůstane původní týden
      return Sync.toast('Týden se nepodařilo načíst – zkontrolujte připojení.');
    }
    if (my != Week.seq) return;
    UI.wkBusy = false; App.render();
  }
}


/* ---------------------------------------------------------------------
   Health – zdravotní prohlášení rodiče (čestné prohlášení o zdravotní způsobilosti dítěte), podepsané online.
   Rodič: přečte text, zaškrtne souhlasy, napíše celé jméno a podepíše se prstem / myší. Platí 1 rok.
   Trenér kategorie a vedení: u hráče vidí stav (podepsáno do…, chybí, vypršelo, odvoláno) a stáhnou PDF.
   Znění je v databázi (health_decl_text, po verzích), podpisy v health_declarations; zápis jen přes funkce v schema.sql.
   --------------------------------------------------------------------- */
class Health {
  static SOON = 30;                                                   // kolik dní před koncem platnosti upozornit na obnovení
  static on() { return !!DB.hdOn; }                                   // tabulka v databázi už je (schema.sql spuštěno)
  static rows(id) { return (DB.hd && DB.hd[id]) || []; }
  static fmt(iso) { const [y, m, d] = String(iso || '').slice(0, 10).split('-').map(Number); return y ? `${d}. ${m}. ${y}` : '—'; }
  static fmtTs(ts) { const x = new Date(ts); return isNaN(x) ? '—' : `${x.getDate()}. ${x.getMonth() + 1}. ${x.getFullYear()} ${String(x.getHours()).padStart(2, '0')}:${String(x.getMinutes()).padStart(2, '0')}`; }

  /** Stav prohlášení hráče podle posledního podpisu: ok · soon (brzy vyprší) · exp (vypršelo) · rev (odvoláno) · none (chybí). */
  static status(m) {
    const r = m && Health.rows(m.id)[0];
    if (!r) return {k: 'none'};
    if (r.revoked_at) return {k: 'rev', r};
    const left = Math.round((new Date(r.valid_until + 'T23:59:59') - new Date()) / 864e5);
    return {k: left < 0 ? 'exp' : left <= Health.SOON ? 'soon' : 'ok', r, left};
  }
  static valid(m) { return ['ok', 'soon'].includes(Health.status(m).k); }
  static pill(m) {
    const s = Health.status(m), d = s.r ? Health.fmt(s.r.valid_until) : '';
    const [c, t] = {ok: ['ok', 'Podepsáno · platí do ' + d], soon: ['wa', 'Brzy vyprší · ' + d], exp: ['no', 'Vypršelo ' + d], rev: ['no', 'Souhlas odvolán'], none: ['no', 'Chybí']}[s.k];
    return `<span class="pill ${c}">${esc(t)}</span>`;
  }

  // ===== rodič =====
  /** Upozornění nahoře na Přehledu: chybí / brzy vyprší prohlášení u některého dítěte. */
  static banner() {
    if (!Health.on() || !DB.hdText) return '';
    const L = (UI.user.kids || []).map(k => Model.member(k)).filter(Boolean).map(m => [m, Health.status(m)]).filter(([, s]) => s.k != 'ok');
    if (!L.length) return '';
    return `<div class="card" style="border-color:var(--r)">${L.map(([m, s]) => `<div class="pay"><span>🩺 <b>${esc(m.full || m.n)}</b>: ${s.k == 'soon' ? 'zdravotní prohlášení vyprší ' + esc(Health.fmt(s.r.valid_until)) : s.k == 'exp' ? 'zdravotní prohlášení vypršelo' : 'chybí zdravotní prohlášení'}</span>
      <button class="btn ok" style="flex:none" onclick="Health.open('${m.id}')">${s.k == 'soon' ? 'Obnovit' : 'Podepsat'}</button></div>`).join('')}
      <div class="mut" style="margin-top:6px">Potvrzujete v něm, že dítě zvládne tréninky a zápasy a že trenéři vědí o jeho zdravotních potížích. Zabere to minutu.</div></div>`;
  }
  /** Karta u dítěte (záložka Hráč a Dokumenty & platby). */
  static card(m) {
    if (!Health.on() || !m) return '';
    const s = Health.status(m), r = s.r;
    return `<div class="card"><div class="pay"><b>🩺 Zdravotní prohlášení</b>${Health.pill(m)}</div>
      ${r && !r.revoked_at ? `<div class="mut">Podepsal(a) ${esc(r.signer_name)} ${esc(Health.fmtTs(r.signed_at))}</div>` : `<div class="mut">Čestné prohlášení, že ${esc(m.full || m.n)} zvládne tréninkovou a zápasovou zátěž a že jste trenérům sdělili jeho zdravotní potíže. Podepisuje se tady v aplikaci a platí rok.</div>`}
      <div class="row" style="margin-top:8px;flex-wrap:wrap">
        ${s.k != 'ok' ? `<button class="btn ok" onclick="Health.open('${m.id}')">✍️ ${s.k == 'soon' ? 'Obnovit' : 'Přečíst a podepsat'}</button>` : ''}
        ${r && !r.revoked_at ? `<button class="btn" onclick="Health.pdf(${r.id})">📄 Zobrazit / PDF</button>` : ''}</div>
      ${r && !r.revoked_at ? (UI.hdRevoke == r.id
        ? `<div class="warn">Opravdu odvolat souhlas? Prohlášení přestane platit a trenéři to uvidí.<div class="row" style="margin-top:6px"><button class="btn" onclick="UI.hdRevoke=0;App.render()">Ne</button><button class="btn no" onclick="Health.revoke(${r.id})">Ano, odvolat</button></div></div>`
        : `<button class="chip" style="margin-top:8px" onclick="UI.hdRevoke=${r.id};App.render()">Odvolat souhlas</button>`) : ''}</div>`;
  }
  static open(id) {
    if (!DB.hdText) return Sync.toast('Text prohlášení se nepodařilo načíst. Zkuste to prosím za chvíli.');
    Object.assign(UI, {hdSign: id, hdSig: '', hdMsg: '', hdBusy: false}); App.render();
  }
  static close() { if (UI.hdBusy) return; UI.hdSign = ''; UI.hdSig = ''; UI.hdMsg = ''; App.render(); }
  /** Text prohlášení: odstavce oddělené prázdným řádkem. */
  static body(t) { return String(t || '').split(/\n\s*\n/).map(p => `<p>${esc(p.trim())}</p>`).join(''); }

  /** Okno s textem a podpisem. */
  static modal() {
    const m = Model.byId(UI.hdSign), T = DB.hdText;
    if (!m || !T) return '';
    const last = Health.rows(m.id)[0] || {}, chk = (id, t) => `<label style="display:flex;gap:8px;align-items:flex-start;margin:8px 0"><input id="${id}" type="checkbox" style="width:auto;margin-top:3px"> <span>${t}</span></label>`;
    return `<div class="mo"><div class="card hdm">
      <b>🩺 ${esc(T.title)}</b>
      <div class="pl"><span class="mut">Dítě</span><b>${esc(m.full || m.n)}${m.by ? ', ročník ' + esc(m.by) : ''} · ${esc(m.t)}</b></div>
      <div class="pl"><span class="mut">Klub</span><b>${CLUB}</b></div>
      <div class="hdt">${Health.body(T.body)}</div>
      <label class="mut">Alergie (nepovinné)<input id="hd-al" value="${esc(m.al || '')}" placeholder="např. pyl, ořechy, včelí bodnutí" maxlength="500" autocomplete="off"></label>
      <label class="mut">Pravidelně užívané léky (nepovinné)<input id="hd-med" value="${esc(last.medication || '')}" placeholder="např. inhalátor při astmatu" maxlength="500" autocomplete="off"></label>
      <div class="mut">Diagnózy sem nepište – stačí, co trenér potřebuje vědět. Alergie se uloží i do údajů hráče.</div>
      ${chk('hd-ok', 'Přečetl(a) jsem celé prohlášení, údaje jsou pravdivé a s prohlášením souhlasím. <b>(povinné)</b>')}
      ${chk('hd-gdpr', 'Výslovně souhlasím se zpracováním údajů o zdravotním stavu dítěte podle bodu 8. <b>(povinné)</b>')}
      <label class="mut">Vaše celé jméno (zákonný zástupce)<input id="hd-name" value="${esc(UI.user.name || '')}" maxlength="120" autocomplete="name"></label>
      <div class="pay" style="margin-top:8px"><span class="mut">Podpis prstem nebo myší</span><button class="chip" style="flex:none" onclick="Health.clearSig()">Smazat podpis</button></div>
      <canvas id="hd-sig" class="hdsig"></canvas>
      ${UI.hdMsg ? `<div class="warn">${esc(UI.hdMsg)}</div>` : ''}
      <div class="row" style="margin-top:10px"><button class="btn" onclick="Health.close()">Zrušit</button>
        <button class="btn ok" onclick="Health.sign()" ${UI.hdBusy ? 'disabled' : ''}>${UI.hdBusy ? 'Ukládám…' : '✍️ Podepsat'}</button></div>
      <div class="mut" style="margin-top:6px">Uloží se jméno, datum a čas, váš účet, verze textu (${esc(T.version)}), podpis a IP adresa. Prohlášení si pak můžete stáhnout jako PDF.</div></div></div>`;
  }

  /** Po vykreslení: kreslení podpisu na plátno (podpis přežije překreslení stránky – drží se v UI.hdSig). */
  static mount(root) {
    const c = root.querySelector('#hd-sig'); if (!c) return;
    const dpr = window.devicePixelRatio || 1, w = c.clientWidth || 300, h = c.clientHeight || 160;
    c.width = Math.round(w * dpr); c.height = Math.round(h * dpr);
    const x = c.getContext('2d');
    x.lineWidth = 2.4 * dpr; x.lineCap = 'round'; x.lineJoin = 'round'; x.strokeStyle = '#10162a';
    if (UI.hdSig) { const img = new Image(); img.onload = () => x.drawImage(img, 0, 0, c.width, c.height); img.src = UI.hdSig; }
    let last = null;
    const pt = e => { const b = c.getBoundingClientRect(); return [(e.clientX - b.left) * c.width / b.width, (e.clientY - b.top) * c.height / b.height]; };
    c.onpointerdown = e => { e.preventDefault(); c.setPointerCapture(e.pointerId); if (UI.hdMsg) { UI.hdMsg = ''; const wn = c.parentNode.querySelector('.warn'); if (wn) wn.remove(); } last = pt(e); x.beginPath(); x.arc(last[0], last[1], x.lineWidth / 2, 0, 7); x.fillStyle = x.strokeStyle; x.fill(); UI.hdInk = (UI.hdInk || 0) + 1; };
    c.onpointermove = e => { if (!last) return; e.preventDefault(); const p = pt(e); x.beginPath(); x.moveTo(last[0], last[1]); x.lineTo(p[0], p[1]); x.stroke(); last = p; UI.hdInk++; };
    c.onpointerup = c.onpointercancel = () => { if (!last) return; last = null; UI.hdSig = c.toDataURL('image/png'); };
  }
  static clearSig() {
    UI.hdSig = ''; UI.hdInk = 0;
    const c = $('#hd-sig'); if (c) c.getContext('2d').clearRect(0, 0, c.width, c.height);
  }
  /** Podpis zmenšený na max. 600 px šířky (menší soubor v databázi). */
  static sigData() {
    const c = $('#hd-sig'); if (!c || !UI.hdSig) return '';
    const k = Math.min(1, 600 / c.width), o = document.createElement('canvas');
    o.width = Math.round(c.width * k); o.height = Math.round(c.height * k);
    o.getContext('2d').drawImage(c, 0, 0, o.width, o.height);
    return o.toDataURL('image/png');
  }
  static msg(t) { UI.hdMsg = t; App.render(); }

  static async sign() {
    if (UI.hdBusy) return;
    const m = Model.byId(UI.hdSign), v = id => (($('#' + id) || {}).value || '').trim(), name = v('hd-name');
    if (!$('#hd-ok').checked) return Health.msg('Zaškrtněte, že s prohlášením souhlasíte.');
    if (!$('#hd-gdpr').checked) return Health.msg('Bez souhlasu se zpracováním zdravotních údajů nelze prohlášení podepsat.');
    if (!/\S+\s+\S+/.test(name)) return Health.msg('Napište své celé jméno (jméno a příjmení).');
    if (!UI.hdSig || (UI.hdInk || 0) < 8) return Health.msg('Podepište se prosím do rámečku prstem nebo myší.');
    const sig = Health.sigData();
    UI.hdBusy = true; UI.hdMsg = ''; App.render();
    const r = await sb.rpc('sign_health_declaration', {pid: m.id, p_version: DB.hdText.version, p_name: name, p_allergies: v('hd-al'), p_medication: v('hd-med'), p_signature: sig});
    UI.hdBusy = false;
    if (r.error) return Health.msg('Prohlášení se nepodařilo uložit: ' + r.error.message);
    UI.hdSign = ''; UI.hdSig = ''; UI.hdInk = 0; UI.skipKeep = ['hd-al', 'hd-med', 'hd-ok', 'hd-gdpr', 'hd-name'];
    await Promise.all([Sync.loaders.health(), Sync.loaders.players()]);
    Sync.toast('✔ Zdravotní prohlášení podepsáno. Platí do ' + Health.fmt(Health.rows(m.id)[0] && Health.rows(m.id)[0].valid_until) + '.', true);
    App.render();
  }
  static async revoke(id) {
    UI.hdRevoke = 0;
    if (!(await Sync.write('Souhlas se nepodařilo odvolat', sb.rpc('revoke_health_declaration', {p_id: id})))) return;
    await Sync.loaders.health(); Sync.toast('✔ Souhlas odvolán. Trenéři dostali upozornění.', true); App.render();
  }

  // ===== trenér a vedení =====
  /** Karta v detailu hráče. */
  static coachCard(m) {
    if (!Health.on()) return '';
    const s = Health.status(m), r = s.r, n = Health.rows(m.id).length;
    return `<div class="card"><div class="pay"><b>🩺 Zdravotní prohlášení rodiče</b>${Health.pill(m)}</div>
      ${r ? `<div class="mut">Podepsal(a) ${esc(r.signer_name)} ${esc(Health.fmtTs(r.signed_at))}${r.revoked_at ? ' · souhlas odvolán ' + esc(Health.fmtTs(r.revoked_at)) : ''}</div>
        <div class="pl"><span class="mut">Alergie</span><b>${esc(r.allergies || '—')}</b></div><div class="pl"><span class="mut">Léky</span><b>${esc(r.medication || '—')}</b></div>
        <div class="row" style="margin-top:8px"><button class="btn" onclick="Health.pdf(${r.id})">📄 PDF prohlášení</button></div>
        ${n > 1 ? `<div class="mut" style="margin-top:6px">Starší podpisy: ${Health.rows(m.id).slice(1).map(x => `<a href="#" onclick="Health.pdf(${x.id});return false">${esc(Health.fmt(x.signed_at))}</a>`).join(', ')}</div>` : ''}`
        : '<div class="mut">Rodič prohlášení zatím nepodepsal. V aplikaci ho uvidí po přihlášení na Přehledu.</div>'}</div>`;
  }
  /** Souhrn pro seznam hráčů: kolik má platné prohlášení. */
  static count(L) { return Health.on() ? L.filter(Health.valid).length : -1; }

  /** PDF: otevře okno s prohlášením připraveným k tisku (v tisku zvolte „Uložit jako PDF“). */
  static async pdf(id) {
    const w = window.open('', '_blank');                                // otevřít hned (po čekání by ho prohlížeč zablokoval)
    if (w) w.document.write('<p style="font:15px system-ui;padding:20px">Načítám prohlášení…</p>');
    const d = await sb.from('health_declarations').select('*').eq('id', id).maybeSingle();
    const t = d.data ? await sb.from('health_decl_text').select('*').eq('version', d.data.version).maybeSingle() : {};
    if (d.error || !d.data || !t.data) { if (w) w.close(); return Sync.toast('Prohlášení se nepodařilo načíst.'); }
    const r = d.data, T = t.data, m = Model.byId(r.player_id) || {}, acc = DB.users && DB.users[r.parent_id];
    const row = (l, v) => `<tr><th>${l}</th><td>${v}</td></tr>`;
    const title = `Zdravotni prohlaseni - ${m.full || m.n || ''} - ${String(r.signed_at).slice(0, 10)}`;
    const html = `<!DOCTYPE html><html lang="cs"><head><meta charset="utf-8"><title>${esc(title)}</title><meta name="viewport" content="width=device-width,initial-scale=1">
      <style>body{font:12.5px/1.5 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;color:#111;max-width:760px;margin:24px auto;padding:0 18px}
      h1{font-size:18px;margin:0 0 4px}.club{display:flex;gap:10px;align-items:center;margin-bottom:14px}.club img{width:44px;height:44px}
      table{border-collapse:collapse;width:100%;margin:10px 0}th,td{text-align:left;border:1px solid #ccc;padding:5px 8px;vertical-align:top}th{width:34%;background:#f4f4f4;font-weight:600}
      p{margin:0 0 8px;text-align:justify}.sig{border:1px solid #ccc;border-radius:6px;max-width:320px;width:100%;background:#fff}.mut{color:#555;font-size:11px}
      .rev{border:2px solid #c00;color:#c00;padding:8px;font-weight:700;margin:10px 0}@media print{.np{display:none}body{margin:0}}</style></head><body>
      <div class="np" style="margin-bottom:12px"><button onclick="print()" style="font-size:15px;padding:8px 14px">🖨 Tisk / Uložit jako PDF</button></div>
      <div class="club"><img src="${LOGO}" alt=""><div><b>${CLUB}</b><div class="mut">Zdravotní prohlášení podepsané elektronicky v klubové aplikaci</div></div></div>
      <h1>${esc(T.title)}</h1>
      ${r.revoked_at ? `<div class="rev">Souhlas byl odvolán ${esc(Health.fmtTs(r.revoked_at))} – prohlášení od té doby neplatí.</div>` : ''}
      <table>${row('Dítě', esc(m.full || m.n || '—') + (m.by ? ', ročník ' + esc(m.by) : ''))}${row('Kategorie', esc(m.t || '—'))}
        ${row('Zákonný zástupce (podepsal)', esc(r.signer_name))}${acc ? row('Účet v aplikaci', esc(acc.name) + (acc.email ? ' (' + esc(acc.email) + ')' : '')) : ''}
        ${row('Alergie', esc(r.allergies || 'neuvedeny'))}${row('Pravidelně užívané léky', esc(r.medication || 'neuvedeny'))}</table>
      ${Health.body(T.body)}
      <table>${row('Souhlas s prohlášením', '✔ zaškrtnuto')}${row('Výslovný souhlas se zpracováním zdravotních údajů (bod 8)', '✔ zaškrtnuto')}
        ${row('Podepsáno', esc(Health.fmtTs(r.signed_at)))}${row('Platí do', esc(Health.fmt(r.valid_until)))}
        ${row('Podpis', `<img class="sig" src="${esc(r.signature)}" alt="podpis">`)}</table>
      <div class="mut">Technické údaje: záznam č. ${esc(r.id)} · verze textu ${esc(r.version)} · IP ${esc(r.ip || 'nezjištěna')} · zařízení ${esc(r.user_agent || 'nezjištěno')} · vytištěno ${esc(Health.fmtTs(new Date()))}</div>
      </body></html>`;
    if (w) { w.document.open(); w.document.write(html); w.document.close(); }
    else { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([html], {type: 'text/html'})); a.download = title + '.html'; a.click(); }
  }
}
