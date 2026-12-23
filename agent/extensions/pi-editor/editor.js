function mountPiEditor(token, revision) {
  if (document.querySelector('[data-pi-editor]')) return;
  // Minislides marks the body and assigns numeric IDs before this deferred script runs.
  const deck = !!document.querySelector('body.loaded[data-slide-id] > section[id="1"]');
  const host = document.createElement('div');
  host.dataset.piEditor = '';
  const root = host.attachShadow({ mode: 'open' });
  root.innerHTML = `
    <style>
      :host {
        all: initial;
        position: fixed;
        z-index: 2147483647;
        inset: auto 12px 12px auto;
        max-inline-size: calc(100vw - 24px);
        font: 14px/1.4 system-ui, sans-serif;
        color-scheme: light dark;
        color: CanvasText;
      }
      details { background: Canvas; border: 1px solid GrayText; border-radius: 8px; padding: 10px; }
      details[open] { inline-size: min(320px, calc(100vw - 46px)); max-block-size: 65vh; overflow: auto; }
      summary { cursor: pointer; font-weight: bold; }
      form > * { margin-block: 8px; }
      label, textarea { display: block; }
      textarea { box-sizing: border-box; inline-size: 100%; font: inherit; }
      button { font: inherit; }
      ul { padding-inline-start: 18px; overflow-wrap: anywhere; }
      [data-pick][aria-pressed="true"] { outline: 2px solid Highlight; }
    </style>
    <details>
      <summary>Edit page with Pi</summary>
      <form>
        <label>What should Pi change?
          <textarea rows="3" maxlength="4000" required></textarea>
        </label>
        <div>
          <button type="button" data-pick aria-pressed="false">Select elements</button>
          <button type="button" data-clear>Clear selection</button>
        </div>
        <ul aria-label="Selected elements" hidden></ul>
        <button type="submit">Send to Pi</button>
        <p role="status" aria-live="polite"></p>
      </form>
    </details>`;
  document.body.append(host);
  const marks = document.createElement('style');
  marks.textContent = '[data-pi-edit-selected] { outline: 3px solid #1675dd !important; outline-offset: -3px !important; }';
  document.head.append(marks);

  const details = root.querySelector('details');
  const summary = root.querySelector('summary');
  const form = root.querySelector('form');
  const textarea = root.querySelector('textarea');
  const pick = root.querySelector('[data-pick]');
  const clear = root.querySelector('[data-clear]');
  const list = root.querySelector('ul');
  const send = root.querySelector('[type="submit"]');
  const status = root.querySelector('[role="status"]');
  const selected = new Set();
  let picking = false;

  const activeSlide = () => deck ? document.querySelector('body > section:target') : null;

  function selector(element) {
    const parts = [];
    for (let el = element; el && el !== document.body; el = el.parentElement) {
      if (el.id) {
        parts.unshift(`#${CSS.escape(el.id)}`);
        break;
      }
      let nth = 1;
      for (let sibling = el.previousElementSibling; sibling; sibling = sibling.previousElementSibling) {
        if (sibling.localName === el.localName) nth++;
      }
      parts.unshift(`${CSS.escape(el.localName)}:nth-of-type(${nth})`);
    }
    return parts.join(' > ');
  }

  function showSelection() {
    list.replaceChildren(...Array.from(selected, el => {
      const li = document.createElement('li');
      li.textContent = selector(el);
      return li;
    }));
    list.hidden = selected.size === 0;
    clear.disabled = selected.size === 0;
  }

  function clearSelection() {
    for (const el of selected) el.removeAttribute('data-pi-edit-selected');
    selected.clear();
    showSelection();
  }

  function setPicking(value) {
    picking = value;
    pick.setAttribute('aria-pressed', String(value));
    pick.textContent = value ? 'Done selecting' : 'Select elements';
  }

  function updateSlide() {
    const slide = activeSlide();
    summary.textContent = deck ? `Edit slide${slide ? ` #${slide.id}` : ''} with Pi` : 'Edit page with Pi';
  }

  clearSelection();
  updateSlide();
  clear.addEventListener('click', clearSelection);
  pick.addEventListener('click', () => {
    setPicking(!picking);
    status.textContent = picking ? 'Click elements to select or deselect them.' : '';
  });
  details.addEventListener('toggle', () => { if (!details.open) setPicking(false); });
  if (deck) {
    window.addEventListener('hashchange', () => {
      clearSelection();
      setPicking(false);
      updateSlide();
    });
    // Minislides listens on window; don't let editing keys turn or hide slides.
    host.addEventListener('keydown', event => {
      if (details.open || event.key === ' ') event.stopPropagation();
    });
  }
  window.addEventListener('click', event => {
    if (!picking || event.target === host || !(event.target instanceof Element)) return;
    const el = event.target;
    if (el === document.body || !document.body.contains(el) || (deck && !activeSlide()?.contains(el))) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    if (selected.delete(el)) el.removeAttribute('data-pi-edit-selected');
    else if (selected.size < 8) {
      if (selector(el).length > 500) {
        status.textContent = 'This element has a long selector. Add an HTML id or select its parent.';
        return;
      }
      selected.add(el);
      el.setAttribute('data-pi-edit-selected', '');
    } else {
      status.textContent = 'Select up to eight elements.';
      return;
    }
    showSelection();
    status.textContent = `${selected.size} selected.`;
  }, { capture: true });

  form.addEventListener('submit', async event => {
    event.preventDefault();
    const request = textarea.value.trim();
    if (!request || send.disabled) return;
    const slide = activeSlide();
    if (deck && !slide) {
      status.textContent = 'Open a slide first.';
      return;
    }
    send.disabled = true;
    setPicking(false);
    status.textContent = 'Sending to Pi…';
    try {
      const response = await fetch(new URL('/__pi_edit', location.origin), {
        method: 'POST',
        redirect: 'error',
        headers: { 'Content-Type': 'application/json', 'X-Pi-Preview': token },
        body: JSON.stringify({
          page: location.pathname,
          request,
          slide: slide ? { number: slide.id, id: (slide.dataset.id || '').slice(0, 160) } : null,
          elements: Array.from(selected).filter(el => el.isConnected && (!slide || slide.contains(el))).map(selector),
        }),
      });
      status.textContent = await response.text();
      if (response.ok) {
        if (textarea.value.trim() === request) textarea.value = '';
        clearSelection();
      }
    } catch {
      status.textContent = 'Could not reach Pi. Restart the preview and try again.';
    } finally {
      send.disabled = false;
    }
  });

  async function checkForChanges() {
    try {
      const response = await fetch(new URL('/__pi_reload', location.origin), {
        headers: { 'X-Pi-Preview': token },
        redirect: 'error',
      });
      if (response.status === 403) return;
      if (response.ok && (await response.text()) !== revision
          && !send.disabled && !picking && selected.size === 0 && !textarea.value.trim()) {
        location.reload();
        return;
      }
    } catch {
      // The preview may be temporarily unavailable.
    }
    setTimeout(checkForChanges, 1000);
  }

  setTimeout(checkForChanges, 1000);
}
