// Turns Claude Code's event stream into short progress lines. Exits 1 when the run failed.
import { spawnSync } from 'node:child_process';
import readline from 'node:readline';

const start = Date.now();
const clip = (s, n = 110) => { const t = String(s ?? '').replace(/\s+/g, ' ').trim(); return t.length > n ? `${t.slice(0, n)}…` : t; };
const say = (s) => {
  const sec = Math.round((Date.now() - start) / 1000);
  console.log(`[${String(Math.floor(sec / 60)).padStart(2)}:${String(sec % 60).padStart(2, '0')}] ${s}`);
};
const base = (p) => String(p ?? '').split('/').pop();

function describe({ name, input = {} }) {
  switch (name) {
    case 'Read': return `Reading ${base(input.file_path)}`;
    case 'Write': return `Writing ${base(input.file_path)}`;
    case 'Edit': return `Editing ${base(input.file_path)}`;
    case 'Bash': return clip(input.description || input.command);
    default: return null;
  }
}

let ok = false;
for await (const line of readline.createInterface({ input: process.stdin })) {
  let e;
  try { e = JSON.parse(line); } catch { if (line.trim()) console.log(line); continue; }
  if (e.type === 'system' && e.subtype === 'api_retry') {
    // Claude Code keeps trying for minutes, also when the login itself is refused.
    if ([401, 403].includes(e.error_status) && e.attempt >= 3) {
      console.error('The login or key was refused. Check the key, or log in again with ./summarize --login.');
      spawnSync('pkill', ['-u', 'agent']);
      process.exit(1);
    }
    say(`The model does not answer (${e.error_status ?? e.error ?? 'no connection'}), trying again`);
  } else if (e.type === 'assistant') {
    for (const part of e.message?.content ?? []) {
      const text = part.type === 'tool_use' ? describe(part) : null;
      if (text) say(text);
    }
  } else if (e.type === 'result') {
    ok = !e.is_error && e.subtype === 'success';
    console.log(`\n${e.result || (ok ? '' : `The run stopped early (${e.subtype}).`)}\n`);
  }
}
if (!ok) console.error('Claude Code did not finish normally.');
process.exit(ok ? 0 : 1);
