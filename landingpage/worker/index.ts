const REPOSITORY = "wmatewski/rose-browser";
const CACHE_TTL_SECONDS = 900;
const CACHE_KEY = "https://rose-browser-cache.invalid/releases.json?v=4";
const REPOSITORY_CACHE_SECONDS = 300;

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

function sortedChannelReleases(releases: GitHubRelease[], channel: ReleaseChannel): GitHubRelease[] {
  return releases
    .filter((release) => !release.draft && release.prerelease === (channel === "development"))
    .filter((release) => parseVersion(release.tag_name, channel) !== null)
    .sort((a, b) => compareTags(b.tag_name, a.tag_name, channel));
}

async function findReleaseManifest(
  releases: GitHubRelease[],
  channel: ReleaseChannel,
): Promise<{ release: GitHubRelease; info: Record<string, unknown> } | null> {
  for (const release of sortedChannelReleases(releases, channel)) {
    const asset = release.assets.find((item) => item.name === "rose-release-manifest.json");
    if (!asset) continue;
    try {
      const response = await fetch(asset.browser_download_url, {
        headers: { Accept: "application/octet-stream", "User-Agent": "Rose-Browser-package-repository" },
        cf: { cacheTtl: REPOSITORY_CACHE_SECONDS, cacheEverything: true },
      } as RequestInit);
      if (!response.ok) continue;
      const manifest = await response.json() as Partial<ReleaseManifest>;
      const info = manifest.channels?.[channel] as Record<string, unknown> | undefined;
      if (
        manifest.schemaVersion !== 1 || manifest.architecture !== "x86_64" ||
        info?.available !== true || info.version !== release.tag_name.replace(/^v/, "")
      ) continue;
      return { release, info };
    } catch {
      // An incomplete release never becomes the source of package metadata.
    }
  }
  return null;
}

async function packageAsset(request: Request, releases: GitHubRelease[]): Promise<Response> {
  const parts = new URL(request.url).pathname.split("/").filter(Boolean);
  const [, system, channel, ...relativeParts] = parts;
  if (
    parts[0] !== "packages" || !["arch", "debian", "rpm"].includes(system) ||
    !["development", "stable"].includes(channel) || relativeParts.length === 0 ||
    relativeParts.some((part) => part === "." || part === "..")
  ) {
    return new Response("Not found", { status: 404 });
  }

  const releaseInfo = await findReleaseManifest(releases, channel as ReleaseChannel);
  if (!releaseInfo) return new Response("Package repository is not available", { status: 404 });
  const relativePath = relativeParts.join("/");
  const assetMap = releaseInfo.info.repositoryAssets as Record<string, string> | undefined;
  const metadataAsset = assetMap?.[`${system}/${channel}/${relativePath}`];
  const packageName = relativeParts.at(-1)!;
  const isPackage = /\.(?:deb|rpm|pkg\.tar\.zst)(?:\.sig)?$/.test(packageName);
  let asset = metadataAsset
    ? releaseInfo.release.assets.find((candidate) => candidate.name === metadataAsset)
    : undefined;

  if (!asset && isPackage) {
    const candidates = sortedChannelReleases(releases, channel as ReleaseChannel);
    for (const candidate of candidates) {
      asset = candidate.assets.find((item) => item.name === packageName);
      if (asset) break;
    }
  }
  if (!asset) return new Response("Package repository file not found", { status: 404 });

  return new Response(null, {
    status: 302,
    headers: {
      Location: asset.browser_download_url,
      "Cache-Control": isPackage ? "public, max-age=31536000, immutable" : `public, max-age=${REPOSITORY_CACHE_SECONDS}`,
      "X-Content-Type-Options": "nosniff",
    },
  });
}

async function fetchChannel(
  releases: GitHubRelease[],
  channel: ReleaseChannel,
): Promise<Record<string, unknown> & { available: boolean; version: string | null }> {
  const found = await findReleaseManifest(releases, channel);
  if (found) return found.info as Record<string, unknown> & { available: boolean; version: string | null };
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
    if (url.pathname === "/packages/health" && (request.method === "GET" || request.method === "HEAD")) {
      return new Response(request.method === "HEAD" ? null : "Rose package repository routing is ready\n", {
        status: 200,
        headers: { "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" },
      });
    }
    if (url.pathname.startsWith("/packages/") && (request.method === "GET" || request.method === "HEAD")) {
      try {
        return await packageAsset(request, await fetchReleases());
      } catch {
        return new Response("Package repository is temporarily unavailable", { status: 503 });
      }
    }
    if (url.pathname === "/releases.json" && (request.method === "GET" || request.method === "HEAD")) {
      const response = await cachedManifest(request, env, context);
      return request.method === "HEAD" ? new Response(null, { status: response.status, headers: response.headers }) : response;
    }
    return env.ASSETS.fetch(request);
  },
};
