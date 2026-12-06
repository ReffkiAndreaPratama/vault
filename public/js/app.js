/* Vault - logika */
(function () {
  'use strict';

  const state = { entries: [] };
  const $ = (sel) => document.querySelector(sel);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));

  let toastTimer = null;
  function toast(message, isError) {
    const el = $('#toast');
    el.textContent = message;
    el.classList.toggle('error', !!isError);
    el.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 2400);
  }

  async function api(url, opts) {
    const res = await fetch(url, opts);
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.message || 'HTTP ' + res.status);
    return data;
  }

  const pin = () => $('#pinInput').value;

  async function loadEntries() {
    const target = $('#entries');
    try {
      const data = await api('/api/entries');
      state.entries = data.entries || [];
      if (!state.entries.length) {
        target.innerHTML = '<p class="empty">Belum ada rahasia tersimpan.</p>';
        return;
      }
      target.innerHTML = state.entries.map((e) => `
        <div class="entry" data-id="${esc(e.id)}">
          <div class="head">
            <span class="title">${esc(e.title)}</span>
            <span class="meta">${esc(e.created || '')}</span>
          </div>
          ${e.username ? `<span class="meta">user: ${esc(e.username)}</span>` : ''}
          ${e.note ? `<span class="meta">${esc(e.note)}</span>` : ''}
          <span class="secret"></span>
          <div class="actions">
            <button class="btn btn-small" data-reveal="${esc(e.id)}">Lihat</button>
            <button class="btn btn-small btn-ghost" data-copy="${esc(e.id)}">Salin</button>
            <button class="btn btn-small btn-danger" data-del="${esc(e.id)}">Hapus</button>
          </div>
        </div>`).join('');

      target.querySelectorAll('[data-reveal]').forEach((btn) => btn.addEventListener('click', () => reveal(btn.dataset.reveal)));
      target.querySelectorAll('[data-copy]').forEach((btn) => btn.addEventListener('click', () => copyEntry(btn.dataset.copy)));
      target.querySelectorAll('[data-del]').forEach((btn) => btn.addEventListener('click', () => deleteEntry(btn.dataset.del)));
    } catch (err) {
      target.innerHTML = '<p class="empty">Gagal memuat.</p>';
    }
  }

  async function getSecret(id) {
    if (!pin()) { toast('Isi PIN dulu', true); return null; }
    const data = await api('/api/entries/reveal', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ pin: pin(), id }),
    });
    return data.secret;
  }

  async function reveal(id) {
    try {
      const secret = await getSecret(id);
      if (secret == null) return;
      const box = document.querySelector(`[data-id="${id}"] .secret`);
      if (box) { box.textContent = secret; box.classList.add('shown'); }
    } catch (err) {
      toast(err.message, true);
    }
  }

  async function copyEntry(id) {
    try {
      const secret = await getSecret(id);
      if (secret == null) return;
      await navigator.clipboard.writeText(secret);
      toast('Disalin ke clipboard');
    } catch (err) {
      toast(err.message, true);
    }
  }

  async function deleteEntry(id) {
    if (!pin()) { toast('Isi PIN dulu', true); return; }
    if (!confirm('Hapus rahasia ini permanen?')) return;
    try {
      await api('/api/entries?id=' + encodeURIComponent(id) + '&pin=' + encodeURIComponent(pin()), { method: 'DELETE' });
      toast('Dihapus');
      loadEntries();
    } catch (err) {
      toast(err.message, true);
    }
  }

  $('#addBtn').addEventListener('click', async () => {
    if (!pin()) { toast('Isi PIN dulu', true); return; }
    const payload = {
      pin: pin(),
      title: $('#titleInput').value.trim(),
      username: $('#userInput').value.trim(),
      note: $('#noteInput').value.trim(),
      secret: $('#secretInput').value,
    };
    if (!payload.title || !payload.secret) { toast('Judul dan rahasia wajib diisi', true); return; }
    try {
      await api('/api/entries', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      toast('Tersimpan terenkripsi');
      ['#titleInput', '#userInput', '#noteInput', '#secretInput'].forEach((s) => { $(s).value = ''; });
      loadEntries();
    } catch (err) {
      toast(err.message, true);
    }
  });

  $('#refreshBtn').addEventListener('click', loadEntries);
  $('#pinToggle').addEventListener('click', () => {
    const input = $('#pinInput');
    input.type = input.type === 'password' ? 'text' : 'password';
    $('#pinToggle').textContent = input.type === 'password' ? 'Lihat' : 'Sembunyikan';
  });

  function tickClock() {
    const now = new Date();
    $('#clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  tickClock();
  setInterval(tickClock, 15000);
  loadEntries();
})();
