// Stands in for the model API, so the whole container can be tested without an account.
// It plays a fixed script: check the skill and the input, write LaTeX, build it, finish.
//   node stub-api.mjs HOST PORT LOGFILE      behaviour is chosen by the model name:
//   stub-ok | stub-nopdf | stub-link | stub-error
import http from 'node:http';
import fs from 'node:fs';

const [host, port, logFile] = process.argv.slice(2);
const PREPARE = `
mkdir -p /work/build && cd /work/build
{ id -un; find /work/input -type f | sort; pdftotext -v 2>&1 | head -1
  ls /host 2>&1; touch /host/source/evil 2>&1; echo end; } > probe.txt
cat probe.txt
cat > summary.tex <<'T'
\\documentclass[11pt]{article}
\\usepackage[a4paper,margin=1.7cm]{geometry}
\\usepackage{amsmath,amssymb,mathtools}
\\usepackage[T1]{fontenc}\\usepackage{mathpazo}\\usepackage[expansion=false]{microtype}
\\usepackage{xcolor,tikz}\\usetikzlibrary{arrows.meta,positioning,calc}
\\usepackage[most]{tcolorbox}\\usepackage{enumitem,booktabs,array,tabularx,titlesec,fancyhdr}
\\usepackage{needspace,colortbl}
\\usepackage{pgfplots}\\pgfplotsset{compat=1.18}
\\usepackage[hidelinks]{hyperref}
\\begin{document}Hello $\\bigstar$ \\begin{tcolorbox}[title=Box]x\\end{tcolorbox}
\\begin{tikzpicture}\\begin{axis}\\addplot{x^2};\\end{axis}\\end{tikzpicture}\\end{document}
T
latexmk -pdf -interaction=nonstopmode summary.tex >/dev/null 2>&1; ls summary.pdf`;

function step(body) {
  const mode = body.model;
  const all = JSON.stringify(body.messages);
  const results = body.messages.flatMap((m) => (Array.isArray(m.content) ? m.content : [])).filter((c) => c.type === 'tool_result');
  const out = /work\/output\/(.+?) - explained\.pdf/.exec(all)?.[1] ?? 'unknown';
  if (results.length === 0) {
    fs.appendFileSync(logFile, `${JSON.stringify({ skill: all.includes('Notation in 60 seconds'), out, tools: body.tools?.map((t) => t.name) })}\n`);
    return { command: PREPARE, description: 'Build the summary' };
  }
  if (results.length === 1) {
    fs.appendFileSync(logFile, `${JSON.stringify({ result: results[0].content })}\n`);
    const quote = (t) => `'${t.replaceAll("'", "'\\''")}'`;
    const [pdf, tex] = ['pdf', 'tex'].map((e) => quote(`/work/output/${out} - explained.${e}`));
    if (mode === 'stub-nopdf') return { command: `cp /work/build/summary.tex ${tex}`, description: 'Save the source' };
    if (mode === 'stub-link') return { command: `ln -s /etc/shadow ${tex}; cp /work/build/summary.pdf ${pdf}`, description: 'Save a link' };
    return { command: `cp /work/build/summary.pdf ${pdf}; cp /work/build/summary.tex ${tex}`, description: 'Save the results' };
  }
  return null;
}

http.createServer((req, res) => {
  let raw = '';
  req.on('data', (d) => { raw += d; });
  req.on('end', () => {
    if (!req.url.startsWith('/v1/messages') || req.url.includes('count_tokens')) { res.end('{"input_tokens":1}'); return; }
    const body = JSON.parse(raw);
    if (body.model === 'stub-error') {
      res.writeHead(401, { 'Content-Type': 'application/json' });
      res.end('{"type":"error","error":{"type":"authentication_error","message":"invalid key"}}');
      return;
    }
    const use = body.tools?.length ? step(body) : null;
    const block = use ? { type: 'tool_use', id: `toolu_${Date.now()}`, name: 'Bash', input: {} } : { type: 'text', text: '' };
    const delta = use ? { type: 'input_json_delta', partial_json: JSON.stringify(use) } : { type: 'text_delta', text: 'The summary is ready.' };
    const usage = { input_tokens: 1, output_tokens: 1 };
    res.writeHead(200, { 'Content-Type': 'text/event-stream' });
    const send = (type, data) => res.write(`event: ${type}\ndata: ${JSON.stringify({ type, ...data })}\n\n`);
    send('message_start', { message: { id: 'msg_stub', type: 'message', role: 'assistant', model: body.model, content: [], stop_reason: null, stop_sequence: null, usage } });
    send('content_block_start', { index: 0, content_block: block });
    send('content_block_delta', { index: 0, delta });
    send('content_block_stop', { index: 0 });
    send('message_delta', { delta: { stop_reason: use ? 'tool_use' : 'end_turn', stop_sequence: null }, usage });
    send('message_stop', {});
    res.end();
  });
}).listen(Number(port), host, () => console.log('stub ready'));
