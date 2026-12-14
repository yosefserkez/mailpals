// The email stylesheet (DESIGN.md, "Email"). Premailer copies every rule that matches an
// element into its style attribute, so this build is small on purpose:
// - no preflight and no base layer: Tailwind's `*` rule carries ~40 --tw-* variables, and
//   premailer put them on every element. That made a 12 KB newsletter 136 KB, past Gmail's
//   102 KB clip.
// - no opacity variables: colours come out as plain values mail clients understand.
// - the design tokens as hex, the light values. Same names as the web (text-ink,
//   bg-sheet…), so a mail view reads like a page view.
// Built by `bin/rails tailwindcss:build` (lib/tasks/mailer_css.rake) into
// lib/assets/builds/mailer.css, outside app/assets so web pages never load it.
module.exports = {
  content: [
    './app/views/layouts/mailer.html.erb',
    './app/views/mailer/**/*.erb',
    './app/views/*_mailer/**/*.erb',
  ],
  corePlugins: {
    preflight: false,
    textOpacity: false,
    backgroundOpacity: false,
    borderOpacity: false,
    divideOpacity: false,
    placeholderOpacity: false,
    ringOpacity: false,
  },
  theme: {
    extend: {
      colors: {
        paper: '#f3ebd8',
        sheet: '#fdf8ec',
        ink: '#1f1c18',
        muted: '#6a645a',
        faint: '#8c8579',
        rule: '#e6dcc5',
        accent: '#b8262f',
        action: { DEFAULT: '#1f1c18', ink: '#fdf8ec' },
        success: '#1b7040',
        highlight: '#fbefc4',
      },
      fontFamily: {
        serif: ['Georgia', '"Times New Roman"', 'serif'],
        sans: ['-apple-system', 'BlinkMacSystemFont', '"Segoe UI"', 'Helvetica', 'Arial', 'sans-serif'],
      },
    },
  },
  plugins: [],
}
