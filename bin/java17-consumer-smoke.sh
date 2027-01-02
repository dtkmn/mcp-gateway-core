#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(awk -F= '/^gatewayCoreVersion=/ { print $2; exit }' "${ROOT_DIR}/gradle.properties")"
SPRING_FRAMEWORK_VERSION="$(awk '
  sub(/^[[:space:]]*springFrameworkVersion[[:space:]]*=[[:space:]]*/, "") {
    sub(/[[:space:]]+$/, "")
    version = $0
    count++
  }
  END { if (count == 1) print version }
' "${ROOT_DIR}/gradle.properties")"
STAGING_REPOSITORY="${GATEWAY_CORE_STAGING_REPOSITORY:-${ROOT_DIR}/build/staging-repository}"

fail() {
  echo "$*" >&2
  exit 1
}

if [[ -z "${VERSION}" ]]; then
  fail "gatewayCoreVersion is missing from gradle.properties."
fi

if [[ ! "${SPRING_FRAMEWORK_VERSION}" =~ ^[0-9][[:alnum:]._-]*$ ]]; then
  fail "Set springFrameworkVersion once in gradle.properties to the adapter's Spring Framework version."
fi

if [[ -n "${JAVA_HOME:-}" ]]; then
  JAVA_BIN="${JAVA_HOME}/bin/java"
else
  JAVA_BIN="$(command -v java || true)"
fi

if [[ -z "${JAVA_BIN}" || ! -x "${JAVA_BIN}" ]]; then
  fail "java is not available; install/use Java 17 before running this smoke test."
fi

JAVA_MAJOR="$("${JAVA_BIN}" -version 2>&1 | awk -F '"' '/version/ { print $2; exit }' | awk -F. '{ print $1 }')"
if [[ "${JAVA_MAJOR}" != "17" ]]; then
  echo "This smoke test must run with Java 17. Current java version:" >&2
  "${JAVA_BIN}" -version >&2
  exit 1
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mcp-gateway-java17-consumer.XXXXXX")"
cleanup() {
  rm -rf "${WORK_DIR}"
}
trap cleanup EXIT

cat > "${WORK_DIR}/settings.gradle" <<'GRADLE'
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        exclusiveContent {
            forRepository {
                maven {
                    url = uri(System.getenv("GATEWAY_CORE_STAGING_REPOSITORY"))
                }
            }
            filter {
                includeGroup("io.github.dtkmn")
            }
        }
        mavenCentral()
    }
}

rootProject.name = "mcp-gateway-java17-consumer"
include "core-consumer", "webflux-consumer"
GRADLE

cat > "${WORK_DIR}/build.gradle" <<GRADLE
subprojects {
    apply plugin: 'application'

    java {
        toolchain {
            languageVersion = JavaLanguageVersion.of(17)
        }
    }
}

project(':core-consumer') {
    dependencies {
        implementation "io.github.dtkmn:mcp-gateway-core:${VERSION}"
    }

    application {
        mainClass = 'CoreSmoke'
    }
}

project(':webflux-consumer') {
    dependencies {
        implementation "io.github.dtkmn:mcp-gateway-spring-webflux:${VERSION}"
        implementation "org.springframework:spring-test:${SPRING_FRAMEWORK_VERSION}"
    }

    application {
        mainClass = 'WebFluxSmoke'
    }
}

GRADLE

# Exercise the published API on Java 17; detailed behavior stays in the unit tests.
mkdir -p "${WORK_DIR}/core-consumer/src/main/java"
cat > "${WORK_DIR}/core-consumer/src/main/java/CoreSmoke.java" <<'JAVA'
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import mcp.gateway.core.audit.GatewayAuditEvent;
import mcp.gateway.core.authz.McpToolAccessRegistry;
import mcp.gateway.core.authz.McpToolAccessRule;
import mcp.gateway.core.authz.McpToolAuthorizer;
import mcp.gateway.core.context.GatewayToolExecutionContext;
import mcp.gateway.core.invocation.McpToolInvocation;
import mcp.gateway.core.metadata.GatewayMetadataSnapshot;
import mcp.gateway.core.policy.ToolPolicyDecision;
import mcp.gateway.core.tool.McpToolRegistry;
import mcp.gateway.core.tool.McpToolSurface;

