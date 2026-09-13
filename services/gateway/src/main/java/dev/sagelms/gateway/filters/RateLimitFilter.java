package dev.sagelms.gateway.filters;

import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import java.time.Duration;
import java.util.Set;

/**
 * Global Gateway rate limiting filter using Redis sliding window counters.
 *
 * <p>Uses a per-minute bucket approach:
 * <ul>
 *   <li>Key: {@code rate:<identifier>:<epoch_minute>}</li>
 *   <li>Identifier: X-User-Id header if authenticated, else client IP</li>
 *   <li>TTL: 60 seconds (auto-expires after the minute window ends)</li>
 * </ul>
 * </p>
 *
 * <p>Limits:
 * <ul>
 *   <li>AI Tutor routes ({@code /api/v1/ai/chat}): 10 requests/minute</li>
 *   <li>All other authenticated routes: 30 requests/minute</li>
 *   <li>Public routes (login, register, actuator): unlimited</li>
 * </ul>
 * </p>
 */
@Component
public class RateLimitFilter implements GlobalFilter, Ordered {

    private static final String RATE_PREFIX = "rate:";
    private static final int AI_TUTOR_LIMIT = 10;
    private static final int DEFAULT_LIMIT = 30;

    /** Paths that are exempt from rate limiting */
    private static final Set<String> PUBLIC_PATHS = Set.of(
            "/api/v1/auth/login",
            "/api/v1/auth/register",
            "/api/v1/auth/refresh",
            "/api/v1/auth/register/instructor"
    );

    private final ReactiveStringRedisTemplate redisTemplate;

    public RateLimitFilter(ReactiveStringRedisTemplate redisTemplate) {
        this.redisTemplate = redisTemplate;
    }

    @Override
    public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
        String path = exchange.getRequest().getURI().getPath();

        // Skip rate limiting for public paths
        if (isPublicPath(path)) {
            return chain.filter(exchange);
        }

        // Skip paths starting with /actuator
        if (path.startsWith("/actuator")) {
            return chain.filter(exchange);
        }

        String identifier = resolveIdentifier(exchange);
        int limit = resolveLimit(path);
        long epochMinute = System.currentTimeMillis() / 60_000;
        String redisKey = RATE_PREFIX + identifier + ":" + epochMinute;

        return redisTemplate.opsForValue()
                .increment(redisKey)
                .flatMap(count -> {
                    // Set TTL on the first increment (new window)
                    Mono<Boolean> expireMono = (count == 1)
                            ? redisTemplate.expire(redisKey, Duration.ofSeconds(65)) // 65s buffer
                            : Mono.just(false);

                    return expireMono.flatMap(ignored -> {
                        if (count > limit) {
                            exchange.getResponse().setStatusCode(HttpStatus.TOO_MANY_REQUESTS);
                            exchange.getResponse().getHeaders().add(
                                    "X-RateLimit-Limit", String.valueOf(limit));
                            exchange.getResponse().getHeaders().add(
                                    "X-RateLimit-Remaining", "0");
                            exchange.getResponse().getHeaders().add(
                                    "Retry-After", "60");
                            return exchange.getResponse().setComplete();
                        }
                        // Add informational headers
                        exchange.getResponse().getHeaders().add(
                                "X-RateLimit-Limit", String.valueOf(limit));
                        exchange.getResponse().getHeaders().add(
                                "X-RateLimit-Remaining", String.valueOf(Math.max(0, limit - count)));
                        return chain.filter(exchange);
                    });
                });
    }

    /**
     * Resolves the rate limit key identifier.
     * Prefer authenticated user ID for accuracy; fall back to remote IP.
     */
    private String resolveIdentifier(ServerWebExchange exchange) {
        String userId = exchange.getRequest().getHeaders().getFirst("X-User-Id");
        if (userId != null && !userId.isBlank()) {
            return "user:" + userId;
        }
        // Fallback to IP (handles pre-auth requests or unauthenticated paths)
        String forwardedFor = exchange.getRequest().getHeaders().getFirst("X-Forwarded-For");
        if (forwardedFor != null && !forwardedFor.isBlank()) {
            return "ip:" + forwardedFor.split(",")[0].trim();
        }
        String remoteAddr = exchange.getRequest().getRemoteAddress() != null
                ? exchange.getRequest().getRemoteAddress().getAddress().getHostAddress()
                : "unknown";
        return "ip:" + remoteAddr;
    }

    /**
     * Returns the applicable rate limit for the given path.
     */
    private int resolveLimit(String path) {
        if (path.startsWith("/api/v1/ai/chat")) {
            return AI_TUTOR_LIMIT;
        }
        return DEFAULT_LIMIT;
    }

    private boolean isPublicPath(String path) {
        return PUBLIC_PATHS.contains(path);
    }

    @Override
    public int getOrder() {
        return 1; // Run after JwtBlacklistFilter (-1) and before RbacFilter (0)
                  // Actually: blacklist (-1) → rate limit (1) → rbac (0)? No: -1, 0, 1
                  // Correct order: JwtBlacklist(-1) → Rbac(0) → RateLimit(1)
                  // RateLimit after RBAC is fine — RBAC enforces roles, rate limit enforces volume
    }
}
