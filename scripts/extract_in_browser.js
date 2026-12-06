// Record of the code actually used (2026-12-06) to extract rows from the
// StatCan full-table CSV zips. It was run in the Claude built-in browser on
// a www150.statcan.gc.ca page, because the cloud workspace could not reach
// statcan.gc.ca directly. 01_download_extract.R reproduces the same logic in R.
//
// Logic, in plain terms:
//  1. Fetch the zip for each table and unzip the main CSV as a stream
//     (the 2-year table is ~635 MB uncompressed, too big to hold as one string).
//  2. Keep a row only if, using the COORDINATE column (member IDs per dimension):
//       geography = Canada (1); age group = 15 to 64 (1);
//       student status = Canadian and international (1);
//       characteristic = All graduates (1) or Graduates reporting employment income (4);
//       field of study = the total (1) or a top-level grouping (parent = 1);
//       gender = total (1), unless field = total (then men and women kept too).
//  3. Keep qualifications 1 (total), 4 (college diploma), 7 (bachelor's),
//     9 (professional), 11 (master's), 12 (doctoral).
//  4. Keep every cohort for field total + gender total; keep the full field and
//     gender detail only for the latest cohort (2022 for 0281, 2019 for 0279,
//     2014 for 0285).
//  Output columns: tbl, yr, q, fd, g, ch, st, val, status, sym  (codes, see member_labels.csv)

// --- streaming unzip + per-line callback (zip64 aware) ---
async function streamCsv(id, onLine) {
  const buf = await fetch(`/n1/tbl/csv/${id}-eng.zip`).then(r => r.arrayBuffer());
  const dv = new DataView(buf);
  let e = buf.byteLength - 22; while (dv.getUint32(e, true) !== 0x06054b50) e--;
  const n = dv.getUint16(e + 10, true); let cd = dv.getUint32(e + 16, true); const ents = {};
  for (let i = 0; i < n; i++) {
    let csize = dv.getUint32(cd + 20, true), usize = dv.getUint32(cd + 24, true);
    const fnl = dv.getUint16(cd + 28, true), exl = dv.getUint16(cd + 30, true), cml = dv.getUint16(cd + 32, true);
    let off = dv.getUint32(cd + 42, true);
    const name = new TextDecoder().decode(new Uint8Array(buf, cd + 46, fnl));
    let x = cd + 46 + fnl; const xe = x + exl;
    while (x < xe) { const hid = dv.getUint16(x, true), sz = dv.getUint16(x + 2, true);
      if (hid === 1) { let q = x + 4;
        if (usize === 0xFFFFFFFF) { usize = Number(dv.getBigUint64(q, true)); q += 8; }
        if (csize === 0xFFFFFFFF) { csize = Number(dv.getBigUint64(q, true)); q += 8; }
        if (off === 0xFFFFFFFF) { off = Number(dv.getBigUint64(q, true)); q += 8; } }
      x += 4 + sz; }
    const lfn = dv.getUint16(off + 26, true), lex = dv.getUint16(off + 28, true);
    ents[name] = new Uint8Array(buf, off + 30 + lfn + lex, csize); cd += 46 + fnl + exl + cml;
  }
  const sha = Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', buf))).map(b => b.toString(16).padStart(2, '0')).join('');
  const reader = new Blob([ents[id + '.csv']]).stream().pipeThrough(new DecompressionStream('deflate-raw')).pipeThrough(new TextDecoderStream()).getReader();
  let rest = '', count = 0;
  while (true) { const { value, done } = await reader.read(); if (done) break;
    rest += value; const lines = rest.split('\n'); rest = lines.pop();
    for (const l of lines) { count++; onLine(l, count); } }
  if (rest) { count++; onLine(rest, count); }
  return { sha256: sha, lines: count };
}

// --- simple quoted-CSV line parser ---
const parseLine = l => { const o = []; let cur = '', q = false;
  for (let i = 0; i < l.length; i++) { const c = l[i];
    if (q) { if (c == '"') { if (l[i + 1] == '"') { cur += '"'; i++; } else q = false; } else cur += c; }
    else if (c == '"') q = true; else if (c == ',') { o.push(cur); cur = ''; } else if (c != '\r') cur += c; }
  o.push(cur); return o; };

// --- filter ---
const TOP_FIELDS = new Set([1, 2, 4, 7, 16, 24, 28, 34, 39, 47, 50, 56, 62]);
const QUALS = new Set([1, 4, 7, 9, 11, 12]);
const LATEST = { 37100281: '2022', 37100279: '2019', 37100285: '2014' };
async function extract(id) {
  let hdr; const out = [];
  await streamCsv(id, (l, n) => {
    const f = parseLine(l); if (n === 1) { hdr = f; return; } if (f.length < 10) return;
    const c = f[hdr.indexOf('COORDINATE')].split('.').map(Number); // geo,qual,field,gender,age,status,char,stat
    if (c[0] !== 1 || c[4] !== 1 || c[5] !== 1) return;
    if (!(c[6] === 1 || c[6] === 4)) return;
    if (!TOP_FIELDS.has(c[2]) || !QUALS.has(c[1])) return;
    if (!(c[3] === 1 || c[2] === 1)) return;
    const yr = f[0];
    const keep = (yr === LATEST[id]) ? true : (c[2] === 1 && c[3] === 1);
    if (!keep) return;
    const v = f[hdr.indexOf('VALUE')], st = f[hdr.indexOf('STATUS')], sy = f[hdr.indexOf('SYMBOL')];
    out.push([String(id).slice(-4), yr, c[1], c[2], c[3], c[6], c[7], v, st, sy].join(','));
  });
  return out;
}
// Usage (in a www150.statcan.gc.ca tab):
//   const rows = []; for (const id of [37100281, 37100279, 37100285]) rows.push(...await extract(id));
//   const csv = 'tbl,yr,q,fd,g,ch,st,val,status,sym\n' + rows.join('\n');
