# rawkode.dev

Astro site for `rawkode.dev`, deployed to Cloudflare Workers with Alteran PDS routes.

## Commands

Run commands from this directory.

| Command | Action |
| :-- | :-- |
| `deno task install` | Install Deno-managed npm dependencies and approve required native package scripts |
| `deno task dev` | Generate Panda CSS and start Astro at `localhost:4321` |
| `deno task build` | Generate assets and build the Worker output in `dist/` |
| `deno task preview` | Preview the production build locally |
| `deno task wrangler -- <args>` | Run Wrangler through Deno |
| `cuenv -e production task plan` | Plan infrastructure, list pending production D1 migrations and dry-run the Worker upload |
| `cuenv -e production task deploy` | Apply infrastructure and D1 migrations, then deploy the Worker |
| `cuenv -e production task verify` | Deploy, then check `/health` and `#atproto_kem` in `/.well-known/did.json` |

Alteran is the npm package `@alteran-social/astro`, declared in `package.json`. Deno installs it into `node_modules` so Astro can inject file-backed routes and Wrangler can read the packaged migrations.

## Production

`wrangler.jsonc` is the source of truth for the `rawkode-dev` Worker, its bindings, and its every-minute Cron Trigger, which drives Alteran's `scheduled()` handler for ATProto Spaces retries and maintenance. Pushes to `main` run `verify`, which runs `iac.apply`, `migrate` and `deploy` first, through `.github/workflows/rawkodedev-default.yml`.

- `infrastructure.cue` manages the `rawkode-dev-repo-kem-key` secret in the account's Cloudflare Secrets Store with cuenv's infrastructure engine. Its value comes from `op://sa.rawkode.academy/rawkode-dev-pds/repo-kem-key`. State lives in the `cuenv-state` R2 bucket that rawkode.academy uses, keyed by this repository's module path. `iac.plan` and `iac.apply` run `cuenv -e production infrastructure plan` and `apply --yes`.
- `wrangler.jsonc` binds that secret as `REPO_KEM_KEY` through `secrets_store_secrets`. It is the P-256 private scalar (64 hex characters) behind `did:web:rawkode.dev#atproto_kem`. Changing it in 1Password rotates that key and invalidates in-flight ATProto Spaces credentials.
- `migrate` applies Alteran's D1 migrations from `node_modules/@alteran-social/astro/migrations` to `rawkode-dev-pds`. Wrangler records applied migrations in `d1_migrations`, so it only runs new ones.
- Other Worker secrets (`REPO_SIGNING_KEY` and the rest) were set with `wrangler secret put`. Deploys keep them.

## Pull request previews

Every pull request that touches this site gets a [Cloudflare Worker Preview](https://developers.cloudflare.com/workers/previews/) named `pr-<number>`. The URL is posted to the PR by cuenv. The Preview is deleted when the PR closes.

- `.github/workflows/rawkodedev-pullrequest.yml` is generated from the `ci` block in `env.cue`. Regenerate it with `cuenv sync ci -p websites/rawkode.dev`. It runs `previews.migrate` then `previews.deploy`.
- `.github/workflows/rawkodedev-preview-cleanup.yml` is hand-written because cuenv pipelines cannot trigger on a closed PR. It runs `previews.delete`.
- Previews inherit nothing from production. The `previews` block in `wrangler.jsonc` binds D1, R2, and KV to preview-only resources (`rawkode-dev-pds-preview`, `rawkode-dev-session-preview`) shared by all previews. Durable Objects get a fresh namespace per preview. Previews have no secrets, no Secrets Store binding and no Cron Trigger, so they cannot sign as `did:web:rawkode.dev`.
- `wrangler.preview-migrations.jsonc` points at the same preview D1 database so Alteran's migrations can be applied before each preview.

Run a preview from your machine with `cuenv -e production task previews.deploy`.
