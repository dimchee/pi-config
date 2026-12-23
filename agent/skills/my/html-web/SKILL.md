---
name: html-web
description: Default for writing, editing, reviewing, or debugging browser front ends and web UI in HTML, CSS, or JavaScript, including snippets, static sites, dashboards, interactive widgets, prototypes, visual design comparisons, and HTML slide decks. Use semantic HTML, Missing.css, and Alpine.js; keep the established stack when editing an existing project.
---

# HTML, CSS, and JavaScript

## Stack rules

- For new web UI, use semantic HTML + **Missing.css** for styling and **Alpine.js** for reactive behavior. Use native controls, CSS, and browser APIs first; don't load Alpine on pages that need no Alpine behavior. Don't substitute a different UI framework, CSS kit, or hand-built reactive layer unless required.
- For edits, inspect the existing stack and follow it. Don't add a second runtime or stylesheet framework, migrate code, or add a build step without being asked. For a snippet, assume dependencies are loaded and state which are needed.
- Start with a hand-editable `index.html`. Write real headings, links, and content in readable, indented HTML; keep core content out of JS strings, generated markup, and runtime templates. Give sections meaningful IDs and keep files easy to find. Split CSS/JS only for readability or reuse, and add a build step only if required. Pin dependencies; vendor for offline use. Don't put secrets in browser code or fake a form submission.

## Work like Karpathy

1. **Think first.** Inspect the files. State material assumptions (e.g. offline use, hosting, browser targets). Ask only when an unresolved choice changes the solution. Define what the user should be able to see or do.
2. **Keep it simple.** Build the HTML first; try Missing.css defaults, then documented classes/variables, then targeted CSS. Prefer `<details>`, buttons, links, and labeled inputs. Keep Alpine state local; move growing logic into `Alpine.data`, and keep one owner for each behavior.
3. **Change only what's needed.** Match the surrounding code. Remove only unused pieces you introduced. Keep content and navigation usable without JS where feasible; never use `x-html` for untrusted content.
4. **Verify the result.** Serve the folder over HTTP (e.g. `python3 -m http.server --bind 127.0.0.1 8000`). Use the `camoucat` skill for automated browser checks. Check narrow and wide layouts, keyboard and focus, real interaction paths and relevant empty/error states, and the console/network. Report anything you couldn't verify.

## Open only what you need

- New page or pinned asset URLs → [HTML starter](assets/index.html).
- State, events, rendering, plugins, CSP → [Alpine.js reference](references/alpine.md).
- Layout, forms, components, theming, class lookup → [Missing.css reference](references/missing-css.md).
- Browser-to-Pi page or slide edits and live reload → [local preview extension](references/pi-editor.md). The extension adds its tools only to preview responses; keep Pi-specific code out of the deployable HTML.
- Showing an explanation, chart, demo, or comparison → [visual output](references/visual-output.md). Ask a visual question only if you need a choice.

## HTML slides

Start from [ThomasR/minislides' pinned `dist/minislides.html`](https://raw.githubusercontent.com/ThomasR/minislides/d830dcf93c00e2961f8378b5c7190f810a5371cd/dist/minislides.html). Keep its embedded engine and notice; put Missing.css before the deck styles and add Alpine only for widgets, not navigation. Use one top-level `<section>` per slide (no nested sections), a meaningful `data-id` for editing, `.incremental` for reveals, and numeric hashes (`#2`). Remove the template's `<base target="_blank">` if adding slide-to-slide links. Add viewport metadata; check next/previous, reveals, direct links, and text fit.
