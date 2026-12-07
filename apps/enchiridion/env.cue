package cuenv

import (
	"github.com/cuenv/cuenv/schema"
	ciContributors "github.com/cuenv/cuenv/contrib/contributors"
)

schema.#Project

name: "enchiridion"

let _t = tasks

tasks: {
	install: schema.#Task & {
		command: "bun"
		args: ["install", "--frozen-lockfile"]
		inputs: ["package.json", "bun.lock", "**/package.json"]
		hermetic: false
		cache: mode: "never"
	}
	validate: schema.#Task & {
		description: "Validate formatting, types, and tests before production deployment"
		command:     "bun"
		args: ["run", "verify"]
		inputs: ["**/*"]
		dependsOn: [install]
		hermetic: false
		cache: mode: "never"
	}
	productionPlan: schema.#Task & {
		description: "Inspect production changes without applying them"
		command:     "bun"
		args: ["run", "deploy", "--stage", "production", "--dry-run"]
		// CI selects tasks from changed inputs; uncached does not mean always selected.
		inputs: ["**/*"]
		dependsOn: [install]
		hermetic: false
		cache: mode: "never"
	}
	productionDeploy: schema.#Task & {
		description: "Apply the validated production stack noninteractively"
		command:     "bun"
		args: ["run", "deploy", "--stage", "production", "--yes"]
		inputs: ["**/*"]
		dependsOn: [validate, productionPlan]
		hermetic: false
		cache: mode: "never"
	}
}

ci: {
	providers: ["github"]
	provider: github: permissions: {
		contents:        "read"
		checks:          "none"
		"pull-requests": "none"
	}
	pipelines: {
		productionPlan: {
			environment: "production"
			when: branch: "main"
			derivePaths: false
			tasks: [_t.productionPlan]
			provider: github: runner: "ubuntu-latest"
		}
		productionDeploy: {
			environment: "production"
			when: manual: true
			derivePaths: false
			tasks: [_t.productionDeploy]
			provider: github: runner: "ubuntu-latest"
		}
	}
	contributors: [ciContributors.#CuenvRelease, ciContributors.#OnePassword, {
		id: "enchiridion-tools"
		when: always: true
		tasks: [{
			id:       "enchiridion.node"
			label:    "Setup Node"
			priority: 15
			provider: github: {
				uses: "actions/setup-node@v4"
				with: "node-version": "24"
			}
		}, {
			id:       "enchiridion.bun"
			label:    "Setup Bun"
			priority: 15
			provider: github: {
				uses: "oven-sh/setup-bun@v2"
				with: "bun-version-file": "apps/enchiridion/package.json"
			}
		}]
	}]
}

env: schema.#Env & {
	CLOUDFLARE_ACCOUNT_ID: "0aeb879de8e3cdde5fb3d413025222ce"
	CLOUDFLARE_API_TOKEN: schema.#OnePasswordRef & {
		ref: "op://sa.rawkode.academy/cloudflare/api-tokens/workers"
	}
	environment: {
		production: {
			WEBSITE_DOMAIN: "enchiridion.rawkode.academy"
		}
		development: {
			WEBSITE_DOMAIN: "enchiridion.rawkode.dev"
		}
	}
	GOOGLE_CLIENT_ID: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-google/username"
	}
	GOOGLE_CLIENT_SECRET: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-google/password"
	}
	GITHUB_CLIENT_ID: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-github/username"
	}
	GITHUB_CLIENT_SECRET: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-github/password"
	}
	GITHUB_APP_ID: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-github-app/app-id"
	}
	GITHUB_APP_SLUG: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-github-app/slug"
	}
	GITHUB_APP_PRIVATE_KEY: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-github-app/private-key"
	}
	GITHUB_APP_WEBHOOK_SECRET: schema.#OnePasswordRef & {
		ref: "op://enchiridion/integration-github-app/webhook-secret"
	}
}
