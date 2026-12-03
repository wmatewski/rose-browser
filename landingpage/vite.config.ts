import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { cloudflare } from "@cloudflare/vite-plugin";
export default defineConfig({ plugins:[react(), cloudflare({config:{name:"rose-browser",compatibility_date:"2026-12-03",workers_dev:true,preview_urls:true,assets:{not_found_handling:"single-page-application"}}})], build:{target:"es2022",sourcemap:false} });
