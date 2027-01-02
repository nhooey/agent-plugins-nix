// Generated OpenCode entrypoint for plugins compiled by mkMultiHarnessPlugin.
// Reads the sibling multi-harness-metadata.json produced at build time so MCP server
// specs, parameterized modes, side-effect profiles, and hook registrations stay data-driven.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));

export const metadata = JSON.parse(
  readFileSync(join(here, "multi-harness-metadata.json"), "utf8"),
);

export const mcpServers = metadata.mcpServers ?? {};
export const hooks = metadata.hooks ?? [];

export default function plugin() {
  return {
    name: metadata.plugin.name,
    version: metadata.plugin.version,
    mcpServers,
    hooks,
  };
}
