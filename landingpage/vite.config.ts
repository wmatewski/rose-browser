import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";
import { cloudflare } from "@cloudflare/vite-plugin";
export default defineConfig({ plugins:[react(), tailwindcss(), cloudflare({config:{name:"rose-browser",main:"./worker/index.ts",compatibility_date:"2026-12-03",workers_dev:true,preview_urls:true,routes:[{pattern:"browser.wojticore.eu",custom_domain:true}],assets:{binding:"ASSETS",not_found_handling:"single-page-application",run_worker_first:["/releases.json"]}}})], build:{target:"es2022",sourcemap:false} });
