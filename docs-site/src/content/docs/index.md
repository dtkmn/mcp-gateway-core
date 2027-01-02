---
title: MCP Gateway Core
description: Java contracts and Spring WebFlux adapters for MCP tool governance.
template: splash
hero:
  title: MCP Gateway Core
  tagline: Java contracts and Spring WebFlux adapters for MCP tool governance.
  actions:
    - text: Get started
      link: guides/getting-started/
      icon: right-arrow
    - text: Contract reference
      link: reference/contract-reference/
      variant: secondary
---

`mcp-gateway-core` is a Java contract library for MCP
tool-governance runtimes. It provides shared vocabulary and deterministic
helpers for tool identity, authorization, policy decisions, audit events, abuse
protection, correlation IDs, URL scoping, and rate limiting.

The optional `mcp-gateway-spring-webflux` artifact adds a WebFlux governance
filter over those contracts. It is not a full gateway runtime, proxy data plane,
scanner integration, UI, or service mesh.

`mcp-gateway-core`'s lane is deliberately narrow: embeddable governance
contracts for Java MCP tool runtimes. It is not an MCP server SDK, Spring Boot
starter, OAuth provider, policy language, plugin system, proxy, or data plane.

The latest published release is `0.12.0`. Core requires only Java 17
or later. The **WebFlux adapter now requires Spring Framework 7.1 or later**.
If your application manages Spring versions, check the resolved `spring-core`
version against the [0.12.0 upgrade notes](maintainers/release-notes/#0120).

The adapter checks tool availability before permissions when the host supplies
its active-tool registry. The core's combined rate-limit decision and retry-delay
result, `TokenBucketRateLimiter.attempt`, is available since `0.10.0`.
Version `0.11.0` introduced active-catalog selection, opt-in strict authorization,
metadata snapshots, adapter diagnostics, and an audit-observer bridge.

## Choose Your Path

| Need | Start Here |
| --- | --- |
| Wire the library into an MCP server | [Getting started](guides/getting-started/) |
| Trace a working Spring AI/WebFlux consumer | [Integration reference](reference/zap-integration/) · [MCP ZAP Server v0.20.0 upgrade guide](https://danieltse.org/mcp-zap-server/releases/0.20.0/) |
| Understand every field and enum value | [Contract reference](reference/contract-reference/) |
| See package ownership boundaries | [Module map](reference/modules/) |
| Check compatibility promises and non-promises | [Compatibility](reference/compatibility/) |
| Review release history and migration notes | [Release notes](maintainers/release-notes/) |
| Understand where this project is going | [Roadmap](project/roadmap/) |

## Coordinates

Use the same version for both artifacts if you declare them together.

```groovy
implementation "io.github.dtkmn:mcp-gateway-core:0.12.0"
implementation "io.github.dtkmn:mcp-gateway-spring-webflux:0.12.0" // optional
```

## Boundary

Use this library when you are building an MCP gateway/security layer and need
shared Java contracts for tool-level governance.

Use a runtime gateway or proxy when you need traffic routing, Kubernetes Gateway
API integration, service discovery, backend federation, or data-plane
operations.
