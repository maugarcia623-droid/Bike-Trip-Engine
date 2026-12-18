/** @type {import('tailwindcss').Config} */
export default {
  darkMode: 'class',
  content: [
    "./index.html",
    "./src/**/*.{js,ts,jsx,tsx}",
  ],
  theme: {
    extend: {
      spacing: {
        '4.5': '1.125rem', /* 18px — Industry standard minimum UI size step */
        '5.5': '1.375rem',
        '84': '21rem',
      },
      /* Allo variable weights (100–900): rounded data/headers stay bold at 700/800 */
      fontWeight: {
        semibold: '700',
        bold: '800',
        extrabold: '800',
      },
      colors: {
        canvas: 'rgb(var(--ds-canvas) / <alpha-value>)',
        well: 'rgb(var(--ds-well) / <alpha-value>)',
        card: 'rgb(var(--ds-card) / <alpha-value>)',
        pod: 'rgb(var(--ds-pod) / <alpha-value>)',
        chip: {
          DEFAULT: 'rgb(var(--ds-chip) / <alpha-value>)',
          hover: 'rgb(var(--ds-chip-hover) / <alpha-value>)',
        },
        elevated: 'rgb(var(--ds-elevated) / <alpha-value>)',
        ink: {
          DEFAULT: 'rgb(var(--ds-ink) / <alpha-value>)',
          secondary: 'rgb(var(--ds-ink-secondary) / <alpha-value>)',
          muted: 'rgb(var(--ds-ink-muted) / <alpha-value>)',
          inverse: 'rgb(var(--ds-ink-inverse) / <alpha-value>)',
        },
        volt: {
          DEFAULT: '#F2F455',
          dim: '#E2E442',
          lime: '#CAF164',
        },
        beacon: {
          red: '#FF3B30',
          orange: '#D94814',
          amber: '#F59E0B',
          lime: '#CAF164',
          green: '#3D9A00',
        },
        navbar: {
          DEFAULT: 'rgb(var(--ds-card) / <alpha-value>)',
          line: 'rgb(var(--ds-ink) / 0.1)',
        },
        dropdown: 'rgb(var(--ds-card) / <alpha-value>)',
        hairline: {
          DEFAULT: 'var(--ds-hairline)',
          subtle: 'var(--ds-hairline-subtle)',
          strong: 'var(--ds-hairline-strong)',
        },
      },
      zIndex: {
        '-1': '-1',
      },
      borderRadius: {
        '4xl': '1.5rem',    /* 24px — Floating bar concentric outer radius */
        card: '1.5rem',     /* 24px — Primary borderless cards */
        pod: '1.125rem',    /* 18px — Nested inner pods & sub-cards */
        'sub-pod': '0.75rem',/* 12px — Secondary nested elements inside pods */
      },
      fontFamily: {
        /* Rounded voice (Allo ROND 100): data, metrics, labels & headers — dotted zeroes, open figures, tailed l, typed arrows */
        sans: [
          ['"Allo"', 'system-ui', '-apple-system', 'BlinkMacSystemFont', 'sans-serif'],
          {
            fontVariationSettings: '"ROND" 100',
            fontFeatureSettings: '"clig" 1, "calt" 1, "ss03" 1, "cv03" 1, "cv05" 1',
          },
        ],
        mono: [
          ['"Allo"', 'system-ui', '-apple-system', 'BlinkMacSystemFont', 'sans-serif'],
          {
            fontVariationSettings: '"ROND" 100',
            fontFeatureSettings: '"clig" 1, "calt" 1, "ss03" 1, "cv03" 1, "cv05" 1',
          },
        ],
        /* Sharp voice (Allo ROND 0): comfortable reading text — paragraphs, placeholders, inputs — slashed zeroes, open figures, tailed l, typed arrows */
        body: [
          ['"Allo"', 'system-ui', '-apple-system', 'BlinkMacSystemFont', 'sans-serif'],
          {
            fontVariationSettings: '"ROND" 0',
            fontFeatureSettings: '"clig" 1, "calt" 1, "ss03" 1, "cv03" 1, "zero" 1',
          },
        ],
      },
      backdropBlur: {
        xs: '3px',
      },
      transitionTimingFunction: {
        'apple': 'cubic-bezier(0.16, 1, 0.3, 1)',
        'apple-spring': 'cubic-bezier(0.2, 0.9, 0.3, 1)',
        'apple-snappy': 'cubic-bezier(0.25, 1, 0.5, 1)',
      },
      boxShadow: {
        'beacon-volt': '0 0 12px 0 rgba(242, 244, 85, 0.45)',
        'beacon-lime': '0 0 12px 0 rgba(202, 241, 100, 0.45)',
        'beacon-amber': '0 0 12px 0 rgba(245, 158, 11, 0.45)',
        'beacon-red': '0 0 12px 0 rgba(255, 59, 48, 0.5)',
      },
      keyframes: {
        'fade-in': {
          '0%': { opacity: '0', transform: 'translateY(3px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        'apple-in': {
          '0%': { opacity: '0', transform: 'translateY(12px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        'apple-modal': {
          '0%': { opacity: '0', transform: 'scale(0.96) translateY(12px)' },
          '100%': { opacity: '1', transform: 'scale(1) translateY(0)' },
        },
        'apple-popover': {
          '0%': { opacity: '0', transform: 'scale(0.95) translateY(6px)' },
          '100%': { opacity: '1', transform: 'scale(1) translateY(0)' },
        },
        'apple-step': {
          '0%': { opacity: '0', transform: 'translateY(8px) scale(0.995)' },
          '100%': { opacity: '1', transform: 'translateY(0) scale(1)' },
        },
        'beacon-pulse': {
          '0%, 100%': { opacity: '1', transform: 'scale(1)' },
          '50%': { opacity: '0.5', transform: 'scale(1.06)' },
        },
      },
      animation: {
        'fade-in': 'fade-in 0.2s cubic-bezier(0.16, 1, 0.3, 1) backwards',
        'apple-in': 'apple-in 0.42s cubic-bezier(0.16, 1, 0.3, 1) backwards',
        'apple-modal': 'apple-modal 0.34s cubic-bezier(0.16, 1, 0.3, 1) backwards',
        'apple-popover': 'apple-popover 0.22s cubic-bezier(0.16, 1, 0.3, 1) backwards',
        'apple-step': 'apple-step 0.28s cubic-bezier(0.16, 1, 0.3, 1) backwards',
        'beacon-pulse': 'beacon-pulse 2.4s ease-in-out infinite',
      },
    },
  },
  plugins: [],
};