public final class CoreSmoke {
    public static void main(String[] args) {
        McpToolAccessRegistry accessRegistry = McpToolAccessRegistry.of(List.of(
                McpToolAccessRule.of("demo_tool", McpToolSurface.of("default"), List.of("demo:run")),
                McpToolAccessRule.of("inactive_tool", McpToolSurface.of("default"), List.of("demo:other"))
        ));
        McpToolRegistry activeTools = accessRegistry.activeToolRegistry(List.of("demo_tool"));
        if (!activeTools.contains("demo_tool") || activeTools.contains("inactive_tool")) {
            throw new IllegalStateException("Core consumer active catalog did not preserve the exposed subset");
        }
        McpToolAuthorizer authorizer = McpToolAuthorizer.of(accessRegistry, List.of("mcp:tools:list"));

        if (!authorizer.authorizeToolCall("demo_tool", List.of("demo:run"), false, true).allowed()) {
            throw new IllegalStateException("Authorized core consumer call was denied");
        }
        if (authorizer.authorizeToolCall("demo_tool", List.of(), false, true).allowed()) {
            throw new IllegalStateException("Core consumer call without scope was allowed");
        }
        GatewayToolExecutionContext context = GatewayToolExecutionContext.of(
                "demo-client", "demo-workspace", null,
                McpToolInvocation.fromJsonRpc("tools/call", "demo_tool"), null
        );
        if (!authorizer.authorize(List.of("demo:run"), context).allowed()) {
            throw new IllegalStateException("Strict core consumer call was denied");
        }
        if (authorizer.authorize(List.of("*"), context).allowed()) {
            throw new IllegalStateException("Strict core consumer accepted a universal wildcard grant");
        }
        List<String> sourceTags = new ArrayList<>(List.of("original"));
        Map<String, Object> snapshot = GatewayMetadataSnapshot.copyOf(Map.of("tags", sourceTags));
        GatewayAuditEvent event = GatewayAuditEvent.of("policy", "demo-client", "allow", snapshot);
        ToolPolicyDecision policy = ToolPolicyDecision.allow("approved", snapshot);
        sourceTags.clear();
        if (!List.of("original").equals(event.details().get("tags"))
                || !List.of("original").equals(policy.details().get("tags"))) {
            throw new IllegalStateException("Core consumer metadata snapshot changed with its source");
        }
    }
}
JAVA

mkdir -p "${WORK_DIR}/webflux-consumer/src/main/java"
cat > "${WORK_DIR}/webflux-consumer/src/main/java/WebFluxSmoke.java" <<'JAVA'
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import mcp.gateway.core.authz.McpToolAccessRegistry;
import mcp.gateway.core.authz.McpToolAccessRule;
import mcp.gateway.core.authz.McpToolAuthorizer;
import mcp.gateway.core.audit.GatewayAuditEvent;
import mcp.gateway.core.context.GatewayToolExecutionContext;
import mcp.gateway.core.tool.McpToolSurface;
import mcp.gateway.spring.webflux.McpAdapterRejectionReason;
import mcp.gateway.spring.webflux.McpGatewayAuthorizationMode;
import mcp.gateway.spring.webflux.McpGatewayAuditObservers;
import mcp.gateway.spring.webflux.McpGatewayWebFluxGovernanceFilter;
import org.springframework.core.io.buffer.DataBufferUtils;
import org.springframework.core.io.buffer.DataBuffers;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.mock.http.server.reactive.MockServerHttpRequest;
import org.springframework.mock.http.server.reactive.MockServerHttpResponse;
import org.springframework.mock.web.server.MockServerWebExchange;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.web.server.ServerWebExchange;
import org.springframework.web.server.WebFilterChain;
import reactor.core.publisher.Mono;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

public final class WebFluxSmoke {
    private static final String BODY = """
            {"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"demo_tool"}}
            """;

