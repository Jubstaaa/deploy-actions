import { readFileSync } from "node:fs";
import { resolve } from "node:path";

export interface Site {
  baseURL: string;
  command: string;
  cwd: string;
  paths: string[];
}

interface Collect {
  startServerCommand?: string;
  staticDistDir?: string;
  url?: string[];
}

const STATIC_PORT = 4173;

export function siteFromLighthouse(configPath: string, serveBin: string): Site {
  const config = JSON.parse(readFileSync(configPath, "utf8")) as {
    ci?: { collect?: Collect };
  };
  const collect = config.ci?.collect ?? {};
  const urls = (collect.url ?? []).map((url) => new URL(url));
  if (urls.length === 0) {
    throw new Error(`${configPath} has no ci.collect.url list`);
  }
  const cwd = resolve(configPath, "..");
  const paths = urls.map((url) => url.pathname + url.search);
  if (collect.staticDistDir) {
    const root = resolve(cwd, collect.staticDistDir);
    return {
      baseURL: `http://127.0.0.1:${STATIC_PORT}`,
      command: `"${serveBin}" --no-request-logging --listen tcp://127.0.0.1:${STATIC_PORT} "${root}"`,
      cwd,
      paths,
    };
  }
  if (collect.startServerCommand) {
    return {
      baseURL: urls[0].origin,
      command: collect.startServerCommand,
      cwd,
      paths,
    };
  }
  throw new Error(
    `${configPath} sets neither staticDistDir nor startServerCommand, so it audits a deployed site; visual tests need a local build`,
  );
}

export function snapshotName(path: string): string {
  const name = path.replace(/^\/+|\/+$/g, "").replace(/[^\w.-]+/g, "-");
  return `${name || "home"}.png`;
}
