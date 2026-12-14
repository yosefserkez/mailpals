// Remakes the PNG copies of the doodles (app/assets/doodles/*.svg), after you add or
// change one. Needs Playwright with Chromium:   node script/doodle_pngs.js
//   app/assets/images/doodles/<name>.png  96px, transparent, light colours: for email.
//   public/icons/doodles/<name>.png      192px on a paper tile: the picture on a push.
const { chromium } = require("playwright")
const fs = require("fs")
const path = require("path")

const root = path.join(__dirname, "..")
const source = path.join(root, "app/assets/doodles")
const ink = "#1f1c18", tint = "rgba(184, 38, 47, 0.55)", paper = "#f3ebd8"

;(async () => {
  const browser = await chromium.launch()
  const page = await browser.newPage({ deviceScaleFactor: 2 })
  for (const file of fs.readdirSync(source).filter((f) => f.endsWith(".svg")).sort()) {
    const name = path.basename(file, ".svg")
    const svg = fs.readFileSync(path.join(source, file), "utf8")
    const style = `<style>html,body{margin:0;background:transparent}#d{color:${ink};width:48px;height:48px}#d svg{width:48px;height:48px;display:block}.doodle-tint{fill:${tint}}
      #t{width:96px;height:96px;background:${paper};display:grid;place-items:center;color:${ink}}#t svg{width:68px;height:68px;display:block}</style>`
    await page.setContent(`${style}<div id="d">${svg}</div><div id="t">${svg}</div>`)
    await page.locator("#d").screenshot({ path: path.join(root, "app/assets/images/doodles", `${name}.png`), omitBackground: true })
    await page.locator("#t").screenshot({ path: path.join(root, "public/icons/doodles", `${name}.png`) })
    console.log(name)
  }
  await browser.close()
})()
