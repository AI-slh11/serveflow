import type { Config } from 'tailwindcss';
export default { content: ['./src/**/*.{js,ts,jsx,tsx,mdx}'], theme: { extend: { colors: { forest: '#173c32', mint: '#e7f2ec', cream: '#f7f7f3', coral: '#ee775e' }, boxShadow: { card: '0 8px 30px rgba(26,54,45,.06)' } } }, plugins: [] } satisfies Config;
