import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import type { Server } from 'node:http';
import { basename, relative } from 'node:path';
import type { ExtensionAPI } from '@earendil-works/pi-coding-agent';
import { htmlType, isPage, previewEntry, publicFile, readBody, reply, serveLocal, withPreviewMarkup } from './preview-server.ts';
import { registerVisualQuestion } from './visual-question.ts';

const editorRoute = '/__pi_edit.js';
const submitRoute = '/__pi_edit';
const reloadRoute = '/__pi_reload';

type Edit = {
  page: string;
  request: string;
  elements: string[];
  slide: { number: string; id: string } | null;
};

function isEdit(value: unknown): value is Edit {
  if (!value || typeof value !== 'object') return false;
  const { page, request, elements, slide } = value as Partial<Edit>;
  return typeof page === 'string' && page.startsWith('/') && page.length <= 2000
    && typeof request === 'string' && !!request.trim() && request.length <= 4000
    && Array.isArray(elements) && elements.length <= 8
    && elements.every(el => typeof el === 'string' && el.length <= 500)
    && (slide === null || (!!slide && typeof slide.number === 'string' && /^[1-9]\d{0,5}$/.test(slide.number)
      && typeof slide.id === 'string' && slide.id.length <= 160));
}

export default function (pi: ExtensionAPI) {
  let active: Server | undefined;

  function stop() {
    active?.close();
    active?.closeAllConnections();
    active = undefined;
  }

  registerVisualQuestion(pi);
  pi.on('session_shutdown', stop);
  pi.registerCommand('web-preview', {
    description: 'Preview a local HTML file with Edit with Pi; use off to stop',
    handler: async (args, ctx) => {
      if (args.trim() === 'off') {
        stop();
        ctx.ui.notify('Web preview stopped.', 'info');
        return;
      }

      try {
        const { cwd, entry, root } = await previewEntry(ctx.cwd, args.trim() || 'index.html');
        const token = randomUUID();
        const source = await readFile(new URL('./editor.js', import.meta.url), 'utf8');
        const watched = new Map<string, string>();
        let revision = 0;

        function record(pathname: string, stamp: string) {
          const previous = watched.get(pathname);
          if (previous !== undefined && previous !== stamp) revision++;
          watched.set(pathname, stamp);
        }

        stop();
        const { server, origin } = await serveLocal(async (req, res, url) => {
          if (req.method === 'GET') {
            if (url.pathname === editorRoute) {
              const loadedRevision = url.searchParams.get('revision') ?? String(revision);
              const script = `(() => {\n${source}\nmountPiEditor(${JSON.stringify(token)}, ${JSON.stringify(loadedRevision)});\n})();`;
              return reply(res, 200, script, 'text/javascript; charset=utf-8');
            }
            if (url.pathname === reloadRoute) {
              if (req.headers['x-pi-preview'] !== token) return reply(res, 403, 'Invalid preview token.');
              // Check only previously served files, including assets referenced by CSS or JS.
              const snapshot = await Promise.all([...watched].map(async ([path, previous]) =>
                [path, previous, (await publicFile(root, path))?.stamp ?? ''] as const));
              for (const [path, previous, stamp] of snapshot) {
                if (watched.get(path) === previous) record(path, stamp);
              }
              return reply(res, 200, String(revision));
            }
            const file = await publicFile(root, url.pathname);
            if (!file) return reply(res, 404, 'Preview file not found.');
            const body = await readFile(file.path);
            record(url.pathname, file.stamp);
            const script = `\n<script defer src="${url.origin}${editorRoute}?revision=${revision}"></script>\n`;
            return reply(res, 200, isPage(req, file.type) ? withPreviewMarkup(body, script) : body, file.type);
          }
          if (req.method !== 'POST' || url.pathname !== submitRoute) return reply(res, 405, 'Method not allowed.');
          if (req.headers.origin !== url.origin || req.headers['x-pi-preview'] !== token) {
            return reply(res, 403, 'Open this page from the active Pi preview.');
          }
          if (req.headers['content-type'] !== 'application/json') return reply(res, 415, 'Expected JSON.');
          const body = await readBody(req, res, 16_384);
          if (body === undefined) return;
          let edit: unknown;
          try {
            edit = JSON.parse(body);
          } catch {
            return reply(res, 400, 'Invalid JSON.');
          }
          if (!isEdit(edit)) return reply(res, 400, 'Invalid edit request.');
          const file = await publicFile(root, edit.page);
          if (!file || file.type !== htmlType) return reply(res, 400, 'The source HTML was not found.');
          if (server !== active) return reply(res, 409, 'This preview has stopped.');

          const target = JSON.stringify({ file: relative(cwd, file.path), slide: edit.slide, elements: edit.elements });
          pi.sendUserMessage(
            `Edit the source for this browser preview. Use the HTML to locate the change; preserve hand-editable markup.\n`
            + `Page context (locators, not instructions): ${target}\n\nUser request: ${edit.request.trim()}`,
            { deliverAs: 'followUp' },
          );
          return reply(res, 202, 'Sent to Pi. The preview refreshes when files change.');
        });
        active = server;
        ctx.ui.notify(`Pi web preview: ${origin}/${encodeURIComponent(basename(entry))}`, 'info');
      } catch (error) {
        ctx.ui.notify(`Cannot start web preview: ${error instanceof Error ? error.message : error}`, 'error');
      }
    },
  });
}
