// Remakes the app icons from the logo's planet: the gridded red globe and its speckled ring,
// with no wordmark, so it reads as one shape on a home screen or in a notification.
// Needs Playwright with Chromium:   node script/app_icons.js
//   public/icon.svg                 the favicon: the planet in white on red, filling the square
//   public/icon.png                 512px, the PNG favicon
//   public/icons/icon-{192,512}.png the installed app (manifest, push fallback)
//   public/icons/apple-touch-icon.png  180px, iOS home screen
//   public/icons/maskable-512.png   Android, the planet inside the safe zone
//   public/icons/badge-planet-96.png   the notification badge: white on transparent; Android
//                                      uses only its shape, so the grid is cut out of it
//   public/favicon.ico              32px
const { chromium } = require("playwright")
const fs = require("fs")
const path = require("path")
const { execFileSync } = require("child_process")

const root = path.join(__dirname, "..")
// The logo's colours (app/assets/images/mailpals_logo.png).
const red = "#e42a34", ink = "#0b1220", speck = "#fffff5", paper = "#f6f3ec"

// The planet in a 100×100 box. scale sets how much of the box it fills.
function planet({ fill = red, line = ink, ring = ink, dots = speck, scale = 0.42, id = "p", solid = false, outline = 3 }) {
  const cx = 120, cy = 75, r = 56, rx = 92, ry = 27, w = 15, tilt = -18
  const lats = [-0.66, -0.36, -0.12, 0.12, 0.36, 0.66].map((f) => {
    const y = cy + f * r, half = Math.sqrt(r * r - (f * r) ** 2)
    return `<line x1="${cx - half}" x2="${cx + half}" y1="${y}" y2="${y}"/>`
  }).join("")
  const lons = [0.25, 0.55, 0.82].map((f) => `<ellipse cx="${cx}" cy="${cy}" rx="${r * f}" ry="${r}"/>`).join("") +
    `<line x1="${cx}" x2="${cx}" y1="${cy - r}" y2="${cy + r}"/>`
  const ringPaint = solid ? ring : `url(#${id}s)`
  return `<defs>
    <pattern id="${id}s" width="9" height="9" patternUnits="userSpaceOnUse"><rect width="9" height="9" fill="${ring}"/><circle cx="2" cy="3" r=".7" fill="${dots}"/><circle cx="6.5" cy="7" r=".55" fill="${dots}"/><circle cx="7" cy="1.5" r=".4" fill="${dots}"/></pattern>
    <clipPath id="${id}c"><circle cx="${cx}" cy="${cy}" r="${r}"/></clipPath>
    <clipPath id="${id}f"><rect x="0" y="${cy}" width="300" height="200"/></clipPath>
  </defs>
  <g transform="translate(50 50) scale(${scale}) translate(${-cx} ${-cy})"><g transform="rotate(${tilt} ${cx} ${cy})">
    <ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="none" stroke="${ringPaint}" stroke-width="${w}"/>
    <circle cx="${cx}" cy="${cy}" r="${r}" fill="${fill}" stroke="${line}" stroke-width="${outline}"/>
    <g clip-path="url(#${id}c)" transform="rotate(${-tilt} ${cx} ${cy})" fill="none" stroke="${line}" stroke-width="${solid ? 3.4 : 2.4}">${lats}${lons}</g>
    <g clip-path="url(#${id}f)">
      <g clip-path="url(#${id}c)"><ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="none" stroke="${solid ? "#000" : fill}" stroke-width="${w + 8}"/></g>
      <ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="none" stroke="${ringPaint}" stroke-width="${w}"/>
    </g>
  </g></g>`
}
const sparkle = (x, y, s, c) =>
  `<path transform="translate(${x} ${y}) scale(${s})" fill="${c}" d="M0-10C.8-3 3-.8 10 0 3 .8.8 3 0 10-.8 3-3 .8-10 0-3-.8-.8-3 0-10z"/>`