    public static void main(String[] args) {
        McpToolAccessRegistry activeAccessRegistry = McpToolAccessRegistry.of(List.of(
                McpToolAccessRule.of("demo_tool", McpToolSurface.of("default"), List.of("demo:run"))
        ));
        McpToolAuthorizer authorizer = McpToolAuthorizer.of(activeAccessRegistry, List.of("mcp:tools:list"));
        AtomicInteger adapterRejections = new AtomicInteger();
        AtomicReference<McpAdapterRejectionReason> adapterReason = new AtomicReference<>();
        List<GatewayAuditEvent> auditEvents = new ArrayList<>();
        McpGatewayAuditObservers audits = McpGatewayAuditObservers.of(auditEvents::add);
        McpGatewayWebFluxGovernanceFilter filter = McpGatewayWebFluxGovernanceFilter
                .builder(JsonMapper.builder().build(), (authentication, exchange, invocation) ->
                        GatewayToolExecutionContext.of(
                                authentication.getName(), "demo-workspace", null, invocation, null
                        ))
                .authorization(() -> McpGatewayAuthorizationMode.ENFORCE,
                        authorizer::authorize)
                .toolRegistry(activeAccessRegistry.activeToolRegistry(List.of("demo_tool")))
                .authorizationObserver(audits)
                .protectionRejectionObserver(audits)
                .invalidRequestObserver(audits)
                .adapterRejectionObserver((reason, requestId, correlationId) -> {
                    require(requestId != null, "Adapter diagnostic must contain the server request ID");
                    adapterReason.set(reason);
                    adapterRejections.incrementAndGet();
                    audits.rejected(reason, requestId, correlationId);
                })
                .build();

        AtomicReference<String> downstreamBody = new AtomicReference<>();
        filter.filter(exchange("demo:run"), captureBodyChain(downstreamBody)).block();
        require(BODY.equals(downstreamBody.get()), "Authorized request must reach downstream with its body");

        ServerWebExchange denied = exchange("demo:read");
        filter.filter(denied, ignored -> Mono.error(new IllegalStateException("Denied request reached downstream")))
                .block();
        require(HttpStatus.FORBIDDEN.equals(denied.getResponse().getStatusCode()),
                "Request without the required scope must return 403");
        String response = ((MockServerHttpResponse) denied.getResponse()).getBodyAsString().block();
        require(response != null && response.contains("insufficient_scope"),
                "Denied request must produce an authorization error response");
        require(adapterRejections.get() == 0, "Permission decisions must not duplicate adapter diagnostics");

        ServerWebExchange unavailable = exchange("demo:run", """
                {"jsonrpc":"2.0","id":9007199254740993,"method":"tools/call","params":{"name":"unavailable"}}
                """);
        filter.filter(unavailable, ignored -> Mono.error(new IllegalStateException("Unavailable tool reached downstream")))
                .block();
        require(HttpStatus.OK.equals(unavailable.getResponse().getStatusCode()),
                "Unavailable tool must return an MCP error over HTTP 200");
        require(!unavailable.getResponse().getHeaders().containsHeader(HttpHeaders.WWW_AUTHENTICATE),
                "Unavailable tool must not request additional permissions");
        JsonNode error = JsonMapper.builder().build().readTree(
                ((MockServerHttpResponse) unavailable.getResponse()).getBodyAsString().block());
        require(error.path("id").asLong() == 9007199254740993L, "Request ID must be preserved exactly");
        require(error.path("error").path("code").asInt() == -32602, "Unavailable tool must use code -32602");
        require("Unknown tool".equals(error.path("error").path("message").asString()),
                "Unavailable tool must not expose its configuration");
        require(adapterRejections.get() == 1 && adapterReason.get() == McpAdapterRejectionReason.UNKNOWN_TOOL
                        && "unknown_tool".equals(adapterReason.get().code()),
                "Unavailable tool must emit one typed adapter diagnostic");
        require(auditEvents.size() == 3, "Each consumer signal must produce exactly one audit event");
        require("authorization".equals(auditEvents.get(0).type())
                        && "allowed".equals(auditEvents.get(0).outcome())
                        && "denied".equals(auditEvents.get(1).outcome()),
                "Audit bridge must retain authorization outcomes");
        require("adapter_rejection".equals(auditEvents.get(2).type())
                        && "unknown_tool".equals(auditEvents.get(2).details().get("reason")),
                "Audit bridge must translate typed adapter diagnostics");
    }

    private static ServerWebExchange exchange(String scope) {
        return exchange(scope, BODY);
    }

    private static ServerWebExchange exchange(String scope, String body) {
        return MockServerWebExchange.from(MockServerHttpRequest.post("/mcp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .body(body))
                .mutate()
                .principal(Mono.just(new UsernamePasswordAuthenticationToken(
                        "demo-client", "n/a", List.of(new SimpleGrantedAuthority("SCOPE_" + scope))
                )))
                .build();
    }

    private static WebFilterChain captureBodyChain(AtomicReference<String> downstreamBody) {
        return exchange -> DataBufferUtils.join(exchange.getRequest().getBody())
                .doOnNext(buffer -> {
                    byte[] bytes = new byte[buffer.readableByteCount()];
                    buffer.read(bytes);
                    DataBuffers.release(buffer);
                    downstreamBody.set(new String(bytes, StandardCharsets.UTF_8));
                })
                .then();
    }

    private static void require(boolean condition, String message) {
        if (!condition) {
            throw new IllegalStateException(message);
        }
    }
}
JAVA

GATEWAY_CORE_STAGING_REPOSITORY="${STAGING_REPOSITORY}" \
  "${ROOT_DIR}/gradlew" -p "${WORK_DIR}" :core-consumer:run :webflux-consumer:run \
  --no-daemon --stacktrace

echo "Java 17 consumer smoke passed for core-only and WebFlux consumers using mcp-gateway artifacts ${VERSION}."
