# Edit a local preview with Pi

The HTML file is the source of truth. `/web-preview` adds the editor and live reload to the local browser response without changing any source files. Publish the original site files as-is. If you used a previous version, remove its `__pi_edit.js` script tag or comment from your HTML once.

The preview detects minislides automatically. A short, unique `data-id` on each slide (e.g. `<section data-id="conclusion">`) and meaningful HTML `id` values on elements help Pi locate the source. Minislides still owns its numeric navigation IDs.

## Start a preview

Pi loads the bundled [pi-editor extension](../../../../extensions/pi-editor/) from `~/.pi/agent/extensions/` automatically. Start Pi in the site project, or run `/reload` if Pi is already open. The same extension supplies the [visual question tool](visual-questions.md); no package installation is required.

1. In that Pi, run `/web-preview path/to/index.html` (defaults to `index.html`). Open the printed `http://127.0.0.1:…` URL, not `file://`. The preview serves the file's directory and browser assets beneath it; choose a file at the public site root if other pages need shared assets. Saving the original HTML, CSS, or JS in your text editor also reloads the preview. Editing the DOM in DevTools does not save changes to disk.
2. Open **Edit page with Pi** or **Edit slide #… with Pi**. Describe the change. For element-specific feedback, click **Select elements**, then click page elements to mark or unmark them. Click **Done selecting** when finished. A new slide clears the previous picks.
3. Click **Send to Pi**. The request goes to the same session, with the source path, current slide (if any), and selected CSS locators. If Pi is busy, it queues a follow-up. Read the result in Pi; the browser reloads when changes are saved and keeps the current slide number. Automatic reload waits while you're selecting elements, have marked elements or an unsent prompt, or are submitting.

Use `/web-preview off` when finished. Session replacement, reload, or exit also stops the preview. Leave the bridge on loopback; don't forward it, expose it, or use it with untrusted HTML or scripts. It only accepts messages from its own preview origin and current preview token. The toolbar sends locators, not screenshots, input values, or full HTML.
