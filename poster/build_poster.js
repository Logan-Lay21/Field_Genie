const pptxgen = require("pptxgenjs");
const { applyTheme } = require("/Users/loganlay/.claude/skills/synced/31633b6c-d803-478c-b720-73a88b5cde94_556fb655-985a-438e-bc64-ca9d3e711048/pptx/scripts/apply_theme.js");

const FIG = "/Users/loganlay/Field_Genie/figures/poster/";
const OUT = "/Users/loganlay/Field_Genie/poster/FieldGenie_poster_24x36.pptx";

// Layout is designed on a 54 x 36 "design canvas" (same 3:2 shape as the print)
// and every position, size and font is scaled by K on the way out, so the
// printed poster is 36 x 24 inches.
const DW = 54, K = 24 / 36;

const THEME = {
  name: "FieldGenie",
  headFontFace: "Cambria",
  bodyFontFace: "Calibri",
  colors: {
    dk1: "1F2A1F", lt1: "FFFFFF", dk2: "2C5F2D", lt2: "EEF3E6",
    accent1: "2C5F2D", accent2: "97BC62", accent3: "257DE0", accent4: "F47230",
    accent5: "6B6B6B", accent6: "C9A227", hlink: "257DE0", folHlink: "6B6B6B",
  },
};

const pres = new pptxgen();
pres.defineLayout({ name: "POSTER", width: 36, height: 24 });
pres.layout = "POSTER";
pres.theme = { headFontFace: THEME.headFontFace, bodyFontFace: THEME.bodyFontFace };
pres.title = "FieldGenie poster";
const C = pres.SchemeColor;

pres.defineSlideMaster({
  title: "Poster",
  background: { color: "FFFFFF" },
  objects: [],
});

const slide = pres.addSlide({ masterName: "Poster" });
const sc = (o) => {
  const r = { ...o };
  for (const k of ["x", "y", "w", "h", "rectRadius", "fontSize", "paraSpaceAfter"]) if (typeof r[k] === "number") r[k] = r[k] * K;
  return r;
};
const s = {
  addText: (t, o) => slide.addText(t, sc(o)),
  addShape: (sh, o) => slide.addShape(sh, sc(o)),
  addImage: (o) => slide.addImage(sc(o)),
};

// ---- grid ----
const M = 1.0, GAP = 0.85;
const COLW = (DW - 2 * M - 2 * GAP) / 3;           // ~16.8 design units
const X = [M, M + COLW + GAP, M + 2 * (COLW + GAP)];
const TOP = 6.6;

const H = (text, x, y, w = COLW) =>
  s.addText(text, { x, y, w, h: 1.1, fontFace: THEME.headFontFace, fontSize: 54, bold: true,
    color: C.text2, margin: 0, valign: "bottom", isTextBox: true, objectName: "Header " + text });

const P = (runs, x, y, w, h, size = 30, opts = {}) =>
  s.addText(runs, { x, y, w, h, fontSize: size, color: C.text1, margin: 0, valign: "top",
    paraSpaceAfter: 10, isTextBox: true, ...opts });

const CAP = (text, x, y, w, h) =>
  s.addText(text, { x, y, w, h, fontSize: 24, italic: true, color: "555555", margin: 0,
    valign: "top", isTextBox: true });

// ---- title block ----
s.addText("FieldGenie: Forecasting Barley Yield from Space", {
  x: M, y: 0.9, w: DW - 2 * M, h: 2.2, fontFace: THEME.headFontFace, fontSize: 110, bold: true,
  color: C.text2, margin: 0, valign: "middle", isTextBox: true, objectName: "Title",
});
s.addText("Can in-season Sentinel-2 NDVI predict East Idaho county barley yields before harvest?", {
  x: M, y: 3.15, w: DW - 2 * M, h: 1.2, fontSize: 48, color: C.text1, margin: 0, isTextBox: true,
  objectName: "Subtitle",
});
s.addText("Logan Lay  ·  DS 499 Senior Project  ·  BYU-Idaho  ·  Fall 2026", {
  x: M, y: 4.4, w: DW - 2 * M, h: 0.9, fontSize: 34, color: "555555", margin: 0, isTextBox: true,
  objectName: "Byline",
});

