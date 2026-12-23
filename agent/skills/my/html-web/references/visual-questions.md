# Ask a visual question in Pi

Use this when the user needs to **see** a real design choice, such as which slide layout to use. For non-visual decisions, ask in chat. Use the bundled [Pi extension](pi-editor.md) to collect the choice without adding Pi-specific code to the comparison file.

1. Build a small comparison page in the project's scratch directory, for example `tmp/visual-choice/index.html`. Start from [the comparison example](../assets/visual-comparison.html) or match the existing design stack. Show two to four labeled alternatives with the same content, scale, and aspect ratio where those aren't the decision. For slides, use static previews of the actual slides or screenshots when rendering fidelity matters. Put local images next to the page or in subdirectories. Keep options side by side on wide screens and stacked on narrow ones. Briefly explain the tradeoff without biasing the choice. Don't edit the real page or deck yet.
2. Call `visual_question` with the comparison file, one question, and button labels matching the page:

   ```json
   {
     "file": "tmp/visual-choice/index.html",
     "question": "Which summary slide should we use?",
     "choices": ["A — Title first", "B — Metric first"]
   }
   ```

   The extension serves the comparison on loopback and shows the URL in Pi. It adds the voting form to the response, not to the file. The user opens the link and clicks their answer; the tool returns it in the same session. **None of these**, Escape in Pi, or five minutes without an answer ends the question without a choice. This temporary server is separate from `/web-preview`.
3. If the task calls for implementation, apply only the selected design and verify it. If there is no answer, don't guess. If the extension/tool isn't loaded or the user cannot open loopback, show screenshots or describe the options and ask in chat instead.
