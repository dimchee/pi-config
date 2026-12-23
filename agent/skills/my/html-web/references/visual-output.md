# Show something visually

Use a browser preview when seeing the result helps more than reading prose. If plain text, a table in chat, or an existing image already conveys it, don't build a page.

## Pick the smallest useful format

| Goal | Format |
| --- | --- |
| Explain a process, relationship, or sequence | Labeled diagram, timeline, or a few well-ordered panels |
| Show a trend or compare values | Chart with labeled axes and units; include the data or a text equivalent |
| Show a design, change, or interaction | Mockup, before/after view, or a small working demo |
| Walk through several points in order | A minislides deck; use one page if the material can be scanned instead |

## Build, check, and share

1. **Build:** Reuse the real artifact when possible. Otherwise, start from [the HTML starter](../assets/index.html) and put the preview and its assets in a scratch folder such as `tmp/visual-output/`. Lead with the main takeaway, label what's shown, and distinguish examples from real data. Keep static visuals static; add interaction only if it helps someone explore or understand the result.
2. **Check:** Open the preview in a browser. Verify the content, labels, and any interactions at narrow and wide widths before sharing. Keep related items at comparable scales unless scale is the point.
3. **Share:** For display only, use an existing preview or serve just the scratch folder on loopback (`python3 -m http.server --bind 127.0.0.1 8000 --directory tmp/visual-output`). Use [`/web-preview`](pi-editor.md) if in-browser feedback or live editing helps. Give the user a verified URL and one sentence about what to look at. If the URL isn't reachable from their browser, share the file or a screenshot instead.

Use [`visual_question`](visual-questions.md) only when you need the user to choose among displayed options. It waits for an answer; don't ask for a click just to show the result.
