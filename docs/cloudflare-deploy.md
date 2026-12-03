# Cloudflare landing page deployment

The production Worker is `rose-browser` and serves `https://browser.wojticore.eu` using Workers Static Assets. Vite builds its Worker entry point and client assets from `landingpage/`. The Worker intercepts only `/releases.json`, reads the latest Development and Stable GitHub release assets named `rose-release-manifest.json`, and merges those channel records. It sorts tags monotonically and caches the result for 15 minutes. A missing release manifest never marks a channel available; on GitHub API errors it serves the bundled unavailable manifest. Publishing a release manifest does not require a site redeploy.

Production deployment is handled by `.github/workflows/landing-deploy.yml` on changes to `landingpage/**` or `installer/install.sh`, and can be retried with `workflow_dispatch`. The workflow uses `main`, runs from the `landingpage` directory, and serializes deployments so older runs cannot overwrite newer site assets.

## GitHub secret

The workflow requires the repository secret `CLOUDFLARE_API_TOKEN`. Create a dedicated Cloudflare API token scoped to the `Wojticore Group` account with only **Workers Scripts:Edit** permission, then add it under the repository's Actions secrets. Do not reuse tokens for other Workers or save a Wrangler OAuth credential in GitHub. The account ID is a non-secret workflow setting.

Until the secret exists, the workflow builds the site, reports a warning and skips deployment. The already published Worker remains available. The repository currently has no Actions secrets. The Cloudflare API rejected token administration because this session lacks the `Account API Tokens:Write` scope, so an account owner must create the narrowly scoped token and save it as `CLOUDFLARE_API_TOKEN`.

The filtered GitHub Actions workflow is the single automatic deployment mechanism; do not also add a Workers Builds trigger for this repository. The account has no Workers Builds configuration for this Worker. Local manual deployments can use the existing Wrangler login, but its OAuth credentials must not be copied to GitHub.

## Verify

After adding the secret, dispatch `Landing page deployment` manually. Check the workflow result and verify the site returns HTTP 200 and `/releases.json` is valid JSON. GitHub Actions previews are not enabled yet; they require a separate non-production Worker and a credential that is safe to expose to same-repository preview runs.
