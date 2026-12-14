const defaultTheme = require('tailwindcss/defaultTheme')

// The design system lives in DESIGN.md. Colours here are tokens: each reads a CSS variable
// from application.tailwind.css, which changes with the device's light or dark mode. Member
// pages use these names (text-ink, bg-sheet, border-rule…), never raw greys or hex values.
// Email can't read CSS variables, so mail views use MailerHelper::COLORS instead.
const token = (name) => `rgb(var(--${name}) / <alpha-value>)`

module.exports = {
  // Dark mode follows the device. There is no setting.
  darkMode: 'media',
  content: [
    './public/*.html',
    './app/helpers/**/*.rb',
    './app/javascript/**/*.js',
    './app/views/**/*.{erb,haml,html,slim}'
  ],
  theme: {
    extend: {
      colors: {
        paper: token('paper'),          // the page behind everything (the desk)
        sheet: token('sheet'),          // cards, the issue page, menus (a sheet of paper)
        ink: token('ink'),              // body text and headings
        muted: token('muted'),          // meta lines, hints, secondary text (4.5:1+)
        faint: token('faint'),          // control borders and decoration only, never text
        rule: token('rule'),            // hairlines and dividers
        accent: token('accent'),        // the MailPals red: issue numbers, small marks
        action: {                       // the ink: the one main button and links that act
          DEFAULT: token('action'),
          ink: token('action-ink'),
        },
        success: token('success'),      // green, only for done: Saved, Answered, Open
        danger: token('danger'),
        warning: token('warning'),
        highlight: token('highlight'),  // drafts, the comment you came to see

        // Brand colours, for the landing page and the logo's world only.
        'mailpals-green': '#098b40',
        'mailpals-blue': '#121314',
        'mailpals-white': '#fffff5',
        'mailpals-red': '#e02d38',
      },
      fontFamily: {
        sans: ['Inter var', ...defaultTheme.fontFamily.sans],
        serif: ['"Source Serif 4"', 'Georgia', 'Cambria', '"Times New Roman"', 'serif'],
      },
      // The type scale (DESIGN.md, "Type"). Sizes with their line heights.
      fontSize: {
        // A step under the browser's defaults: MailPals is a letter, not a billboard.
        // Form fields stay 16px (the forms plugin), or iOS zooms in on them.
        'meta': ['0.8125rem', { lineHeight: '1.4' }],        // 13px: datelines, counts, hints
        'sm': ['0.84375rem', { lineHeight: '1.35rem' }],     // 13.5px: labels, bylines
        'base': ['0.9375rem', { lineHeight: '1.45rem' }],    // 15px: interface text
        'lg': ['1.0625rem', { lineHeight: '1.6rem' }],       // 17px
        'xl': ['1.1875rem', { lineHeight: '1.65rem' }],      // 19px
        '2xl': ['1.375rem', { lineHeight: '1.8rem' }],       // 22px
        'reading': ['1.0625rem', { lineHeight: '1.65' }],    // 17px: answers and comments' parent
        'question': ['1.25rem', { lineHeight: '1.3' }],      // 20px: a question
        'title': ['1.5rem', { lineHeight: '1.2' }],          // 24px: a page title
        'masthead': ['2rem', { lineHeight: '1.1' }],         // 32px: the club's name on its issue
      },
      // prose-mailpals: long markdown (update posts) in the design's colours, light and dark.
      typography: {
        mailpals: {
          css: {
            '--tw-prose-body': 'rgb(var(--ink))',
            '--tw-prose-headings': 'rgb(var(--ink))',
            '--tw-prose-lead': 'rgb(var(--muted))',
            '--tw-prose-links': 'rgb(var(--ink))',
            '--tw-prose-bold': 'rgb(var(--ink))',
            '--tw-prose-counters': 'rgb(var(--muted))',
            '--tw-prose-bullets': 'rgb(var(--faint))',
            '--tw-prose-hr': 'rgb(var(--rule))',
            '--tw-prose-quotes': 'rgb(var(--ink))',
            '--tw-prose-quote-borders': 'rgb(var(--rule))',
            '--tw-prose-captions': 'rgb(var(--muted))',
            '--tw-prose-code': 'rgb(var(--ink))',
            '--tw-prose-pre-code': 'rgb(var(--ink))',
            '--tw-prose-pre-bg': 'rgb(var(--ink) / 0.05)',
          },
        },
      },
      maxWidth: {
        measure: '38rem', // about 65 characters of reading text
      },
      // "✓ Saved" on the Up next card shows for a moment, then fades.
      keyframes: {
        'fade-out': { '0%, 70%': { opacity: '1' }, '100%': { opacity: '0', visibility: 'hidden' } },
      },
      animation: {
        'fade-out': 'fade-out 2.5s ease-in forwards',
      },
    },
  },
  plugins: [
    require('@tailwindcss/forms'),
    require('@tailwindcss/typography'),
    require('@tailwindcss/container-queries'),
  ]
}
