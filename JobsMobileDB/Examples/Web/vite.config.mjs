import { jobsMobileDB } from '@jobs/mobile-db/vite'
export default { base: './', plugins: [jobsMobileDB()], build: { outDir: 'Dist' } }