// =========================== COLUMN 1 ===========================
let x = X[0], y = TOP;
H("The question", x, y); y += 1.3;
P([
  { text: "Farmers make marketing and input decisions months before harvest, but official yield numbers only arrive after the season ends. Sentinel-2 photographs every field every few days. ", options: {} },
  { text: "If crop greenness (NDVI) tracks final yield, a farmer could get an early read on their season.", options: { bold: true } },
], x, y, COLW, 2.9);
y += 3.1;

H("Data", x, y); y += 1.3;
P([
  { text: "Sentinel-2 surface reflectance, 2020-2025, via Google Earth Engine", options: { bullet: true, breakLine: true } },
  { text: "Cloud Score+ cloud masking", options: { bullet: true, breakLine: true } },
  { text: "USDA Cropland Data Layer (CDL) for a small-grain mask (barley + spring wheat)", options: { bullet: true, breakLine: true } },
  { text: "USDA NASS county barley yields (bu/ac)", options: { bullet: true, breakLine: true } },
  { text: "5 East Idaho counties: Madison, Jefferson, Bonneville, Fremont, Bingham", options: { bullet: true } },
], x, y, COLW, 3.9, 28);
y += 4.1;

H("Pipeline", x, y); y += 1.4;
const steps = [
  ["Clean", "Mask clouds, compute NDVI for every image"],
  ["Mask", "Keep only last year's grain fields (prior-year CDL), so it works mid-season"],
  ["Weekly", "Weekly median composite, averaged over each county, starting April 1"],
  ["Smooth", "3-week rolling median knocks out cloud spikes"],
  ["Summarize", "Mean NDVI from week 8 to the forecast cutoff"],
  ["Model", "Linear regression, scored with leave-one-year-out CV"],
];
const stepH = 1.4, stepGap = 0.22, badge = 1.15;
steps.forEach(([title, body], i) => {
  const sy = y + i * (stepH + stepGap);
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x, y: sy, w: COLW, h: stepH, rectRadius: 0.2,
    fill: { color: C.background2 }, line: { type: "none" }, objectName: "Step card " + (i + 1) });
  s.addShape(pres.shapes.OVAL, { x: x + 0.25, y: sy + (stepH - badge) / 2, w: badge, h: badge,
    fill: { color: C.accent1 }, line: { type: "none" }, objectName: "Step badge " + (i + 1) });
  s.addText(String(i + 1), { x: x + 0.25, y: sy + (stepH - badge) / 2, w: badge, h: badge,
    fontSize: 40, bold: true, color: C.background1, align: "center", valign: "middle", margin: 0,
    isTextBox: true });
  s.addText([
    { text: title + "  ", options: { bold: true, color: C.text2 } },
    { text: body, options: { color: C.text1 } },
  ], { x: x + 1.7, y: sy, w: COLW - 1.95, h: stepH, fontSize: 26, valign: "middle", margin: 0,
    isTextBox: true });
});
y += steps.length * (stepH + stepGap) + 0.2;
CAP("Why hold out whole years? Weather hits every county in the same year, so leaving out one county-year at a time would let the model peek at the season it is predicting.",
  x, y, COLW, 1.5);
y += 1.8;

H("Limitations & next steps", x, y); y += 1.3;
P([
  { text: "Small sample: 22 county-years, since NASS skips some counties in some years", options: { bullet: true, breakLine: true } },
  { text: "The July 22 cutoff was the best of 4 tried, so 10.9 bu/ac is a bit optimistic", options: { bullet: true, breakLine: true } },
  { text: "Next: the FieldGenie app (draw a field, see its NDVI curve vs. past seasons and a yield range), checked against 2019 yield-monitor data", options: { bullet: true } },
], x, y, COLW, 4.6, 26);

