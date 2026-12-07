package cuenv

import (
	c "github.com/cuenv/cuenv/contrib/contributors"
	"github.com/cuenv/cuenv/schema"
)

schema.#Project & {
	name: "rawkode.dev"
}

// Matches the cuenv schema pinned in cue.mod and the release rawkode.academy
// uses; infrastructure.cue needs its S3 state backend.
config: ci: cuenv: version: "0.81.3"

let _t = tasks

env: {
	environment: production: {
		CLOUDFLARE_ACCOUNT_ID: "0aeb879de8e3cdde5fb3d413025222ce"
		CLOUDFLARE_API_TOKEN:  schema.#OnePasswordRef & {ref: "op://sa.rawkode.academy/cloudflare/api-tokens/workers"}
	}
}

// `cuenv ci` starts tasks with a cleared environment. Forward the runner's
// PATH so they can find bun and node, which the setup actions install (there
// is no Nix runtime here to provide them).
_hostPath: PATH: schema.#EnvPassthrough & {cuenvPassthrough: true}

// The iac tasks run cuenv itself. It resolves infrastructure.cue's Infisical
// references with the OIDC login the infisical contributors export, and the
// production CLOUDFLARE_API_TOKEN from 1Password with the service account.
_infrastructureEnv: _hostPath & {
	OP_SERVICE_ACCOUNT_TOKEN:      schema.#EnvPassthrough & {cuenvPassthrough: true}
	INFISICAL_AUTH_JWT:            schema.#EnvPassthrough & {cuenvPassthrough: true}
	INFISICAL_MACHINE_IDENTITY_ID: schema.#EnvPassthrough & {cuenvPassthrough: true}
}

_infrastructureInputs: ["env.cue", "infrastructure.cue"]

_previewInputs: [
	"astro.config.mjs",
	"bun.lock",
	"env.cue",
	"package.json",
	"public/**/*",
	"scripts/**/*",
	"src/**/*",
	"wrangler.jsonc",
	"wrangler.preview-migrations.jsonc",
]

_deployInputs: [
	"astro.config.mjs",
	"bun.lock",
	"env.cue",
	"infrastructure.cue",
	"package.json",
	"panda.config.ts",
	"postcss.config.cjs",
	"public/**/*",
	"scripts/**/*",
	"src/**/*",
	"styled-system/**/*",
	"wrangler.jsonc",
]

