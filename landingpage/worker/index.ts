const REPOSITORY = "wmatewski/rose-browser";
const CACHE_TTL_SECONDS = 900;
const CACHE_KEY = "https://rose-browser-cache.invalid/releases.json?v=3";

type ReleaseChannel = "development" | "stable";
type ReleaseManifest = {
  schemaVersion: number;
  generatedAt: string | null;
  architecture: string;
  channels: Record<ReleaseChannel, Record<string, unknown> & { available: boolean; version: string | null }>;
};

type GitHubRelease = {
  draft: boolean;
  prerelease: boolean;
  tag_name: string;
  published_at: string | null;
  assets: Array<{ name: string; browser_download_url: string }>;
};

type Env = {
  ASSETS: { fetch(request: Request): Promise<Response> };
};

type ExecutionContext = { waitUntil(promise: Promise<unknown>): void };

const emptyChannel = () => ({
  available: false,
  version: null,
  firefoxESR: null,
  publishedAt: null,
  packages: {},
  checksums: {},
  signatures: {},
  sbom: null,
  provenance: null,
  repositories: {},
});

function emptyManifest(): ReleaseManifest {
  return {
    schemaVersion: 1,
    generatedAt: null,
    architecture: "x86_64",
    channels: {
      development: emptyChannel(),
      stable: emptyChannel(),
    },
  };
}

function parseVersion(tag: string, channel: ReleaseChannel): number[] | null {
  const match = tag.match(/^v?(\d+)\.(\d+)\.(\d+)(?:-dev\.(\d+))?$/);
  if (!match || (channel === "development") !== Boolean(match[4])) return null;
  return match.slice(1).map((part) => Number(part ?? 0));
}

function compareTags(a: string, b: string, channel: ReleaseChannel): number {
  const left = parseVersion(a, channel);
  const right = parseVersion(b, channel);
  if (!left || !right) return 0;
  for (let index = 0; index < 4; index += 1) {
    const difference = (left[index] ?? 0) - (right[index] ?? 0);
    if (difference) return difference;
  }
  return 0;
}

async function fetchReleases(): Promise<GitHubRelease[]> {
  const response = await fetch(`https://api.github.com/repos/${REPOSITORY}/releases?per_page=100&page=1`, {
    headers: {
      Accept: "application/vnd.github+json",
      "User-Agent": "Rose-Browser-release-manifest",
      "X-GitHub-Api-Version": "2022-11-28",
    },
    cf: { cacheTtl: CACHE_TTL_SECONDS, cacheEverything: true },
  } as RequestInit);
  if (!response.ok) throw new Error(`GitHub Releases API returned ${response.status}`);
  const releases = await response.json() as GitHubRelease[];
  return Array.isArray(releases) ? releases : [];
}

async function fetchChannel(
  releases: GitHubRelease[],
  channel: ReleaseChannel,
): Promise<Record<string, unknown> & { available: boolean; version: string | null }> {
  const candidates = releases
    .filter((release) => !release.draft && release.prerelease === (channel === "development"))
    .filter((release) => parseVersion(release.tag_name, channel) !== null)
    .sort((a, b) => compareTags(b.tag_name, a.tag_name, channel));

  for (const release of candidates) {
    const asset = release.assets.find((item) => item.name === "rose-release-manifest.json");
    if (!asset) continue;
    try {
      const response = await fetch(asset.browser_download_url, {
        headers: { Accept: "application/octet-stream", "User-Agent": "Rose-Browser-release-manifest" },
      });
      if (!response.ok) continue;
      const manifest = await response.json() as Partial<ReleaseManifest>;
      const channelInfo = manifest.channels?.[channel];
      const version = release.tag_name.replace(/^v/, "");
      if (
        manifest.schemaVersion !== 1 || manifest.architecture !== "x86_64" ||
        !channelInfo || channelInfo.available !== true || channelInfo.version !== version
      ) continue;
      return channelInfo;
    } catch {
      // An incomplete or inaccessible asset never makes a release available.
    }
  }
  return emptyChannel();
}

async function makeManifest(): Promise<ReleaseManifest> {
  const releases = await fetchReleases();
  const [development, stable] = await Promise.all([
    fetchChannel(releases, "development"),
    fetchChannel(releases, "stable"),
  ]);
  return {
    schemaVersion: 1,
    generatedAt: new Date().toISOString(),
    architecture: "x86_64",
    channels: { development, stable },
  };
}

async function cachedManifest(request: Request, env: Env, context: ExecutionContext): Promise<Response> {
  const cache = (globalThis as unknown as { caches: { default: Cache } }).caches.default;
  const cacheKey = new Request(CACHE_KEY);
  const cached = await cache.match(cacheKey);
  if (cached) return cached;

  let manifest: ReleaseManifest;
  try {
    manifest = await makeManifest();
  } catch {
    const fallbackUrl = new URL("/releases.json", request.url);
    const fallback = await env.ASSETS.fetch(new Request(fallbackUrl));
    if (fallback.ok) {
      const headers = new Headers(fallback.headers);
      headers.set("Cache-Control", `public, max-age=${CACHE_TTL_SECONDS}`);
      headers.set("X-Content-Type-Options", "nosniff");
      const response = new Response(fallback.body, { status: fallback.status, headers });
      context.waitUntil(cache.put(cacheKey, response.clone()));
      return response;
    }
    manifest = emptyManifest();
  }

  const response = Response.json(manifest, {
    headers: {
      "Cache-Control": `public, max-age=${CACHE_TTL_SECONDS}`,
      "X-Content-Type-Options": "nosniff",
    },
  });
  context.waitUntil(cache.put(cacheKey, response.clone()));
  return response;
}

export default {
  async fetch(request: Request, env: Env, context: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname === "/releases.json" && (request.method === "GET" || request.method === "HEAD")) {
      const response = await cachedManifest(request, env, context);
      return request.method === "HEAD" ? new Response(null, { status: response.status, headers: response.headers }) : response;
    }
    return env.ASSETS.fetch(request);
  },
};
