import { once } from 'node:events';
import { realpath, stat } from 'node:fs/promises';
import { createServer, type IncomingMessage, type ServerResponse } from 'node:http';
import { dirname, extname, isAbsolute, relative, resolve, sep } from 'node:path';

const host = '127.0.0.1';
export const htmlType = 'text/html; charset=utf-8';
const types: Record<string, string> = {
  '.html': htmlType, '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png',
  '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
  '.gif': 'image/gif', '.avif': 'image/avif', '.ico': 'image/x-icon',
  '.woff': 'font/woff', '.woff2': 'font/woff2',
};

export function reply(res: ServerResponse, status: number, body: string | Buffer, type = 'text/plain; charset=utf-8') {
  res.writeHead(status, { 'Content-Type': type });
  res.end(body);
}

export function withPreviewMarkup(body: Buffer, markup: string) {
  const html = body.toString('utf8');
  // Minislides omits the closing tags; appending works for those documents too.
  const end = /<\/(?:body|html)\s*>(?=(?:\s|<\/html\s*>|<!--(?:(?!-->)[\s\S])*-->)*$)/i;
  return end.test(html) ? html.replace(end, closing => markup + closing) : html + markup;
}

export function isPage(req: IncomingMessage, type: string) {
  const destination = req.headers['sec-fetch-dest'];
  return type === htmlType && (!destination || destination === 'document');
}

function isPublicPath(root: string, file: string) {
  const path = relative(root, file);
  return !isAbsolute(path) && path.split(sep).every(part => part && !part.startsWith('.'));
}

export async function previewEntry(directory: string, requested: string) {
  const cwd = await realpath(directory);
  const entry = await realpath(resolve(cwd, requested));
  if (!isPublicPath(cwd, entry) || extname(entry).toLowerCase() !== '.html' || !(await stat(entry)).isFile()) {
    throw new Error('Choose an HTML file inside this project.');
  }
  return { cwd, entry, root: dirname(entry) };
}

export async function publicFile(root: string, pathname: string) {
  try {
    const decoded = decodeURIComponent(pathname);
    const name = decoded.endsWith('/') ? decoded + 'index.html' : decoded;
    if (!name.startsWith('/') || name.includes('\\') || name.split('/').some(part => part.startsWith('.'))) return;
    const file = resolve(root, '.' + name);
    if (!isPublicPath(root, file) || !types[extname(file).toLowerCase()]) return;
    const target = await realpath(file);
    const type = types[extname(target).toLowerCase()];
    if (!isPublicPath(root, target) || !type) return;
    const info = await stat(target);
    if (info.isFile()) {
      return { path: target, type, stamp: `${target}:${info.ino}:${info.size}:${info.mtimeMs}:${info.ctimeMs}` };
    }
  } catch {
    // Missing files and invalid paths don't become preview resources.
  }
}

export async function readBody(req: IncomingMessage, res: ServerResponse, limit: number) {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req.iterator({ destroyOnReturn: false })) {
    size += chunk.length;
    if (size > limit) {
      res.setHeader('Connection', 'close');
      reply(res, 413, 'Request is too large.');
      return;
    }
    chunks.push(chunk);
  }
  return Buffer.concat(chunks).toString('utf8');
}

export async function serveLocal(handle: (req: IncomingMessage, res: ServerResponse, url: URL) => Promise<void>) {
  let origin = '';
  const server = createServer({ requestTimeout: 10_000 }, async (req, res) => {
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
    if (`http://${req.headers.host}` !== origin || !req.url?.startsWith('/')) return reply(res, 403, 'Invalid preview host.');
    try {
      const url = new URL(req.url, origin);
      if (url.origin !== origin) return reply(res, 403, 'Invalid preview URL.');
      await handle(req, res, url);
    } catch {
      if (!res.headersSent) reply(res, 500, 'Preview request failed. See Pi for session status.');
    }
  });
  server.listen(0, host);
  await once(server, 'listening');
  const address = server.address();
  if (!address || typeof address === 'string') throw new Error('No preview address');
  origin = `http://${host}:${address.port}`;
  return { server, origin };
}
