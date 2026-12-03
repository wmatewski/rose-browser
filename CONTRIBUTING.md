# Contributing to Rose Browser

Thanks for helping improve Rose Browser. The project is early development and does not yet publish installable builds.

## Before opening a pull request

1. Open an issue for significant changes so scope and security impact can be discussed.
2. Keep changes focused and explain user-visible behavior, privacy effects and compatibility risks.
3. Never commit secrets, signing keys, credentials, user data or generated browser binaries.
4. Pin external GitHub Actions to full commit SHAs.
5. Update documentation and tests with behavior changes.

## Pull requests

- Use English for code, technical documentation, commits and CI output.
- PRs to `main` require at least one approval from someone other than the author, CODEOWNERS review and passing required CI checks.
- Resolve all review discussions before merge. Changes after approval require a fresh approval.
- The repository uses squash merge. Only the owner or an authorized administrator may complete a merge to `main`.
- Do not submit release tags or Stable releases unless authorized by the owner.

## Browser source changes

Firefox source is pinned in `upstream/source.lock`. Keep Rose changes as ordered, reviewable patches. Include the affected upstream version, security and privacy implications, and a way to validate each patch. Never weaken Gecko sandboxing, Fission, TLS validation or add-on signature verification to make a build pass.

## Tests

Run the relevant checks from the documentation. Do not describe a check as passing unless it was run against the current change. GUI and package claims require actual installation and launch tests on the named distribution and display session.
