// Liest die Figuren aus der Entwurfsseite und schreibt sie als einfache Pfaddaten (nur M/L/C/Z, absolute Koordinaten)
// in eine Swift-Datei. Aufruf: node export.js <entwurf.html> <ziel.swift>
const fs = require("fs");
const [, , src, out] = process.argv;
const html = fs.readFileSync(src, "utf8");
const js = html.slice(html.indexOf("<script>") + 8, html.indexOf("const svg = n =>"));
const { FIG, EX } = new Function(js + "\nreturn { FIG, EX };")();

/* ---------- Matrizen ---------- */
const I = [1, 0, 0, 1, 0, 0];
const mul = (m, n) => [m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1], m[0] * n[2] + m[2] * n[3], m[1] * n[2] + m[3] * n[3],
  m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5]];
const ap = (m, [x, y]) => [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]];
function parseTransform(t) {
  let m = I;
  for (const [, fn, args] of (t || "").matchAll(/(\w+)\(([^)]*)\)/g)) {
    const a = args.trim().split(/[\s,]+/).map(Number);
    if (fn === "translate") m = mul(m, [1, 0, 0, 1, a[0], a[1] || 0]);
    else if (fn === "scale") m = mul(m, [a[0], 0, 0, a[1] ?? a[0], 0, 0]);
    else if (fn === "rotate") {
      const r = a[0] * Math.PI / 180, c = Math.cos(r), s = Math.sin(r), cx = a[1] || 0, cy = a[2] || 0;
      m = mul(m, [1, 0, 0, 1, cx, cy]); m = mul(m, [c, s, -s, c, 0, 0]); m = mul(m, [1, 0, 0, 1, -cx, -cy]);
    }
  }
  return m;
}

