// Map sketch behind the wheel: their base on top (red), ours at the
// bottom (blue), mid between. Each base uses the wheel's own "pyramid"
// (flag room top, roof top right, tunnel top left, GY bottom left, ramp
// bottom right), so the sketch trains the same hand movement as the wheel.
// It is a schematic, not a map of the game. On the page it sits in the
// round minimap frame, zoomed on the zone of the situation.
//
// Arathi Basin (drawArathi): the 5 bases where the wheel puts them, north
// up (ST north-west, GM north-east, BS centre, LM south-west, FARM
// south-east), our start in the north-west corner, theirs in the
// south-east. A base is coloured by who holds it: blue ours, red theirs,
// grey neutral.

const SVG = "http://www.w3.org/2000/svg";

const LAYOUT = { FR: [0, -1], ROOF: [0.95, -0.42], TUN: [-0.95, -0.42], GY: [-0.62, 0.72], RAMP: [0.62, 0.72] };
const NAMES = { FR: "flag room", ROOF: "roof", TUN: "tunnel", GY: "graveyard", RAMP: "ramp", MID: "mid" };
const COLORS = { ours: "#52a1ff", theirs: "#e6383a", mid: "#d8d2c4" };

function el(name, attrs, parent) {
  const node = document.createElementNS(SVG, name);
  for (const [k, v] of Object.entries(attrs)) node.setAttribute(k, v);
  if (parent) parent.appendChild(node);
  return node;
}

function zoneCenter(side, place) {
  if (side === "mid" || place === "MID") return [500, 500];
  const [dx, dy] = LAYOUT[place];
  const cy = side === "theirs" ? 205 : 795;
  return [500 + dx * 150, cy + dy * 110];
}

// scene = "<marker>[:count] <side> <place>", see situations.txt (in
// Arathi Basin: "<marker>[:count] <owner> <base>", situations-ab.txt).
export function parseScene(text) {
  const [markerPart = "", side = "mid", place = "MID"] = (text || "").trim().split(/\s+/);
  const [marker, count] = markerPart.split(":");
  return { marker, count: count === undefined ? null : Number(count), side, place: place.toUpperCase() };
}

// Square view centred on the zone of the situation, like a minimap
// centred on the player.
const VIEW = 470;
function viewBox(scene) {
  const side = scene ? scene.side : "mid";
  const cy = side === "theirs" ? 215 : side === "ours" ? 785 : 500;
  return `${500 - VIEW / 2} ${cy - VIEW / 2} ${VIEW} ${VIEW}`;
}

