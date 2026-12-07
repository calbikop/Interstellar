// Serves the Codespaces boot log so a failed start can be read in a browser
// instead of the workspace terminal. Port 8081 is forwarded at container start.
import { createServer } from "node:http";
import { readFileSync, existsSync } from "node:fs";

const FILE = process.env.BIKO_LOG || "/tmp/biko-boot.log";
const PORT = Number(process.env.BIKO_LOG_PORT || 8081);

createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "content-type": "text/plain", "cache-control": "no-store" });
    res.end("ok");
    return;
  }
  const body = existsSync(FILE) ? readFileSync(FILE, "utf8") : "(the boot log does not exist yet)";
  res.writeHead(200, {
    "content-type": "text/plain; charset=utf-8",
    "cache-control": "no-store",
    "access-control-allow-origin": "*",
  });
  res.end(body.trim() ? body : "(the boot log is empty)");
}).listen(PORT, "0.0.0.0", () => console.log(`[biko] boot log on ${PORT}`));
