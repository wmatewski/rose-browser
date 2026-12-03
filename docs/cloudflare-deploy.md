# Cloudflare landing page deployment

The production Worker is `rose-browser` and serves `https://browser.wojticore.eu` using Workers Static Assets. The current published site is built from `landingpage/` and its release manifest is read dynamically from `/releases.json`.

Production deployment is handled by `.github/workflows/landing-deploy.yml` on changes to `landingpage/**` or `installer/install.sh`, and can be retried with `workflow_dispatch`. The workflow uses `main`, runs from the `landingpage` directory, and serializes deployments so older runs cannot overwrite newer site assets.

## GitHub secret

The workflow requires the repository secret `CLOUDFLARE_API_TOKEN`. Create a dedicated Cloudflare API token scoped to the `Wojticore Group` account with only **Workers Scripts:Edit** permission. Do not reuse tokens for other Workers or save a Wrangler OAuth credential in GitHub. The account ID is a non-secret workflow setting.

Until the secret exists, the workflow fails at its explicit credential check and does not attempt a deployment. The already published Worker remains available. A secret cannot be created through the current Cloudflare app connection because it lacks API-token-management scope.

The repository connection exists in Cloudflare, but a Workers Builds trigger needs its own build token and `Workers CI Write` access. The current connection cannot create a new narrowly scoped build token. The filtered GitHub Actions workflow is therefore the single automatic deployment mechanism; do not also add a Workers Builds trigger for this repository.

## Verify

After adding the secret, dispatch `Landing page deployment` manually. Check the workflow result and verify the site returns HTTP 200 and `/releases.json` is valid JSON. GitHub Actions previews are not enabled yet; they require a separate non-production Worker and a credential that is safe to expose to same-repository preview runs.
