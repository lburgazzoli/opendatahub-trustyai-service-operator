# Manifest lint profile registry for kube-linter.
#
# Include from the root Makefile (GNU Make):
#
#     include hack/lint-manifests.mk
#
# One explicit target per deployment context calls the generic engine
# (hack/lint-manifests.sh), which lints exactly one profile per
# invocation and never changes when profiles change. Targets are
# enumerated — not a pattern rule — so a mistyped profile name fails
# with "No rule to make target" instead of linting nothing.
#
# Per-profile failure level: findings fail by default. To make one
# profile advisory (findings warn; operational errors still fail), set a
# target-specific variable next to its target — the same override governs
# local and CI runs — with the rationale and re-arm path (delete the
# override line; tracking issue) in a comment. The export is required:
# without it the override only reaches the recipe when the variable
# already came from make's environment, so a plain local run would
# silently stay strict:
#
#     # Vendored manifests; fixes are upstream (tracked in ISSUE-1).
#     # Re-arm: delete the override line.
#     # lint-manifests/vendored-rhai: export KUBE_LINTER_FAIL_ON_FINDINGS = false
#
# Renderer pin: the repository's own Kustomize pin (KUSTOMIZE_VERSION in
# the root Makefile, v5.7.0), run as a pinned `go run` module. The roots
# are built without --enable-helm: none declares `helmCharts` (the same
# render shape `make policy-check` uses), and the CI lane does not pin
# Helm — a root that ever adds a chart fails its render loudly here
# instead of silently depending on the runner's moving preinstalled Helm.

KUSTOMIZE_MODULE := sigs.k8s.io/kustomize/kustomize/v5@v5.7.0

# Profile names are lowercase alphanumeric segments with hyphens or
# underscores, optionally slash-separated (overlays/prod): CI validates
# this shape before using a profile name, so a name outside it fails
# the workflow instead of linting.

LINT_PROFILES := base odh rhoai lmes odh-kueue testing mcp-guardrails module-default

.PHONY: lint-manifests print-lint-profiles $(addprefix lint-manifests/,$(LINT_PROFILES))

# One profile per deployment context: the roots `make policy-check`
# renders (config/base + the six overlays), plus the module operator's
# own deployment root. trustyai-operator-module/config/manifests-template
# is byte-identical to config/ (enforced by the manifest-consistency
# workflow) and needs no separate profile.

lint-manifests/base:
	bash ./hack/lint-manifests.sh base config/base/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/base

lint-manifests/odh:
	bash ./hack/lint-manifests.sh odh config/overlays/odh/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/overlays/odh

lint-manifests/rhoai:
	bash ./hack/lint-manifests.sh rhoai config/overlays/rhoai/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/overlays/rhoai

lint-manifests/lmes:
	bash ./hack/lint-manifests.sh lmes config/overlays/lmes/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/overlays/lmes

lint-manifests/odh-kueue:
	bash ./hack/lint-manifests.sh odh-kueue config/overlays/odh-kueue/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/overlays/odh-kueue

lint-manifests/testing:
	bash ./hack/lint-manifests.sh testing config/overlays/testing/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/overlays/testing

lint-manifests/mcp-guardrails:
	bash ./hack/lint-manifests.sh mcp-guardrails config/overlays/mcp-guardrails/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build config/overlays/mcp-guardrails

lint-manifests/module-default:
	bash ./hack/lint-manifests.sh module-default trustyai-operator-module/config/default/kustomization.yaml \
	  $(KUSTOMIZE_MODULE) build trustyai-operator-module/config/default

lint-manifests: ## Lint every manifest profile (all run; fails afterwards)
	@failed=0; for profile in $(LINT_PROFILES); do \
	  $(MAKE) --no-print-directory lint-manifests/$$profile || failed=1; done; exit $$failed

# CI discovers its matrix from this target: the workflow converts the
# output to a JSON matrix object. The contract — one plain profile per
# line, nothing else — is load-bearing.
print-lint-profiles: ## Print the lint profile list, one per line
	@printf '%s\n' $(LINT_PROFILES)