const svg = (body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" width="512" height="512">${body}</svg>`

// The app icon: the planet on paper, with the logo's two sparkles. scale shrinks it for
// the maskable safe zone; rounded is for the favicon (the OS rounds app icons itself).
const icon = ({ scale = 0.42, rounded = false } = {}) =>
  svg(`<rect width="100" height="100" ${rounded ? 'rx="22"' : ""} fill="${paper}"/>${planet({ scale })}` +
    sparkle(50 + 30 * scale / 0.42, 50 - 32 * scale / 0.42, 0.55 * scale / 0.42, ink) +
    sparkle(50 - 32 * scale / 0.42, 50 + 34 * scale / 0.42, 0.4 * scale / 0.42, ink))

// The browser tab: the planet as one bold white shape, no grid (it's noise at 16px), and
// the two sparkles, on the logo's red filling the square, so it holds its own next to other
// tabs. The gap in front of the ring is cut out, so the red shows through.
const favicon = (scale = 0.47) => svg(`<defs><mask id="m"><rect width="100" height="100" fill="#000"/>
  ${planet({ fill: "#fff", line: "#fff", ring: "#fff", solid: true, id: "t", scale, outline: 0 })}
  ${sparkle(50 + 30 * scale / 0.42, 50 - 33 * scale / 0.42, 0.85 * scale / 0.42, "#fff")}
  ${sparkle(50 - 32 * scale / 0.42, 50 + 32 * scale / 0.42, 0.65 * scale / 0.42, "#fff")}</mask></defs>
  <rect width="100" height="100" rx="16" fill="${red}"/>
  <rect width="100" height="100" fill="#fff" mask="url(#m)"/>`)

// The badge: one colour, the planet's shape with the grid cut out of it.
const badge = () => svg(`<defs><mask id="m"><rect width="100" height="100" fill="#000"/>
  ${planet({ fill: "#fff", line: "#000", ring: "#fff", solid: true, id: "k", scale: 0.5 })}</mask></defs>
  <rect width="100" height="100" fill="#fff" mask="url(#m)"/>`)

;(async () => {
  fs.writeFileSync(path.join(root, "public/icon.svg"),
    "<!-- MailPals' browser tab icon: the logo's planet and sparkles, white on red. Made by script/app_icons.js. -->\n" + favicon() + "\n")
  const browser = await chromium.launch()
  const page = await browser.newPage()
  const shoot = async (markup, size, file, transparent = false) => {
    await page.setViewportSize({ width: size, height: size })
    await page.setContent(`<style>html,body{margin:0;background:transparent}svg{display:block;width:${size}px;height:${size}px}</style>${markup}`)
    await page.screenshot({ path: path.join(root, file), omitBackground: transparent })
    console.log(file)
  }
  await shoot(favicon(), 512, "public/icon.png", true)
  await shoot(icon(), 512, "public/icons/icon-512.png")
  await shoot(icon(), 192, "public/icons/icon-192.png")
  await shoot(icon(), 180, "public/icons/apple-touch-icon.png")
  await shoot(icon({ scale: 0.34 }), 512, "public/icons/maskable-512.png")
  await shoot(badge(), 96, "public/icons/badge-planet-96.png", true)
  await shoot(favicon(), 32, "tmp/favicon-32.png", true)
  await browser.close()
  // favicon.ico: a PNG inside an ICO wrapper, which every browser reads.
  const png = fs.readFileSync(path.join(root, "tmp/favicon-32.png"))
  const head = Buffer.alloc(22)
  head.writeUInt16LE(0, 0); head.writeUInt16LE(1, 2); head.writeUInt16LE(1, 4)
  head.writeUInt8(32, 6); head.writeUInt8(32, 7); head.writeUInt16LE(1, 10); head.writeUInt16LE(32, 12)
  head.writeUInt32LE(png.length, 14); head.writeUInt32LE(22, 18)
  fs.writeFileSync(path.join(root, "public/favicon.ico"), Buffer.concat([head, png]))
  console.log("public/favicon.ico")
})()