tasks: {
	install: schema.#Task & {
		description: "Install npm dependencies with Bun"
		env:         _hostPath
		command:     "bun"
		args: ["install", "--frozen-lockfile"]
		hermetic: false
		inputs: ["bun.lock", "package.json"]
		outputs: ["node_modules"]
	}

	codegen: schema.#Task & {
		description: "Generate Panda CSS styled-system"
		command:     "bun"
		args: ["run", "codegen"]
		inputs: ["panda.config.ts", "postcss.config.cjs", "src/**/*"]
		outputs: ["styled-system/**/*"]
	}

	dev: schema.#Task & {
		description: "Start the Astro dev server"
		command:     "bun"
		args: ["run", "dev"]
		hermetic: false
	}

	build: schema.#Task & {
		description: "Build the production site"
		env:         _hostPath
		command:     "bun"
		args: ["run", "build"]
		dependsOn: [_t.install]
		hermetic: false
		inputs: [
			"astro.config.mjs",
			"bun.lock",
			"package.json",
			"panda.config.ts",
			"postcss.config.cjs",
			"public/**/*",
			"scripts/**/*",
			"src/**/*",
			"styled-system/**/*",
		]
		outputs: ["dist/**/*"]
	}

	preview: schema.#Task & {
		description: "Preview the production build locally"
		command:     "bun"
		args: ["run", "preview"]
		dependsOn: [build]
		hermetic: false
	}

	// Production only. Previews have their own D1 database and previews.migrate.
	migrate: schema.#Task & {
		description: "Apply Alteran D1 migrations to the production database"
		env:         _hostPath
		command:     "bunx"
		// Explicit --config: after a build, Wrangler would otherwise follow the
		// adapter's redirect to dist/server/wrangler.json.
		args: ["wrangler", "d1", "migrations", "apply", "ALTERAN_DB", "--remote", "--config", "wrangler.jsonc"]
		dependsOn: [_t.install]
		hermetic: false
		inputs: ["bun.lock", "env.cue", "package.json", "wrangler.jsonc"]
	}

	// infrastructure.cue, applied before every production deploy. Its only
	// resource is the REPO_KEM_KEY Secrets Store secret.
	iac: schema.#TaskGroup & {
		type: "group"

		plan: schema.#Task & {
			description: "Plan production infrastructure (Secrets Store), changing nothing"
			labels: ["infisical"]
			env: _infrastructureEnv
			command:     "cuenv"
			args: ["-e", "production", "infrastructure", "plan"]
			hermetic: false
			inputs: _infrastructureInputs
		}

		apply: schema.#Task & {
			description: "Apply production infrastructure (Secrets Store)"
			labels: ["infisical"]
			env: _infrastructureEnv
			command:     "cuenv"
			args: ["-e", "production", "infrastructure", "apply", "--yes"]
			hermetic: false
			inputs: _infrastructureInputs
		}
	}

	plan: schema.#Task & {
		description: "Plan infrastructure, list pending production D1 migrations and dry-run the Worker upload, changing nothing"
		env:         _hostPath
		command:     "sh"
		args: ["scripts/plan.sh"]
		dependsOn: [_t.build, _t.iac.plan]
		hermetic: false
	}

	deploy: schema.#Task & {
		description: "Deploy to Cloudflare Workers"
		env:         _hostPath
		command:     "bun"
		args: ["run", "deploy"]
		hermetic: false
		// The Worker binds REPO_KEM_KEY from the Secrets Store, so the secret
		// has to exist before the upload.
		dependsOn: [_t.build, _t.migrate, _t.iac.apply]
		inputs: _deployInputs
	}

	verify: schema.#Task & {
		description: "Check that production is healthy and publishes #atproto_kem"
		env:         _hostPath
		command:     "bun"
		args: ["scripts/verify.ts"]
		dependsOn: [_t.deploy]
		hermetic: false
		// Same inputs as deploy: a task without inputs is always selected, and
		// its paths would make every push to main trigger a deploy.
		inputs: _deployInputs
	}

	// Cloudflare Worker Previews, one per pull request.
	// https://developers.cloudflare.com/workers/previews/
	previews: schema.#TaskGroup & {
		type: "group"

		migrate: schema.#Task & {
			description: "Apply Alteran D1 migrations to the shared preview database"
			env:         _hostPath
			command:     "bunx"
			args: ["wrangler", "d1", "migrations", "apply", "ALTERAN_DB", "--remote", "--config", "wrangler.preview-migrations.jsonc"]
			dependsOn: [_t.install]
			hermetic: false
			inputs: _previewInputs
		}

		deploy: schema.#Task & {
			description: "Create or update the Worker Preview for this pull request"
			env: _hostPath & {GITHUB_REF_NAME: schema.#EnvPassthrough & {cuenvPassthrough: true}}
			// A script file, not an inline `script:`: cuenv ci mangles multi-line
			// inline shell. It names the preview pr-<number> from GITHUB_REF_NAME.
			command: "sh"
			args: ["scripts/preview.sh", "deploy"]
			dependsOn: [_t.build, _t.previews.migrate]
			hermetic: false
			inputs: _previewInputs
			captures: previewUrl: {
				// `wrangler preview --json` reports `preview_urls` (or `preview.urls`).
				pattern: #"(?:preview_)?urls"\s*:\s*\[\s*"(https://[^"]+)""#
			}
		}

		delete: schema.#Task & {
			description: "Delete the Worker Preview for a closed pull request"
			env: _hostPath & {GITHUB_REF_NAME: schema.#EnvPassthrough & {cuenvPassthrough: true}}
			command: "sh"
			args: ["scripts/preview.sh", "delete"]
			dependsOn: [_t.install]
			hermetic: false
		}
	}
}

// cuenv ships no Bun contributor; install it with the official action.
// Node runs Astro and Wrangler through their `#!/usr/bin/env node` shebangs.
_bun: schema.#Contributor & {
	id: "bun"
	when: always: true
	tasks: [{
		id:       "bun.setup"
		label:    "Setup Bun"
		priority: 20
		script:   "curl -fsSL https://bun.sh/install | bash -s bun-v1.4.4 && echo \"$HOME/.bun/bin\" >> \"$GITHUB_PATH\""
		provider: github: {
			uses: "oven-sh/setup-bun@v2"
			with: "bun-version-file": "websites/rawkode.dev/package.json"
		}
	}, {
		id:       "bun.node"
		label:    "Setup Node"
		priority: 20
		provider: github: {
			uses: "actions/setup-node@v4"
			with: "node-version": "24"
		}
	}]
}

ci: {
	providers: ["github"]
	contributors: [
		c.#CuenvRelease,
		c.#OnePassword,
		// The iac tasks read Infisical through a nested cuenv, so the outer run
		// sees no Infisical references: key the login on their label instead.
		// The OIDC token goes only to jobs that run them.
		schema.#Contributor & {
			id: "infisical-oidc"
			when: taskLabels: ["infisical"]
			tasks: (c.#InfisicalOidc & {#identityId: "${{ vars.INFISICAL_MACHINE_IDENTITY_ID }}"}).tasks
		},
		schema.#Contributor & {
			id: "infisical"
			when: taskLabels: ["infisical"]
			tasks: c.#Infisical.tasks
		},
		_bun,
	]
	provider: github: permissions: {
		contents:        "read"
		checks:          "write"
		"pull-requests": "write"
	}
	pipelines: {
		default: {
			environment: "production"
			when: {
				branch: ["main"]
				defaultBranch: true
				manual: true
			}
			tasks: [_t.verify]
		}
		pullRequest: {
			environment: "production"
			when: pullRequest: true
			tasks: [_t.previews.deploy]
			annotations: "Preview URL": schema.#TaskCaptureRef & {
				cuenvTask:    "previews.deploy"
				cuenvCapture: "previewUrl"
			}
		}
	}
}