export function drawScene(container, scene, iconUrl, map = "WSG") {
  if (map === "AB") {
    drawArathi(container, scene, iconUrl);
    return;
  }
  container.textContent = "";
  const svg = el("svg", { viewBox: viewBox(scene), preserveAspectRatio: "xMidYMid meet" }, container);
  // the road from one base to the other
  el("path", { d: "M500 -100 L500 1100", stroke: "#b49a6a", "stroke-opacity": 0.18, "stroke-width": 46 }, svg);

  const base = (side) => {
    const g = el("g", { opacity: 0.9 }, svg);
    const color = COLORS[side];
    const cy = side === "theirs" ? 205 : 795;
    el("rect", { x: 250, y: cy - 175, width: 500, height: 330, rx: 26, fill: "#0c0f08", "fill-opacity": 0.45,
      stroke: color, "stroke-opacity": 0.35, "stroke-width": 2 }, g);
    const label = el("text", { x: 500, y: side === "theirs" ? cy - 190 : cy + 205, "text-anchor": "middle",
      fill: color, "fill-opacity": 0.9, "font-size": 26, "letter-spacing": 4, "font-family": "Marcellus, serif" }, g);
    label.textContent = side === "theirs" ? "THEIR BASE" : "OUR BASE";
    for (const place of Object.keys(LAYOUT)) {
      const [x, y] = zoneCenter(side, place);
      const hot = scene && scene.side === side && scene.place === place;
      el("circle", { cx: x, cy: y, r: hot ? 50 : 40, fill: color, "fill-opacity": hot ? 0.4 : 0.14,
        stroke: color, "stroke-opacity": hot ? 1 : 0.4, "stroke-width": hot ? 4 : 2 }, g);
      const t = el("text", { x, y: y + 72, "text-anchor": "middle", fill: hot ? "#ffd100" : "#f2efe6",
        "fill-opacity": hot ? 1 : 0.75, "font-size": 27, "font-family": "Marcellus, serif",
        stroke: "#000", "stroke-width": 4, "paint-order": "stroke" }, g);
      t.textContent = NAMES[place];
    }
  };
  base("theirs");
  base("ours");

  const midHot = scene && (scene.side === "mid" || scene.place === "MID");
  el("path", { d: "M500 375 L500 625", stroke: "#d8d2c4", "stroke-opacity": 0.12, "stroke-width": 14, "stroke-dasharray": "2 14", "stroke-linecap": "round" }, svg);
  el("circle", { cx: 500, cy: 500, r: midHot ? 54 : 44, fill: COLORS.mid, "fill-opacity": midHot ? 0.3 : 0.06,
    stroke: COLORS.mid, "stroke-opacity": midHot ? 0.9 : 0.35, "stroke-width": midHot ? 4 : 2 }, svg);
  const mt = el("text", { x: 562, y: 510, fill: midHot ? "#ffd100" : "#f2efe6", "fill-opacity": midHot ? 1 : 0.75,
    "font-size": 27, "font-family": "Marcellus, serif", stroke: "#000", "stroke-width": 4, "paint-order": "stroke" }, svg);
  mt.textContent = "mid";

  if (!scene || !scene.marker) return;
  const [x, y] = zoneCenter(scene.side, scene.place);
  // Carriers are named in their own frames under the minimap, so their
  // markers carry no text; counts and "flag home" do.
  const marker = (icon, color, label) => {
    el("image", { href: iconUrl(icon), x: x - 30, y: y - 30, width: 60, height: 60,
      style: `filter: drop-shadow(0 0 6px ${color})` }, svg);
    if (label) {
      const t = el("text", { x, y: y - 46, "text-anchor": "middle", fill: color, "font-size": 28, "font-weight": 700,
        "font-family": "Marcellus, serif", stroke: "#000", "stroke-width": 5, "paint-order": "stroke" }, svg);
      t.textContent = label;
    }
  };
  const dots = (n, color) => {
    for (let i = 0; i < Math.min(n, 10); i++) {
      const a = (i / Math.max(n, 1)) * Math.PI * 2;
      el("circle", { cx: x + Math.cos(a) * 28, cy: y + Math.sin(a) * 28, r: 9, fill: color, stroke: "#000", "stroke-width": 2 }, svg);
    }
    const t = el("text", { x: x + (x > 560 ? -56 : 56), y: y + 10, "text-anchor": x > 560 ? "end" : "start", fill: color,
      "font-size": 30, "font-weight": 700, "font-family": "Marcellus, serif", stroke: "#000", "stroke-width": 5, "paint-order": "stroke" }, svg);
    t.textContent = n === 0 ? "nobody" : `×${n}`;
  };
  switch (scene.marker) {
    case "efc": marker("efc", COLORS.theirs); break;
    case "fc": marker("flag", COLORS.ours); break;
    case "you": marker("flag", COLORS.ours, "YOU"); break;
    case "cap": marker("cap", "#ffd84d", "flag home"); break;
    case "enemies": dots(scene.count ?? 1, COLORS.theirs); break;
    case "allies": dots(scene.count ?? 1, COLORS.ours); break;
  }
}

// ---------------------------------------------------------------------------
// Arathi Basin
// ---------------------------------------------------------------------------

const AB_BASES = {
  ST: { at: [290, 285], name: "stables", icon: "st" },
  GM: { at: [715, 270], name: "gold mine", icon: "gm" },
  BS: { at: [500, 500], name: "blacksmith", icon: "bs" },
  LM: { at: [280, 715], name: "lumber mill", icon: "lm" },
  FARM: { at: [710, 730], name: "farm", icon: "farm" },
};
const AB_STARTS = { ours: [95, 95], theirs: [905, 905] };
const AB_ROADS = [["BS", "ST"], ["BS", "GM"], ["BS", "LM"], ["BS", "FARM"], ["ST", "LM"], ["GM", "FARM"]];
const OWNER_COLORS = { ours: COLORS.ours, theirs: COLORS.theirs, neutral: "#a9a49a" };
const AB_VIEW = 500;

