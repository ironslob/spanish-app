import { cpSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { defineConfig, type Plugin } from "vite";

const root = dirname(fileURLToPath(import.meta.url));
const vocabularyDir = resolve(root, "../content/vocabulary");

function vocabularyPlugin(): Plugin {
  return {
    name: "bundled-vocabulary",
    configureServer(server) {
      server.middlewares.use((req, res, next) => {
        const url = (req as { url?: string }).url?.split("?")[0] ?? "";
        if (url === "/vocabulary/manifest.json" || url === "/vocabulary/entries.json") {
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

export default defineConfig({
  plugins: [vocabularyPlugin()],
  build: { outDir: "dist", emptyOutDir: true },
});
