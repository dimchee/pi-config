import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { basename } from 'node:path';
import type { ExtensionAPI } from '@earendil-works/pi-coding-agent';
import { Type } from 'typebox';
import { isPage, previewEntry, publicFile, readBody, reply, serveLocal, withPreviewMarkup } from './preview-server.ts';

const voteRoute = '/__pi_visual_choice';
const waitMs = 5 * 60 * 1000;

function escapeHtml(value: string) {
  return value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
}

function voteForm(origin: string, token: string, question: string, choices: string[]) {
  const buttons = choices.map((label, i) =>
    `<button type="submit" name="choice" value="${i}">Choose ${escapeHtml(label)}</button>`);
  buttons.push('<button type="submit" name="choice" value="none">None of these</button>');
  return `
<form class="container" action="${origin}${voteRoute}" method="post" target="_self">
  <input type="hidden" name="token" value="${token}">
  <fieldset class="box">
    <legend>${escapeHtml(question)}</legend>
    <div class="flex-row flex-wrap:wrap">${buttons.join('\n')}</div>
  </fieldset>
</form>
`;
}

function result(text: string) {
  return { content: [{ type: 'text' as const, text }], details: undefined };
}

export function registerVisualQuestion(pi: ExtensionAPI) {
  let cancelActive: (() => void) | undefined;
  pi.on('session_shutdown', () => cancelActive?.());
  pi.registerTool({
    name: 'visual_question',
    label: 'Visual question',
    description: 'Serve a local HTML comparison and wait for the user to choose in their browser.',
    promptSnippet: 'Ask the user to choose among rendered visual alternatives in a temporary local HTML comparison.',
    parameters: Type.Object({
      file: Type.String({ description: 'Comparison HTML file inside the project, preferably in a scratch directory.', minLength: 1 }),
      question: Type.String({ minLength: 1, maxLength: 300, pattern: '\\S' }),
      choices: Type.Array(Type.String({ minLength: 1, maxLength: 100, pattern: '\\S' }), {
        minItems: 2, maxItems: 4, uniqueItems: true,
        description: 'Button labels matching the labels on the rendered alternatives, in the same order.',
      }),
    }),
    executionMode: 'sequential',
    async execute(_id, { file, question, choices }, signal, onUpdate, ctx) {
      if (!ctx.hasUI) return result('No interactive UI is available. Ask the user in chat instead.');
      if (signal?.aborted) return result('Visual question cancelled. No option was chosen.');
      if (cancelActive) return result('A visual question is already open.');

      const { entry, root } = await previewEntry(ctx.cwd, file);
      const token = randomUUID();
      type Answer = number | 'none' | 'cancelled' | 'timeout';
      let finish!: (answer: Answer) => void;
      const answer = new Promise<Answer>(resolve => { finish = resolve; });
      let settled = false;
      const complete = (value: Answer) => {
        if (settled) return;
        settled = true;
        finish(value);
      };

      const { server, origin } = await serveLocal(async (req, res, url) => {
        if (req.method === 'GET') {
          const asset = await publicFile(root, url.pathname);
          if (!asset) return reply(res, 404, 'Comparison file not found.');
          const body = await readFile(asset.path);
          const showForm = asset.path === entry && isPage(req, asset.type);
          return reply(res, 200, showForm ? withPreviewMarkup(body, voteForm(url.origin, token, question, choices)) : body, asset.type);
        }
        if (req.method !== 'POST' || url.pathname !== voteRoute) return reply(res, 405, 'Method not allowed.');
        if (req.headers.origin !== url.origin) return reply(res, 403, 'Open the form in the active Pi comparison.');
        if (req.headers['content-type'] !== 'application/x-www-form-urlencoded') return reply(res, 415, 'Expected a form submission.');
        const body = await readBody(req, res, 1024);
        if (body === undefined) return;
        const form = new URLSearchParams(body);
        if (form.get('token') !== token) return reply(res, 403, 'Invalid comparison token.');
        if (settled) return reply(res, 409, 'This question is closed.');
        const value = form.get('choice');
        const index = choices.findIndex((_, i) => String(i) === value);
        if (index < 0 && value !== 'none') return reply(res, 400, 'Choose one of the displayed options.');
        reply(res, 200, 'Choice received. Return to Pi to continue.');
        complete(value === 'none' ? 'none' : index);
      });

      const cancel = () => complete('cancelled');
      cancelActive = cancel;
      signal?.addEventListener('abort', cancel, { once: true });
      if (signal?.aborted) cancel();
      const timeout = setTimeout(() => complete('timeout'), waitMs);
      try {
        if (!settled) {
          const url = `${origin}/${encodeURIComponent(basename(entry))}`;
          onUpdate?.(result(`${question}\n${url}\nChoose in your browser, or press Escape in Pi to cancel. The link expires in five minutes.`));
          ctx.ui.notify(`Visual question: ${url}`, 'info');
        }
        const chosen = await answer;
        if (typeof chosen === 'number') return result(`User chose option ${chosen + 1}: ${choices[chosen]}`);
        if (chosen === 'none') return result('User chose none of these. Do not apply an option.');
        server.closeAllConnections();
        return result(chosen === 'timeout' ? 'Visual question timed out. No option was chosen.' : 'Visual question cancelled. No option was chosen.');
      } finally {
        clearTimeout(timeout);
        signal?.removeEventListener('abort', cancel);
        cancelActive = undefined;
        server.close();
      }
    },
  });
}
