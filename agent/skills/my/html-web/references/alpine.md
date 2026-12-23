# Alpine.js 3

Use [the starter](../assets/index.html) for the pinned CDN script. This is a task index, not a substitute for the linked docs when using unusual syntax or extensions.

## Choose the smallest tool

| Need | Use | Constraint |
| --- | --- | --- |
| Local state | [`x-data`](https://alpinejs.dev/directives/data) | Put it on the smallest common ancestor of the controls and output. Children can see parent state; nested components can shadow it. |
| Events | [`@click`, `@input`, `@submit.prevent`](https://alpinejs.dev/directives/on) | `@` means `x-on:`. Use real controls rather than wiring click to a `div`. Don't prevent a normal form submission unless you're handling it. |
| Event modifiers | [`@keydown.escape`, `@click.outside`, `@resize.window`, `@input.debounce.250ms`](https://alpinejs.dev/directives/on) | `.outside` is evaluated only when the element is visible. Use `.window` only if the event needs to be listened for globally. |
| Text / attributes | [`x-text`](https://alpinejs.dev/directives/text), [`:class`, `:disabled`, `:aria-expanded`](https://alpinejs.dev/directives/bind) | `:` means `x-bind:`. Bind state rather than manually modifying the DOM Alpine owns. Use `x-text` for user/API text; [`x-html`](https://alpinejs.dev/directives/html) is only for trusted HTML. |
| Input binding | [`x-model`](https://alpinejs.dev/directives/model) | Put it on labeled controls. Use `.number` when a numeric value is needed, and an array for multiple checkboxes. Trim input in component code when required. |
| Toggle visibility | [`x-show`](https://alpinejs.dev/directives/show), [`x-transition`](https://alpinejs.dev/directives/transition) | Keeps the node/state; put `x-transition` on the shown element when motion is needed. If `display: … !important` wins, prefer removing the CSS conflict. |
| Mount/unmount | [`<template x-if="condition">`](https://alpinejs.dev/directives/if) | One element root. Removal loses DOM state. `x-transition` doesn't work with `x-if`. |
| Render a list | [`<template x-for="item in items" :key="item.id">`](https://alpinejs.dev/directives/for) | One element root. Use a stable key for items that can be inserted, removed, or reordered; not an array index. Keep source order meaningful. |
| Prevent initial flicker | [`x-cloak`](https://alpinejs.dev/directives/cloak) | Requires `[x-cloak] { display: none !important; }`. Use for initially hidden or JS-only UI, not the only copy of essential content. |
| Reference / focus / IDs | [`x-ref`, `$refs`](https://alpinejs.dev/directives/ref), [`$nextTick`](https://alpinejs.dev/magics/nextTick), [`x-id`, `$id()`](https://alpinejs.dev/directives/id) | Wait for the DOM update before focusing a newly shown node. Use generated IDs in repeated widgets with labels or `aria-controls`. |
| Notify another component | [`$dispatch('item-saved', { id })`](https://alpinejs.dev/magics/dispatch) | Read `$event.detail`; events bubble to ancestors. Sibling listeners generally need `@item-saved.window`, or use a common parent. |
| Watch or run a side effect | [`$watch`](https://alpinejs.dev/magics/watch), [`x-effect`](https://alpinejs.dev/directives/effect) | `$watch` observes a named property on change; `x-effect` runs immediately and tracks reads. Don't write back into watched state from its watcher. Prefer getters for derivation. |

## Organize code by scope

- One small interaction: inline `x-data="{ ... }"` and short expressions. If logic grows or repeats, use [`Alpine.data`](https://alpinejs.dev/globals/alpine-data) with methods/getters. Share state through the nearest common parent first; use [`Alpine.store`](https://alpinejs.dev/globals/alpine-store) only when unrelated components really share state. Stores aren't persistent by default.
- [Startup and cleanup](https://alpinejs.dev/essentials/lifecycle): an `init()` method on the data object runs automatically before `x-init` on the same component; `destroy()` can tear down timers, global listeners, and other external resources. For async UI, keep loading/empty/error distinct and check `response.ok` before treating a fetch as successful.
- [Installation](https://alpinejs.dev/essentials/installation): CDN uses `defer` and starts itself. Register data/stores from an `alpine:init` listener installed before the CDN script executes. With a bundler, import `Alpine` from `alpinejs`, register components and `Alpine.plugin(...)`, then call `Alpine.start()` once. Don't combine the two startup paths.

### Example: local searchable list

In the document head, add this before the deferred Alpine script (or use a preceding deferred `app.js` for the registration). This list is a JS widget; keep essential article text and navigation outside it.

```html
<style>[x-cloak] { display: none !important; }</style>
<script>
  document.addEventListener('alpine:init', () => {
    Alpine.data('itemFilter', () => ({
      query: '',
      items: [{ id: 'a', name: 'Alpine' }, { id: 'm', name: 'Missing.css' }],
      get matches() {
        const query = this.query.trim().toLowerCase();
        return this.items.filter(item => item.name.toLowerCase().includes(query));
      }
    }));
  });
</script>
```

```html
<div class="box" x-data="itemFilter" x-cloak>
  <label for="item-search">Filter items</label>
  <input id="item-search" type="search" x-model="query">
  <ul>
    <template x-for="item in matches" :key="item.id">
      <li x-text="item.name"></li>
    </template>
  </ul>
  <p role="status" x-text="matches.length ? '' : 'No matching items.'"></p>
</div>
```

## Optional integrations

- [Focus](https://alpinejs.dev/plugins/focus) (`x-trap`), [Collapse](https://alpinejs.dev/plugins/collapse) (`x-collapse` with `x-show`), and [Persist](https://alpinejs.dev/plugins/persist) (`$persist`) are plugins, not core. Add only what the task needs. With CDN scripts put the pinned plugin before the deferred core script. Prefer native `<dialog>` for a modal where it meets the requirements; test Escape, focus entry/return, and tab order either way.
- Under a strict `script-src`, use the documented [CSP build](https://alpinejs.dev/advanced/csp) (`@alpinejs/csp`) rather than enabling `'unsafe-eval'`. Use a policy-approved script for registration, move unsupported inline expressions to component methods, and test with the actual policy.
