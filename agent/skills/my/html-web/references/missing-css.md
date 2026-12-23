# Missing.css 1.3

Use [the starter](../assets/index.html) for the pinned stylesheet. In an existing bundler, `import 'missing.css'` from the installed package. Put project CSS after Missing.css and leave vendor assets unmodified. Check exact spelling in the [upstream reference index](https://missing.style/docs/ref-index/); these aren't Tailwind classes.

## Choose by task

| Need | Use | Notes |
| --- | --- | --- |
| Prose and basic forms | [Semantic HTML](https://missing.style/docs/) | Start with `main`, headings, lists, `figure`, `details`, tables and real controls before adding classes. `main` is a centered, constrained container by default. |
| Constrain part of a wide layout | [`.container`](https://missing.style/docs/utils/) | A centered width limit without the semantics of `main`; tune `--line-length` or override width in scoped CSS where necessary. |
| Vertical rhythm / spacing | [`.flow-gap`, `.padding`, `.margin-block`, `.padding-inline`](https://missing.style/docs/layout/), [`.crowded`, `.spacious`, `--density`](https://missing.style/docs/utils/#density) | `flow-gap` spaces children; density changes computed spacing. Use normal CSS when one targeted rule is clearer. |
| Row, column, or wrapping controls | [`.flex-row`, `.flex-column`, `.flex-switch`](https://missing.style/docs/flex/) | Rows and columns don't wrap unless e.g. `flex-wrap:wrap` is added. Use `align-items:center` or `justify-content:space-between`; `.flex-switch` adapts using `--flex-switch-threshold`. |
| Explicit grid placement | [`.grid`, `data-cols`, `data-rows`](https://missing.style/docs/grid/) | Ranges are inclusive: `data-cols="1 2"` spans two columns. Suffix `@s` for small or `@l` for large. For an ordinary fluid card grid, a small CSS Grid `auto-fit` rule may be simpler. |
| Boxes and callouts | [`.box`, `.titlebar`, `.chip`](https://missing.style/docs/components/) | `class="box warn"` gives a warning box; add a visible text label. `figure`, `details`, and `dialog` already have box styling. |
| Nav and groups of controls | [`.navbar`, `.breadcrumbs`, `.sidebar-layout`, `.tool-bar`](https://missing.style/docs/components/) | `.navbar` on a header; `.breadcrumbs` on a labeled `nav` with a list and `aria-current="page"`; `.sidebar-layout` expects a direct `header` followed by a content wrapper. `.tool-bar` is visual, not an ARIA widget. |
| Form controls | [Forms](https://missing.style/docs/forms/) | A label wrapping an input normally keeps it inline; explicit `for`/`id` works well for stacked labels. Use `<strong><button type="submit">Save</button></strong>` for a primary button. Use `type="button"` for actions that must not submit. |
| Emphasis and status | [Colorways](https://missing.style/docs/colorways/) | `.plain`, `.info`, `.ok`, `.warn`, `.bad` set tokens. Use with `.box` or add an applicator such as `.color` or `.bg`. Don't rely on color alone. |
| Accessible labeling | [`.vh`](https://missing.style/docs/utils/), [ARIA patterns](https://missing.style/docs/aria/) | `.vh` is visually hidden, not hidden from assistive tech. ARIA selectors style markup; they don't implement semantics or keyboard behavior for you. Prefer native HTML, then Alpine for custom behavior. |
| Match brand and theme | [CSS variables](https://missing.style/docs/variables/) | Override tokens like `--bg`, `--fg`, `--accent`, `--line-length`, `--density`, and `--display-font` on `:root` or a scoped container. Missing.css follows the visitor's color scheme by default; use `light-dark()` for custom color pairs and check contrast in both. |
| Print | [Print utilities](https://missing.style/docs/utils/#print) | `hidden@print`, `block@print`, `break-before:page`; test actual print preview because flex/grid pagination varies. |

## Example: responsive callouts

```html
<div class="flex-switch">
  <div class="box info">
    <strong>Information</strong>
    <p>Your settings are stored on this device.</p>
  </div>
  <div class="box warn">
    <strong>Warning</strong>
    <p>Clearing site data removes those settings.</p>
  </div>
</div>
```

## Common mistakes

- Utility tokens like `justify-content:space-between` contain punctuation. Copy the literal token into HTML; in CSS selectors escape punctuation or use `[class~="justify-content:space-between"]`. Prefer your own named hook for bespoke styling.
- A masquerade like `class="<button>"` changes appearance, not behavior; only use it to style a link that still navigates. Use a real `<button>` for actions.
- Don't load Missing.js just to make examples work. Missing.css provides styles; use Alpine for reactive behavior. Don't assume adding `role="tablist"` and `role="tab"` gives you a working widget. If you really need custom tabs, implement and verify the [APG tabs pattern](https://www.w3.org/WAI/ARIA/apg/patterns/tabs/), including focus and keyboard behavior.
