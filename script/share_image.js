// Remakes the link-preview picture (shared/_meta_tags): the logo and the front page's
// headline on paper. Needs Playwright with Chromium:   node script/share_image.js
//   app/assets/images/share.png  1200×630
const { chromium } = require("playwright")
const fs = require("fs")
const path = require("path")

const root = path.join(__dirname, "..")
const data = (file, type) => `data:${type};base64,${fs.readFileSync(path.join(root, file)).toString("base64")}`
const letter = fs.readFileSync(path.join(root, "app/assets/doodles/letter.svg"), "utf8")

;(async () => {
  const browser = await chromium.launch()
  const page = await browser.newPage({ viewport: { width: 1200, height: 630 } })
  await page.setContent(`<style>
    @font-face { font-family: "Source Serif 4"; src: url(${data("app/assets/fonts/source-serif-4-roman.woff2", "font/woff2")}); font-weight: 200 900 }
    body { margin: 0; background: #f6f3ec; color: #1f1c18; font-family: "Source Serif 4" }
    main { box-sizing: border-box; width: 1200px; height: 630px; padding: 72px 80px; display: flex; flex-direction: column; justify-content: space-between }
    h1 { margin: 0; max-width: 1000px; font-size: 92px; line-height: 1.04; font-weight: 600; letter-spacing: -0.025em }
    p { margin: 0; font-size: 34px; color: #6a645a }
    header, footer { display: flex; justify-content: space-between; align-items: center }
    img { width: 210px } svg { width: 150px; height: 150px } .doodle-tint { fill: rgba(184, 38, 47, 0.55) }
  </style><main>
    <header><img src="${data("app/assets/images/mailpals_logo_rect.png", "image/png")}">${letter}</header>
    <h1>A letter your people write together.</h1>
    <footer><p>Private group newsletters for friends, families and teams</p></footer>
  </main>`)
  await page.evaluate(() => document.fonts.ready)
  await page.screenshot({ path: path.join(root, "app/assets/images/share.png") })
  await browser.close()
})()
