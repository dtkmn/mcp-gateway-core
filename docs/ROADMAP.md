# Roadmap

This roadmap is intentionally conservative. `mcp-gateway-core` should become a
trustworthy MCP governance library before it tries to become anything larger.

<a id="current-stage-public-preview"></a>

## Current priorities

Both libraries are available on Maven Central. Future minor releases may
introduce breaking changes.

- operate and consume the published `0.12.0` release and gather
  evidence from its authorization, active-catalog, audit, metadata, and rate-limit
  APIs;
- keep the core artifact JDK-only and framework support in separate adapter
  artifacts;
- prove published and staged artifacts with current Java 17 core-only and
  WebFlux consumers;
- keep WebFlux request-shape, activation, pass-through, and invalid-request
  observer behavior pinned by tests;
- reject scanner, runtime, private, and data-plane coupling;
- publish only artifacts that pass the build, consumer, and signed release
  bundle checks.

## Near-Term Work

1. **0.12.0 consumer adoption**

   `0.12.0` is the latest published version. Keep public dependency examples
   aligned with Maven Central, gather evidence from real consumers, and require
   downstream adapter consumers to keep identity, policy, and observability
   decisions explicit when using the fluent builder. Hosts must opt into
   existence-first tool-call handling with a registry of exactly their active
   tools; upgrading alone retains legacy behavior. Gather consumer evidence for
   the core's combined rate-limit decision and retry-delay result as well.
   Adopt the existing helpers where actual consumer call sites benefit, and verify
   resolver compatibility before upgrading. Treat any disagreement between
   public docs and Central as a release-blocking documentation defect.

2. **Consumer proof**

   Keep downstream runtime builds consuming the published artifact, not copied
   source. The core API must stay MCP-neutral even when the first consumer is a
   security runtime.

3. **Contract hardening**

   Expand behavior regression tests only around public contract families that
   downstream consumers actually use.

4. **Adapter proof**

   Prove the Spring WebFlux adapter against real downstream MCP runtimes without
   letting framework dependencies leak into `mcp-gateway-core`.

5. **Documentation quality**

   Keep the module map, compatibility policy, release policy, and security
   policy aligned with shipped code. Do not add marketing pages until there is
   a runtime behavior or consumer proof behind the claim.

6. **Security hygiene**

   Run GitHub-native dependency and code scanning, keep release signing gates
   strict, and add external scanning only when ownership and token management
   are explicit.

## Graduation Criteria For Stable API

Do not call this stable until all of these are true:

- at least two downstream consumers use the published artifact without source
  copying;
- release notes clearly distinguish compatible additions from breaking changes;
- Javadocs are clean enough for public API users;
- security scanning and release-signing gates are required in CI;
- adapter artifacts pass class ownership and Java 17 dependency checks;
- the compatibility policy defines what SemVer means for this library.

## Non-Goals

This repository is not trying to become:

- a proxy or traffic data plane;
- a Kubernetes Gateway API implementation;
- an agent runtime;
- a scanner integration layer;
- a policy engine with its own language;
- a marketplace or plugin loader.

Those may be valid products. They are not this library's job.
