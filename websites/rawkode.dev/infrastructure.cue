package cuenv

import (
	"github.com/cuenv/cuenv/schema"
	"registry.terraform.io/cloudflare/cloudflare:cloudflare_provider"
	secrets_store_secret "registry.terraform.io/cloudflare/cloudflare/resources/cloudflare_secrets_store_secret"
)

// REPO_KEM_KEY lives in the account's Cloudflare Secrets Store and reaches the
// production Worker through `secrets_store_secrets` in wrangler.jsonc, which
// must name the same store and secret. Previews do not bind it.
_account:              "0aeb879de8e3cdde5fb3d413025222ce"
_secretsStoreId:       "492e5e40b9d64ebeac7e7a77db91ff6e" // default_secrets_store
_repoKemKeySecretName: "rawkode-dev-repo-kem-key"

infrastructure: {
	// The cuenv-state R2 bucket that rawkode.academy uses. State is keyed by
	// module path, so this repository's records never mix with its records.
	// The state holds the secret's value in plaintext: keep the bucket private.
	state: s3: {
		bucket:          "cuenv-state"
		region:          "auto"
		endpoint:        "https://\(_account).r2.cloudflarestorage.com"
		accessKeyId:     schema.#OnePasswordRef & {ref: "op://sa.rawkode.academy/cuenv-state/access-key-id"}
		secretAccessKey: schema.#OnePasswordRef & {ref: "op://sa.rawkode.academy/cuenv-state/secret-access-key"}
	}

	// Selected with `cuenv -e production`, which also brings in the production
	// CLOUDFLARE_API_TOKEN from env.cue for the provider.
	environments: production: {
		providers: cloudflare: cloudflare_provider.#Provider

		resources: repo_kem_key: secrets_store_secret.#Resource & {
			configuration: {
				account_id: _account
				store_id:   _secretsStoreId
				name:       _repoKemKeySecretName
				scopes: ["workers"]
				comment: "rawkode.dev Alteran PDS: P-256 key behind did:web:rawkode.dev#atproto_kem"
				// The 1Password item is the source of truth, so the key never
				// changes unless someone changes it there. Changing it rotates
				// #atproto_kem and invalidates in-flight ATProto Spaces credentials.
				value: schema.#OnePasswordRef & {ref: "op://sa.rawkode.academy/rawkode-dev-pds/repo-kem-key"}
			}
		}
	}
}
