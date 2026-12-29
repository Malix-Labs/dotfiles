---
name: engineering
description: "Load for software, architecture, Nix, git, CI, and systems tasks: minimalism, upstream-first reuse, strict invariants, comment/commit discipline, and external repository convention overrides."
---

# Engineering & Systems

## Minimalism & Rigor

- Combine rigor with minimalism: prefer the smallest complete solution, deletion over addition, minimal deltas over sane upstream defaults, SSoT, DRY, and cheap, clean abstractions over strict YAGNI.
- Reject speculative wrappers or unused "for later" code.
- Distinguish cheap idea capture (such as logging an issue) from build and maintenance commitment.

## Upstream-First Reuse & Removal Paths

- Before building locally, check whether the functionality already exists, belongs upstream, or fits a separate repository.
- Avoid vendoring where upstream is viable:

1. Upstream the fix unless a sound fix or PR already exists.
2. Consume upstream PRs or patch stacks directly when feasible (e.g., pinning an upstream PR commit or non-flake input rather than copying files into the repo).
3. When a temporary workaround or pinned PR input is required, keep the delta minimal and attach an upstream-linked removal path: a `BLOCKED-BY: <upstream-url>` draft revert/cleanup PR (with a `revert(...): ...` title and minimal body), an inline blocked-by comment, or an expiry check.

## Non-Negotiable Invariants

- Outside explicit throwaway spikes, never cut correctness, edge cases, security, or strong invariants (spec/data-first design, strong types, explicit state machines, declarativeness, purity, determinism, reproducibility, strict tooling).

## Comments, Commits & Conventions

- Comments and commits explain only non-obvious "why" and invariants, never what the code already states.
- Treat "industry standard" popularity as a weak quality proxy when designing owned or greenfield systems.
- When patching external codebases (e.g., `nixpkgs`, `home-manager`, `flox`, upstream PRs), existing repository conventions, style, and tooling override personal preferences.