function abViewBox(scene) {
  const base = scene && AB_BASES[scene.place];
  if (!base) return "0 0 1000 1000";
  const clamp = (v) => Math.max(AB_VIEW / 2 - 40, Math.min(1040 - AB_VIEW / 2, v));
  const [x, y] = base.at;
  return `${clamp(x) - AB_VIEW / 2} ${clamp(y) - AB_VIEW / 2} ${AB_VIEW} ${AB_VIEW}`;
}

export function drawArathi(container, scene, iconUrl) {
  container.textContent = "";
  const svg = el("svg", { viewBox: abViewBox(scene), preserveAspectRatio: "xMidYMid meet" }, container);
  const text = (x, y, label, attrs = {}) => {
    const t = el("text", { x, y, "text-anchor": "middle", fill: "#f2efe6", "fill-opacity": 0.75, "font-size": 27,
      "font-family": "Marcellus, serif", stroke: "#000", "stroke-width": 4, "paint-order": "stroke", ...attrs }, svg);
    t.textContent = label;
    return t;
  };
  el("rect", { x: -100, y: -100, width: 1200, height: 1200, fill: "#0c0f08", "fill-opacity": 0.25 }, svg);
  const road = (a, b) => el("path", { d: `M${a[0]} ${a[1]} L${b[0]} ${b[1]}`, stroke: "#b49a6a", "stroke-opacity": 0.18,
    "stroke-width": 34, "stroke-linecap": "round" }, svg);
  for (const [a, b] of AB_ROADS) road(AB_BASES[a].at, AB_BASES[b].at);
  road(AB_STARTS.ours, AB_BASES.ST.at);
  road(AB_STARTS.theirs, AB_BASES.FARM.at);
  for (const [side, [x, y]] of Object.entries(AB_STARTS)) {
    el("rect", { x: x - 70, y: y - 50, width: 140, height: 100, rx: 18, fill: "#0c0f08", "fill-opacity": 0.45,
      stroke: COLORS[side], "stroke-opacity": 0.45, "stroke-width": 2 }, svg);
    text(x, y + 9, side === "ours" ? "OUR START" : "THEIR START", { fill: COLORS[side], "font-size": 19, "letter-spacing": 2, "fill-opacity": 0.9 });
  }

  for (const [key, base] of Object.entries(AB_BASES)) {
    const [x, y] = base.at;
    const hot = scene && scene.place === key;
    const owner = hot ? scene.side : "neutral";
    const color = OWNER_COLORS[owner] || OWNER_COLORS.neutral;
    el("circle", { cx: x, cy: y, r: hot ? 66 : 54, fill: color, "fill-opacity": hot ? 0.38 : 0.12,
      stroke: color, "stroke-opacity": hot ? 1 : 0.4, "stroke-width": hot ? 5 : 3 }, svg);
    el("image", { href: iconUrl(base.icon), x: x - 36, y: y - 36, width: 72, height: 72, opacity: hot ? 1 : 0.55 }, svg);
    // the hot base's name goes below the dots drawn around it
    text(x, y + (hot && scene.marker ? 138 : 100), base.name, { "font-size": 32, ...(hot ? { fill: "#ffd100", "fill-opacity": 1 } : {}) });
  }

  if (!scene || !scene.marker || !AB_BASES[scene.place]) return;
  const [x, y] = AB_BASES[scene.place].at;
  const color = scene.marker === "allies" ? COLORS.ours : COLORS.theirs;
  const n = scene.count ?? 1;
  for (let i = 0; i < Math.min(n, 10); i++) {
    const a = (i / Math.max(n, 1)) * Math.PI * 2 - Math.PI / 2;
    el("circle", { cx: x + Math.cos(a) * 86, cy: y + Math.sin(a) * 86, r: 12, fill: color, stroke: "#000", "stroke-width": 2 }, svg);
  }
  const right = x < 600;
  const label = n === 0 ? "nobody" : `×${n}`;
  text(x + (right ? 112 : -112), y + 12, label, { "text-anchor": right ? "start" : "end", fill: color, "fill-opacity": 1,
    "font-size": 36, "font-weight": 700, "stroke-width": 5 });
  if (scene.marker === "capping") {
    text(x, y - 112, "capping!", { fill: "#ffd84d", "fill-opacity": 1, "font-size": 34, "font-weight": 700, "stroke-width": 5 });
  }
}
