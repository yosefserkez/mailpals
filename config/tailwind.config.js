const defaultTheme = require('tailwindcss/defaultTheme')

module.exports = {
  content: [
    './public/*.html',
    './app/helpers/**/*.rb',
    './app/javascript/**/*.js',
    './app/views/**/*.{erb,haml,html,slim}'
  ],
  theme: {
    extend: {
      colors: {
        'mailpals-green': '#098b40',
        'mailpals-blue': '#121314',
        'mailpals-white': '#fffff5',
        'mailpals-red': '#e02d38',
      },
      fontFamily: {
        sans: ['Inter var', ...defaultTheme.fontFamily.sans],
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