// =========================== COLUMN 2 ===========================
x = X[1]; y = TOP;
H("Greenness, season by season", x, y); y += 1.35;
const IW2 = 14.77, IX2 = x + (COLW - IW2) / 2;
const f1h = IW2 * (2850 / 4350);
s.addImage({ path: FIG + "fig1_county_curves.png", x: IX2, y, w: IW2, h: f1h,
  altText: "Smoothed weekly NDVI curves for five East Idaho counties, one panel per year 2020 to 2025" });
y += f1h + 0.2;
CAP("Smoothed weekly NDVI over each county's grain fields. Shaded band = the weeks the model uses (late May to the July 22 cutoff). Curves rise together and peak in early July; 2020 and 2023 peak highest.",
  x, y, COLW, 2.0);
y += 2.3;

H("Greener means more barley", x, y); y += 1.35;
const f2h = IW2 * (3000 / 4350);
s.addImage({ path: FIG + "fig2_ndvi_vs_yield.png", x: IX2, y, w: IW2, h: f2h,
  altText: "Scatter plot of mean NDVI versus NASS barley yield with fitted regression line, r = 0.80" });
y += f2h + 0.2;
CAP("Mean NDVI (weeks 8-16) vs. NASS barley yield for 22 county-years. Every +0.1 in NDVI ≈ +31 bu/ac (R² = 0.65, p < 0.001).",
  x, y, COLW, 1.6);

// =========================== COLUMN 3 ===========================
x = X[2]; y = TOP;
H("How good is the forecast?", x, y); y += 1.4;

// stat callouts
const stats = [
  ["10.9", "bu/ac typical error on held-out years"],
  ["34%", "less error than guessing an average year (16.5 → 10.9 bu/ac)"],
  ["0.80", "correlation, NDVI vs. yield"],
];
const sw = (COLW - 2 * 0.3) / 3, sh = 3.6;
stats.forEach(([num, lab], i) => {
  const sx = x + i * (sw + 0.3);
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x: sx, y, w: sw, h: sh, rectRadius: 0.2,
    fill: { color: C.background2 }, line: { type: "none" }, objectName: "Stat card " + (i + 1) });
  s.addText(num, { x: sx, y: y + 0.25, w: sw, h: 1.6, fontFace: THEME.headFontFace, fontSize: 80,
    bold: true, color: C.text2, align: "center", valign: "middle", margin: 0, isTextBox: true });
  s.addText(lab, { x: sx + 0.25, y: y + 1.9, w: sw - 0.5, h: 1.5, fontSize: 24, color: C.text1,
    align: "center", valign: "top", margin: 0, isTextBox: true });
});
y += sh + 0.4;

const IW3 = 15.2, IX3 = x + (COLW - IW3) / 2;
const f3h = IW3 * (2550 / 4350);
s.addImage({ path: FIG + "fig3_error_by_cutoff.png", x: IX3, y, w: IW3, h: f3h,
  altText: "Line chart of leave-one-year-out prediction error by forecast cutoff week, lowest at week 16 (10.9 bu/ac)" });
y += f3h + 0.2;
CAP("Leave-one-year-out error by forecast date. In late June, NDVI is no better than knowing each county's usual yield. By July 22 it beats it, so NDVI is catching good and bad years, not just telling counties apart. After that, ripening likely blurs the signal.",
  x, y, COLW, 2.6);
y += 2.9;

H("A catch: crop rotation", x, y); y += 1.35;
const f4h = IW3 * (1950 / 4350);
s.addImage({ path: FIG + "fig4_grain_retention.png", x: IX3, y, w: IW3, h: f4h,
  altText: "Bar chart of the share of each county's grain mask still in barley or spring wheat; Bingham 35%, others 57 to 66%" });
y += f4h + 0.2;
CAP("Last year's crop map makes in-season forecasts possible, but fields rotate. Only ~35% of Bingham's mask was still grain (much of it rotated to potatoes).",
  x, y, COLW, 1.6);

const outDir = require("path").dirname(OUT);
require("fs").mkdirSync(outDir, { recursive: true });

pres.writeFile({ fileName: OUT }).then(async () => {
  await applyTheme(OUT, THEME);
  console.log("wrote", OUT);
});
