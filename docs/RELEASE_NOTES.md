# Release Notes

## 0.12.0

[MCP Gateway Core](https://repo.maven.apache.org/maven2/io/github/dtkmn/mcp-gateway-core/0.12.0/)
and the [Spring WebFlux adapter](https://repo.maven.apache.org/maven2/io/github/dtkmn/mcp-gateway-spring-webflux/0.12.0/)
were released on 2027-01-02.

Both libraries are available on Maven Central. This release preserves the
existing public APIs and Java 17 support. Future minor releases may introduce
breaking changes.

**The WebFlux adapter now requires Spring Framework 7.1 or later.** The
adapter uses [`DataBuffers.release`](https://docs.spring.io/spring-framework/docs/current/javadoc-api/org/springframework/core/io/buffer/DataBuffers.html)
when reading request bodies. An application that forces `spring-core` to
`7.0.x` can compile successfully and then fail when the filter reads a
request because that version lacks `DataBuffers`.

### What changes for consumers

- **Core only.** `mcp-gateway-core` still requires only the JDK. No Spring
  upgrade is needed for a core-only application.
- **WebFlux.** The adapter's Maven dependencies change as shown below.
  Your application still controls any Spring Boot, Spring AI and MCP Java
  SDK dependencies. The adapter does not bring them in at runtime.

You can keep your existing tool registration, authorization callbacks and
audit event handling.

| Adapter dependency | 0.11.1 | 0.12.0 |
| --- | --- | --- |
| `io.github.dtkmn:mcp-gateway-core` | `0.11.1` | `0.12.0` |
| `org.springframework:spring-webflux` | `7.0.10` | `7.1.1` |
| `org.springframework.security:spring-security-core` | `7.1.2` | `7.2.1` |
| `tools.jackson.core:jackson-databind` | `3.2.4` | `3.3.1` |

### Upgrading from 0.11.1

1. Upgrade the Gateway libraries you use to `0.12.0` together. If your WebFlux
   application must stay on Spring Framework 7.0.x, keep the `0.11.1` adapter
   until you can upgrade Spring. Only `0.12.0` is currently supported for
   security fixes.
2. For WebFlux, check the **resolved runtime classpath**, especially if your
   application imports a bill of materials (BOM). Keep Spring Core and
   WebFlux on the same Framework line and review Spring Security and Jackson
   overrides. In a Gradle application, run
   `./gradlew dependencyInsight --dependency org.springframework:spring-core --configuration runtimeClasspath`.
3. Exercise an allowed request and a rejected request through your application's
   WebFlux filter. Check that the allowed body reaches the handler once and
   an oversized request returns HTTP 413 before dispatch when governance is active.

<a id="0111-public-preview-unpublished-candidate"></a>
<a id="0111-public-preview"></a>

## 0.11.1

Released on 2026-11-17. This patch updates the Spring WebFlux adapter's
dependencies. Both libraries retain Java 17 support and the `0.11.0` public
APIs. The core library still requires only the JDK.

- The adapter updates Spring WebFlux from `7.0.9` to `7.0.10`, Spring
  Security Core from `7.1.1` to `7.1.2`, and Jackson Databind from
  `3.2.3` to `3.2.4`. WebFlux brings in Reactor Core `3.8.8`.
- If your application manages Jackson versions, check that both Databind and
  Jackson Core resolve to `3.2.4` or a patched successor on your chosen line.
  The fixes cover polymorphic type validation in Databind and numeric length
  limits in Core's asynchronous parser.
  [Databind advisory (CVE-2026-110879)](https://github.com/FasterXML/jackson-databind/security/advisories/GHSA-m8xf-2cr7-77ph)
  and [Jackson Core advisory (CVE-2026-110729)](https://github.com/FasterXML/jackson-core/security/advisories/GHSA-vvjm-vc27-799r).
- The getting-started guide clarifies which workspace-access checks the host
  owns. A new integration guide follows a tool from registration through
  authorization in MCP ZAP Server `0.14.0` and shows how a rejected request
  is handled.
  [Spring AI/WebFlux integration reference](https://danieltse.org/mcp-gateway-core/reference/zap-integration/).

To upgrade from `0.11.0`, change the version of the artifact you already use
to `0.11.1`. Both are available on Maven Central.
[Core](https://repo.maven.apache.org/maven2/io/github/dtkmn/mcp-gateway-core/0.11.1/)
and [Spring WebFlux adapter](https://repo.maven.apache.org/maven2/io/github/dtkmn/mcp-gateway-spring-webflux/0.11.1/).

<a id="0110-public-preview-unpublished-candidate"></a>

## 0.11.0 Public Preview

`0.11.0` was released on 2026-10-01. Both public-preview artifacts are
available from Maven Central at
`io.github.dtkmn:mcp-gateway-core:0.11.0` and
`io.github.dtkmn:mcp-gateway-spring-webflux:0.11.0`. The published source commit
is `a64cc5283d92860930b8d4a7b00423c4bf1c2bb7`.
The artifacts remain public preview; the core remains JDK-only.

### Core APIs And Rate Limiting

- Add `McpToolAuthorizer.authorize(Collection<String>, GatewayToolExecutionContext)`
  as a strict decision-calculation shortcut equivalent to the existing
  `authorize(context, grantedScopes, false, true)` overload. It checks mapped
  requirements without wildcard bypass and supports `authorizer::authorize`
  in the WebFlux authorization callback. Governance still owns `ENFORCE`,
  `WARN`, and `DISABLED` behavior. Existing overloads and consumer policies remain
  available; this shortcut does not enforce a response or execute a tool.
- Add `McpToolAccessRegistry.activeToolRegistry(Collection<String>)` to select
  existing descriptors from the host's actual enabled tool names and check
  permission coverage together. Missing mappings are reported together;
  identity is case-sensitive, and null, blank, padded, or duplicate entries are
  rejected. Empty input produces an empty catalog. Existing lookup methods
  retain their normalization and behavior. The helper does not discover or
  register tools in a server.
- Add the opt-in `GatewayMetadataSnapshot.copyOf(Map<String, ?>)` utility for
  recursive snapshots of supported metadata maps, lists, sets, and immutable
  scalars, with cycle, depth, and value-count limits. Unsupported values fail
  explicitly. Existing audit-event and policy-decision constructors retain
  their shallow outer-map copy and custom-object compatibility; nested values
  remain shared unless the caller explicitly snapshots them.
- Retire idle rate-limit buckets only after they fully replenish under their
  own stored token policy. Admission no longer discards outstanding refill state
  based on another key's policy or wall-clock age alone. Each new-key admission
  inspects at most 64 retirement candidates and rotates retained candidates
  across attempts. Token debt and the tracked-key cap remain enforced; public
  rate-limiter signatures are unchanged.

### Spring WebFlux Adapter

- Validate custom resolver results through the existing interface. A resolver
  must return a non-null context preserving the supplied invocation's `kind`,
  `method`, and `toolName`; equal copies and context enrichment remain supported.
  Null or mismatched results normally return HTTP `500` with
  `{"error":"invalid_execution_context"}` before scope extraction, governance
  decisions, authorization/protection observations, or execution. An optional
  adapter diagnostic runs before the response. This validates trusted wiring;
  it does not validate tool arguments or change existing bypass paths.
- Add the opt-in `McpAdapterRejectionObserver`, typed `McpAdapterRejectionReason`
  codes, and `Builder.adapterRejectionObserver`. Five previously silent paths
  support diagnostics for invalid/missing tool-call ids, unavailable tools,
  enforced missing mappings, and invalid execution contexts. Installing the
  observer does not change the rejection response formats. Omitted wiring and
  existing constructors add no new correlation lookups; an installed observer
  resolves correlation and runs before the response write. Diagnostic failures
  propagate reactively and may prevent the normal response.
- Add `McpGatewayAuditObservers.of(GatewayAuditSink)` to bridge the four observer
  interfaces, including the new typed adapter diagnostics, to an application-owned
  audit sink. The helper creates documented pre-execution events with immutable
  generated details, omits unavailable identity/context fields, and excludes
  payloads and arguments. Install it through the four builder setters; no bridge,
  storage, metrics, or delivery backend is installed automatically. Callback or
  sink exceptions retain the reactive failure path.

### Upgrade Notes

- Review custom resolvers before upgrading: null contexts or changed invocations
  are now rejected before scope extraction and governance with the generic
  HTTP `500` response described above. Resolver enrichment that preserves the
  invocation remains supported.
- A full rate-limit map may return the existing one-second rejection before a
  later attempt finds an eligible bucket elsewhere in the map. A smaller
  incoming tracked-key limit may require multiple bounded passes. Callers should
  honor retry delays rather than retry in a tight loop.
- The new authorizer, active-catalog, metadata, diagnostics, and audit helpers
  are opt-in. Observer setters replace their callbacks; applications that need
  multiple observers must compose them. Audit events describe decisions before
  execution, not successful tool completion.
- Check the consuming application's resolved dependency versions when framework
  dependency management overrides the adapter's requested Jackson version.
  Test-stack updates in this repository do not upgrade a consuming server.

### Dependencies, Documentation And Verification

- Update the adapter's published Jackson Databind dependency from `3.1.6` to
  `3.2.3`, with Jackson Core `3.2.3` and Jackson Annotations `2.22`. It continues
  to use Jackson 3 `JsonMapper`; no runtime dependencies are added to the core.
- Update integration-test dependencies to MCP Java SDK `2.0.1`, Netty
  `4.2.18.Final`, Logback `1.6.4`, and Log4j-to-SLF4J `2.26.1`; update JUnit to
  `6.1.3` in both modules. These remain test dependencies, outside the published
  adapter dependency graph.
- Update the Gradle Wrapper to `9.8.0`, retaining Java 17 compilation targets,
  module-owned JAR checks, the core `java.base`-only check, and adapter runtime
  bytecode checks. Extend the clean Java 17 consumer smoke checks to exercise the
  new APIs. Add regression coverage for limiter retirement and policy precedence.
- Update the documentation site's Astro dependency to `7.3.5` and Sharp to
  `0.35.5`; correct public guide links and check published-version consistency
  in the generated site. These are documentation-build dependencies.
- Clarify authorization/governance decision states and direct record-construction
  limits without changing existing constructor checks or adding factories.
  Update rate examples to share a caller quota using trusted principal identity
  and use one `TokenBucketRateLimiter.Attempt` for both the decision and retry
  delay. `Attempt` was already published in `0.10.0`; adopting it in examples
  is a documentation change.

## 0.10.0 Public Preview

`0.10.0` superseded `0.9.0`. The core library and optional Spring WebFlux adapter are
available from Maven Central at `io.github.dtkmn:mcp-gateway-core:0.10.0` and
`io.github.dtkmn:mcp-gateway-spring-webflux:0.10.0`. The published source commit
is `aae895e626151b555745d888c7b283851cfce44c`.

### Spring WebFlux Tool-Call Handling

- Add the optional `toolRegistry(McpToolRegistry)` filter-builder setting. The
  host supplies the existing core registry containing exactly its registered,
  enabled tools. No additional catalog or product-specific tool mode is added.
- With that registry configured, check availability for well-formed tool calls
  before permissions or abuse protection. Unknown and disabled tools receive
  the same HTTP `200`, JSON-RPC `-32602` response with the generic `Unknown tool`
  message and the original request id; neither request reaches tool execution.
- Preserve HTTP `403` for enforced scope denials on active tools. An active
  tool rejected by enforced authorization because its permission mapping is
  missing receives a generic JSON-RPC `-32603` internal error without exposing
  registry or policy details.
- Reject explicit invalid tool-call ids with HTTP `400` and JSON-RPC `-32600`.
  Accept id-less tool-call notifications with HTTP `202` without executing a
  tool. Ordinary notifications and recognized JSON-RPC response envelopes keep
  their existing downstream handling.
- Keep registry-aware filtering active even when authorization and protection
  are disabled. Existing constructors and builder configurations without a
  registry retain their previous behavior.

This handling is opt-in: upgrading the library alone does not wire a host's
active tools into the filter. Hosts must keep discovery, dispatch, and complete
permission mappings consistent, and run authentication before the governance
filter. An existing `McpToolAccessRegistry.toolRegistry()` can be reused when
its access rules were validated against the active tool set. The adapter does
not discover tools or configure ZAP or Spring AI runtimes. See the
[active-tool registry contract](https://danieltse.org/mcp-gateway-core/reference/contract-reference/#active-tool-registry)
for the response and integration details.

### Core Rate-Limiter API

- Add `TokenBucketRateLimiter.attempt(String, Policy)` and its public `Attempt`
  result, returning the allow/deny decision and retry delay from the same
  consumption attempt instead of requiring a separate retry-delay lookup.
- Allowed attempts report zero retry delay. Rejected attempts report at least
  one second, including the fallback when a new key cannot be admitted because
  the tracked-key limit is full.
- Retain the existing `tryConsume` and `retryAfterSeconds` APIs. The core remains
  framework-neutral with no runtime dependencies. The tool-availability fix
  does not change the core authorization engine.

Callers opt into the combined result by using `attempt`; existing governance
flows are not automatically switched to the new API.

### Dependency Updates

- Update the adapter's published dependencies to Spring Framework `7.0.9`,
  Spring Security `7.1.1`, and Jackson `3.1.6`; the Spring Framework update also
  brings Reactor Core `3.8.7`.
- Align the integration-test stack with Spring Boot `4.1.1`, Spring AI `2.0.1`,
  Reactor test support `3.8.7`, Reactor Netty `1.3.7`, and Netty `4.2.17.Final`.
  MCP Java SDK remains `2.0.0`. Spring Boot, Spring AI, MCP SDK, and Netty are
  test dependencies here, not new published adapter dependencies.
- These patch updates address the dependency versions flagged during this
  release's Snyk review. Consuming applications must also update and verify
  their own runtime dependency management; this repository's test-dependency
  updates do not upgrade a consuming server's runtime or configure its wiring.

### Build And Release Verification

- Update the Gradle Wrapper to `9.7.1` and consolidate development and release
  preparation around `verifyGatewayDevelopment`, followed by clean Java 17
  consumer checks against the staged publications.
- Retain Java 17 compilation targets, module-owned JAR class checks, the core
  `java.base`-only dependency check, and adapter runtime bytecode checks.
  Signing and Central bundle validation remain in the guarded release script.
- Separate successful Snyk scanning/uploading from the vulnerability result:
  the `Snyk vulnerabilities` commit status fails when findings remain even if
  the scan workflow itself completed successfully.

## 0.9.0 Public Preview

`0.9.0` was the preceding published version of both public-preview artifacts and
superseded `0.8.0`. The core library and optional Spring WebFlux adapter are
available from Maven Central at `io.github.dtkmn:mcp-gateway-core:0.9.0` and
`io.github.dtkmn:mcp-gateway-spring-webflux:0.9.0`. The published source commit
is `46b0ec29e43466c9aea5251c53bcc2f0f6a96f58`.

### Spring WebFlux Adapter Configuration

- Add a fluent `McpGatewayWebFluxGovernanceFilter` builder with required
  `JsonMapper` and `McpGatewayWebFluxContextResolver` inputs, named optional
  collaborators, and paired callbacks for dynamic authorization and protection.
- Require at least one authorization or protection evaluator before `build()`
  succeeds. Existing defaults and public constructors remain unchanged.
- Keep Spring bean registration and policy decisions in the consuming runtime.

## 0.8.0 Public Preview

`0.8.0` supersedes `0.7.2`. The core library and optional Spring WebFlux adapter are
available from Maven Central at `io.github.dtkmn:mcp-gateway-core:0.8.0` and
`io.github.dtkmn:mcp-gateway-spring-webflux:0.8.0`. The published source commit
is `2f533f76032848e6d4abcef1144b008144f8e136`.

### API And Binary Deltas

Breaking changes included in this release:

- Replace the Spring WebFlux adapter's Jackson 2 dependency
  (`com.fasterxml.jackson.core:jackson-databind`) with the Jackson 3.1 LTS line
  (`tools.jackson.core:jackson-databind:3.1.5`).
- Replace Jackson 2 `ObjectMapper` parameters on all public
  `McpGatewayWebFluxGovernanceFilter` constructors and the
  `McpJsonRpcToolInvocationParser` constructor with Jackson 3
  `tools.jackson.databind.json.JsonMapper`.
- Require existing adapter consumers to migrate their imports, mapper bean, and
  constructor wiring. For Spring Boot 4.1 applications, inject Boot's
  auto-configured Jackson 3 `JsonMapper`. Standalone consumers can create one
  with `JsonMapper.builder().build()`.

The Jackson type change alters JVM constructor descriptors and is intentionally
neither source- nor binary-compatible with `0.7.2`. It is released as `0.8.0`
rather than presented as a backward-compatible `0.7.x` patch.

The `mcp-gateway-core` implementation, public API, Java 17 target, and empty
runtime dependency graph are unchanged; its version moves in lockstep because
the two modules are published as one release.

### Spring Platform Upgrade

- Align the adapter test platform with Spring Boot `4.1.0`, Spring AI `2.0.0`,
  and MCP Java SDK `2.0.0`.
- Update Spring Security to `7.1.0` and Reactor test support to `3.8.6`.
- Exercise the MCP `2025-11-25` protocol and the Jackson 3 MCP JSON mapper in
  the server-initiated keep-alive response regression test.

## 0.7.2 Public Preview

`0.7.2` was the preceding published version of both public-preview artifacts.
The core library and optional Spring WebFlux adapter remain available from
Maven Central at `io.github.dtkmn:mcp-gateway-core:0.7.2` and
`io.github.dtkmn:mcp-gateway-spring-webflux:0.7.2`. The published source commit
is `c2f3eac20c3348fe48881cf19196edcf93e680eb`.

### Spring WebFlux Adapter Correctness

- Restore the response pass-through required for server-initiated Streamable
  HTTP requests by distinguishing response envelopes from requests on the shared
  MCP `POST` endpoint. Responses to server-initiated ping, roots, sampling,
  elicitation, and other requests now reach the downstream MCP runtime instead
  of being rejected for a missing `method`.
- Keep the response path narrow: recognized envelopes require no `method`, a
  string or numeric `id`, and exactly one of `result` or `error`. Any request
  carrying a `method` remains governed even if response fields are also present.
  Duplicate fields, case-variant governance fields, batch bodies, and objects
  that fail this minimal discriminator retain fail-closed behavior. Full
  JSON-RPC response validation and correlation remain downstream concerns.
- Skip request context, scope extraction, authorization, and action-based abuse
  protection for response envelopes while preserving the message body, session
  headers, configured body-size limit, surrounding security chain, and
  downstream protocol/session validation.

There were no public API changes in this patch.

## 0.7.1 Public Preview

`0.7.1` was the preceding public-preview release of both artifacts. The core
library and optional Spring WebFlux adapter remain available from Maven Central
at `io.github.dtkmn:mcp-gateway-core:0.7.1` and
`io.github.dtkmn:mcp-gateway-spring-webflux:0.7.1`.

### Security And Release Integrity

- Update the WebFlux adapter's default `jackson-databind` dependency to `2.21.5`,
  the fixed 2.21.x release for CVE-2026-54515. Consumers should upgrade to
  `mcp-gateway-spring-webflux:0.7.1`; consumers temporarily held on `0.7.0`
  should override Jackson to a fixed release.
- Pin the Gradle 9.6.1 distribution checksum and validate the checked-in Gradle
  Wrapper in every GitHub workflow that executes it.
- Pin every remote GitHub Action and reusable workflow to a reviewed full
  commit SHA, and enable the repository setting that rejects non-SHA action
  references.
- Enforce action pinning by structurally parsing the decoded YAML job and step
  `uses` nodes instead of matching raw text. The fail-closed check rejects
  duplicate or invalid workflow shapes, aliases or merges that conceal action
  references, and local action references until recursive local-manifest
  inspection is implemented.
- Protect release signing and Central credentials with the main-only
  `central-validation-upload` environment. A trusted reviewer distinct from the
  workflow dispatcher must approve each run, self-review is prevented,
  administrator bypass is disabled, and the credentials exist only as
  environment secrets.
- Refuse Central validation uploads when either Maven coordinate already exists,
  preventing an immutable release version from being reused.
- Accept release signatures made by a signing subkey while still requiring the
  configured full primary-key fingerprint.
- Run both clean Java 17 consumer checks against the exact non-snapshot staging
  repository inside the guarded Central path, before artifacts are signed or
  uploaded.
- Verify timestamped snapshot JAR, POM, sources, Javadocs, and checksums for both
  modules from Maven metadata in the development gate.

### Core Correctness

- Make token-bucket creation and stale eviction race-safe under concurrent keys,
  honor `maxTrackedKeys` values down to `1`, saturate stale-age arithmetic, and
  prevent policy changes from retroactively crediting tokens at a new refill
  rate.
- Keep MCP tool selectors exact and case-sensitive, reject malformed empty
  subdomain matches such as `.example.com` for `*.example.com`, and make
  overnight policy-window days refer to the day the window starts.
- Harden `UrlScope` against authority/path parser differentials by validating
  original raw and decoded URI components before normalization, then rejecting
  user information, encoded backslashes and controls, multiply encoded paths,
  malformed percent-encoded UTF-8, malformed ports, and raw Unicode hosts while
  accepting normalized ASCII and punycode host names.
- Normalize direct `McpAbuseProtectionDecision` construction so allow decisions
  cannot carry rejection fields and rejected decisions always have safe fallback
  codes, reasons, and retry delays.
- Require configured authorization scopes to be valid RFC 6749 scope tokens.

### Spring WebFlux Adapter Correctness

- Match the configured endpoint relative to the application context and compare
  matrix-parameterized path segments by route value, closing context-path and
  matrix-parameter governance bypasses without broadening matches to subpaths.
- Restrict request-size recovery to the adapter's own body read so a downstream
  `DataBufferLimitException` propagates instead of being rewritten as an adapter
  `413` response.
- Reject duplicate JSON object fields and whitespace-padded method/tool
  identifiers while governance is active, avoiding authorization/execution
  parser differentials.
- Sanitize correlation headers, fall back through the configured resolver when a
  context has no correlation id, ignore unauthenticated/anonymous or blank
  Spring scopes, and omit unsafe scope values from `WWW-Authenticate`.
- Release cached request buffers reliably, replace conflicting transfer framing
  when replaying a body, normalize null scopes from custom extractors, and defer
  filter work so observer failures remain reactive and fail closed.

### Verification

The release code passed development CI, CodeQL, Snyk, the public-preview
publication proof, both clean Java 17 consumer checks, and the documentation
build. Independently approved dry-run and validation-upload jobs from exact
source commit `0f5fe82da70fc335f0e0fc9e93833621077d1064` imported only the
environment-scoped signing key, built and signed both `0.7.1` modules, and
verified the closed-world bundle and detached signatures before upload.

After manual publication, both coordinates and all 48 expected POM, binary,
sources, Javadocs, checksum, and detached-signature files were retrieved from
Maven Central and matched the approved upload bundle byte for byte. Signatures
resolved to primary fingerprint
`CC460079AB0687AC3DBB96DDE15DFDE144C104C1`, Maven metadata reported `0.7.1` as
the latest release for both modules at that time, and a fresh external Java 17
consumer resolved and ran both artifacts using Maven Central as its only
repository.

There are no new public API/binary deltas in this patch.

## 0.7.0 Public Preview

`0.7.0` is a hardening release for public-preview consumers. It ships WebFlux
fail-closed request-shape behavior.

### API And Binary Deltas

Accepted compatible additions:

- `mcp-gateway-spring-webflux` adds `McpInvalidRequestObserver` so runtimes can
  observe adapter-level invalid request rejections without receiving request
  payloads. Observer arguments are `reason`, server HTTP `requestId`, and
  resolved `correlationId`; request payloads are never echoed.
- `McpGatewayWebFluxGovernanceFilter` adds an overload that accepts
  `McpInvalidRequestObserver`. Existing constructors remain available and use a
  no-op observer.

<a id="0.7.0-behavior-clarifications"></a>
### Behavior Clarifications

WebFlux request-shape handling is fail-closed when governance is active.
Governance is active when authorization policy is enabled or abuse protection is
enabled. The adapter rejects malformed JSON, unsupported JSON-RPC batches,
non-object requests, missing or invalid `method`, and invalid
`tools/call.params.name` before principal lookup, context resolution, scope
extraction, authorization, protection, or downstream body replay.

JSON-RPC batch arrays are unsupported by the governance adapter when governance
is active and return `400` with reason `batch_not_supported`. Batches are not
universally rejected by the transport: when both authorization and protection
governance are inactive, the adapter leaves the request body untouched and
passes batch bodies downstream unchanged.

Invalid request responses use adapter JSON, not a JSON-RPC error envelope:
HTTP `400`, a JSON-compatible `Content-Type`, `error` value
`invalid_json_rpc_request`, one of the stable low-cardinality `reason` values,
ISO-8601 `timestamp`, resolved `correlationId`, and the server HTTP request id
as `requestId`. JSON-RPC `id` is not reflected as `requestId` and no request
payload is echoed. Oversized bodies are rejected with HTTP `413` and
`request_body_too_large` only when governance is active; with governance
inactive, the adapter preserves exact downstream pass-through behavior.

The adapter does not require or validate the JSON-RPC `jsonrpc` version field
for `0.7.0`. Valid non-tool JSON-RPC methods remain non-authorizable:
authorization is skipped for them, while abuse protection still runs when
enabled.

Behavior clarifications are recorded in release notes.

<a id="0.7.0-verification"></a>
### Verification

Publication verification passed for this release. The current commands for
build, consumer, and documentation verification are:

```bash
./gradlew verifyGatewayDevelopment --no-daemon --stacktrace --warning-mode fail
./bin/java17-consumer-smoke.sh
npm --prefix docs-site run build
```
