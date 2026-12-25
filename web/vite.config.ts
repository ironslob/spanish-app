import { cpSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { defineConfig, type Plugin } from "vite";

const root = dirname(fileURLToPath(import.meta.url));
const vocabularyDir = resolve(root, "../content/vocabulary");
const pagesBase = "/spanish-app/";

function vocabularyPlugin(base: string): Plugin {
  const prefix = `${base}vocabulary/`;
  return {
    name: "bundled-vocabulary",
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const url = (req as { url?: string }).url?.split("?")[0] ?? "";
        if (url === `${prefix}manifest.json` || url === `${prefix}entries.json`) {
          const name = url.endsWith("manifest.json") ? "manifest.json" : "entries.json";
          res.setHeader("Content-Type", "application/json; charset=utf-8");
          res.end(readFileSync(resolve(vocabularyDir, name)));
          return;
        }
        next();
      });
    },
    closeBundle() {
      const out = resolve(root, "dist/vocabulary");
      mkdirSync(out, { recursive: true });
      cpSync(vocabularyDir, out, { recursive: true });
    },
  };
}

export default defineConfig(() => {
  const base = process.env.GITHUB_PAGES === "true" ? pagesBase : "/";
  return {
    base,
    plugins: [vocabularyPlugin(base)],
    build: { outDir: "dist", emptyOutDir: true },
  };
});