/* ---------- Pfade in kubische Kurven ---------- */
function arcToCubics(x1, y1, rx, ry, phi, fa, fs, x2, y2) {
  // SVG-Bogen nach Endpunkt-Parametrisierung → Kubiken (W3C-Implementierungshinweise F.6)
  const out = [];
  if (rx === 0 || ry === 0) return [[x1, y1, x2, y2, x2, y2]];
  const sp = Math.sin(phi), cp = Math.cos(phi);
  const dx = (x1 - x2) / 2, dy = (y1 - y2) / 2;
  const x1p = cp * dx + sp * dy, y1p = -sp * dx + cp * dy;
  rx = Math.abs(rx); ry = Math.abs(ry);
  const lam = x1p * x1p / (rx * rx) + y1p * y1p / (ry * ry);
  if (lam > 1) { rx *= Math.sqrt(lam); ry *= Math.sqrt(lam); }
  let num = rx * rx * ry * ry - rx * rx * y1p * y1p - ry * ry * x1p * x1p;
  num = Math.max(0, num);
  let co = Math.sqrt(num / (rx * rx * y1p * y1p + ry * ry * x1p * x1p));
  if (fa === fs) co = -co;
  const cxp = co * rx * y1p / ry, cyp = -co * ry * x1p / rx;
  const cx = cp * cxp - sp * cyp + (x1 + x2) / 2, cy = sp * cxp + cp * cyp + (y1 + y2) / 2;
  const ang = (ux, uy, vx, vy) => { const a = Math.atan2(ux * vy - uy * vx, ux * vx + uy * vy); return a; };
  let t1 = ang(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry);
  let dt = ang((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry);
  if (!fs && dt > 0) dt -= 2 * Math.PI; else if (fs && dt < 0) dt += 2 * Math.PI;
  const segs = Math.ceil(Math.abs(dt) / (Math.PI / 2) - 1e-9) || 1, d = dt / segs;
  const k = 4 / 3 * Math.tan(d / 4);
  const pt = t => [cx + rx * Math.cos(t) * cp - ry * Math.sin(t) * sp, cy + rx * Math.cos(t) * sp + ry * Math.sin(t) * cp];
  const dv = t => [-rx * Math.sin(t) * cp - ry * Math.cos(t) * sp, -rx * Math.sin(t) * sp + ry * Math.cos(t) * cp];
  for (let i = 0; i < segs; i++) {
    const a = t1 + i * d, b = a + d, p0 = pt(a), p3 = pt(b), d0 = dv(a), d3 = dv(b);
    out.push([p0[0] + k * d0[0], p0[1] + k * d0[1], p3[0] - k * d3[0], p3[1] - k * d3[1], p3[0], p3[1]]);
  }
  return out;
}

// Liefert eine Liste von Befehlen ["M",x,y] / ["L",x,y] / ["C",x1,y1,x2,y2,x,y] / ["Z"]
function parsePathD(d) {
  const toks = d.match(/[MLQAZmlqaz]|-?\d*\.?\d+(?:e-?\d+)?/g);
  const cmds = []; let i = 0, cmd = "", x = 0, y = 0, sx = 0, sy = 0;
  const num = () => Number(toks[i++]);
  while (i < toks.length) {
    if (/[A-Za-z]/.test(toks[i])) cmd = toks[i++];
    const rel = cmd === cmd.toLowerCase(), C = cmd.toUpperCase();
    if (C === "Z") { cmds.push(["Z"]); x = sx; y = sy; continue; }
    if (C === "M") { let nx = num(), ny = num(); if (rel) { nx += x; ny += y; } cmds.push(["M", nx, ny]); x = sx = nx; y = sy = ny; cmd = rel ? "l" : "L"; continue; }
    if (C === "L") { let nx = num(), ny = num(); if (rel) { nx += x; ny += y; } cmds.push(["L", nx, ny]); x = nx; y = ny; continue; }
    if (C === "Q") {
      let qx = num(), qy = num(), nx = num(), ny = num(); if (rel) { qx += x; qy += y; nx += x; ny += y; }
      cmds.push(["C", x + 2 / 3 * (qx - x), y + 2 / 3 * (qy - y), nx + 2 / 3 * (qx - nx), ny + 2 / 3 * (qy - ny), nx, ny]); x = nx; y = ny; continue;
    }
    if (C === "A") {
      const rx = num(), ry = num(), rot = num(), fa = num(), fs = num(); let nx = num(), ny = num();
      if (rel) { nx += x; ny += y; }
      for (const c of arcToCubics(x, y, rx, ry, rot * Math.PI / 180, fa, fs, nx, ny)) cmds.push(["C", ...c]);
      x = nx; y = ny; continue;
    }
    throw new Error("Befehl " + cmd);
  }
  return cmds;
}
const circleCmds = (cx, cy, rx, ry = rx) => parsePathD(`M${cx + rx} ${cy}A${rx} ${ry} 0 1 1 ${cx - rx} ${cy}A${rx} ${ry} 0 1 1 ${cx + rx} ${cy}Z`);
function rectCmds(x, y, w, h, r) {
  r = Math.min(r || 0, w / 2, h / 2);
  if (!r) return [["M", x, y], ["L", x + w, y], ["L", x + w, y + h], ["L", x, y + h], ["Z"]];
  return parsePathD(`M${x + r} ${y}L${x + w - r} ${y}A${r} ${r} 0 0 1 ${x + w} ${y + r}L${x + w} ${y + h - r}A${r} ${r} 0 0 1 ${x + w - r} ${y + h}` +
    `L${x + r} ${y + h}A${r} ${r} 0 0 1 ${x} ${y + h - r}L${x} ${y + r}A${r} ${r} 0 0 1 ${x + r} ${y}Z`);
}
const fmt = v => String(+v.toFixed(2));
function cmdsToString(cmds, m) {
  return cmds.map(c => {
    if (c[0] === "Z") return "Z";
    const pts = []; for (let i = 1; i < c.length; i += 2) pts.push(...ap(m, [c[i], c[i + 1]]));
    return c[0] + pts.map(fmt).join(" ");
  }).join("");
}

/* ---------- Markup durchgehen ---------- */
const ROLE = { ph: "person", pn: "near", pf: "person", e: "equip", ef: "equipFill", ed: "equipDeep", w: "weight", wr: "ring", hub: "hole", hubl: "line" };
function convert(markup) {
  const layers = [], stack = [I];
  for (const [tag] of markup.matchAll(/<\/?[a-z]+[^>]*>/g)) {
    if (tag.startsWith("</g")) { stack.pop(); continue; }
    const name = tag.match(/^<(\w+)/)[1];
    const attr = k => { const r = tag.match(new RegExp(`\\s${k}="([^"]*)"`)); return r ? r[1] : undefined; };
    if (name === "g") { stack.push(mul(stack[stack.length - 1], parseTransform(attr("transform")))); continue; }
    const m = mul(stack[stack.length - 1], parseTransform(attr("transform")));
    const scale = Math.sqrt(Math.abs(m[0] * m[3] - m[1] * m[2]));
    const cls = attr("class"); let role = ROLE[cls];
    if (!role) throw new Error("Klasse " + cls + " in " + tag);
    let cmds;
    const n = k => Number(attr(k) || 0);
    if (name === "path") cmds = parsePathD(attr("d"));
    else if (name === "circle") cmds = circleCmds(n("cx"), n("cy"), n("r"));
    else if (name === "ellipse") cmds = circleCmds(n("cx"), n("cy"), n("rx"), n("ry"));
    else if (name === "rect") cmds = rectCmds(n("x"), n("y"), n("width"), n("height"), n("rx"));
    else if (name === "line") cmds = [["M", n("x1"), n("y1")], ["L", n("x2"), n("y2")]];
    else if (name === "polyline") cmds = attr("points").trim().split(/\s+/).map((p, i) => [i ? "L" : "M", ...p.split(",").map(Number)]);
    else throw new Error("Element " + name);
    let width = 0;
    if (role === "equip") width = Number(attr("stroke-width") || 2.6);
    if (role === "ring") width = 0.5;
    if (role === "line") width = 0.7;
    if (role === "near") width = 0.8;
    if (role === "equip" && attr("opacity")) role = "floor";
    layers.push(`${role} ${fmt(width * scale)} ${cmdsToString(cmds, m)}`);
  }
  return layers;
}

let swift = `// Automatisch erzeugt aus design/uebungs-icons/entwurf.html mit design/uebungs-icons/export.js.
// Nicht von Hand ändern: Figur im Entwurf anpassen und neu exportieren.
// Jede Zeile: Rolle, Strichbreite (0 = Fläche), Pfad in einem 48 × 48-Raster (nur M, L, C, Z).

enum ExerciseFigureData {
    static let figures: [String: String] = [
`;
for (const [name] of EX) {
  const layers = convert(FIG[name]);
  swift += `        ${JSON.stringify(name)}: """\n${layers.map(l => "        " + l).join("\n")}\n        """,\n`;
}
swift += `    ]\n}\n`;
fs.writeFileSync(out, swift);
console.log("Figuren:", EX.length, "Bytes:", swift.length);
