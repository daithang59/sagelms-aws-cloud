package dev.sagelms.gateway.filters;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilterChain;
import org.springframework.cloud.gateway.filter.GlobalFilter;
import org.springframework.core.Ordered;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

import javax.crypto.SecretKey;

/**
 * Global Gateway filter that checks JWT blacklist in Redis before forwarding requests.
 *
 * <p>Runs at order -1, before {@link RbacFilter} (order 0). This ensures
 * logged-out tokens are rejected immediately even if they haven't expired yet.</p>
 *
 * <p>Flow:
 * <ol>
 *   <li>Extract JWT from Authorization header</li>
 *   <li>Parse jti claim (does NOT re-verify signature — already done by Spring Security)</li>
 *   <li>Check Redis key {@code blacklist:<jti>}</li>
 *   <li>If present → 401 Unauthorized; if absent → continue chain</li>
 * </ol>
 * </p>
 */
@Component
public class JwtBlacklistFilter implements GlobalFilter, Ordered {

    private static final String BLACKLIST_PREFIX = "blacklist:";
    private static final String BEARER_PREFIX = "Bearer ";

    private final ReactiveStringRedisTemplate redisTemplate;
    private final SecretKey secretKey;

    public JwtBlacklistFilter(
            ReactiveStringRedisTemplate redisTemplate,
            @Value("${app.jwt.secret:default-dev-secret-change-in-production}") String jwtSecret) {
        this.redisTemplate = redisTemplate;
        this.secretKey = Keys.hmacShaKeyFor(jwtSecret.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    @Override
    public Mono<Void> filter(ServerWebExchange exchange, GatewayFilterChain chain) {
        String authHeader = exchange.getRequest().getHeaders().getFirst("Authorization");

        // Skip if no Authorization header (public routes, handled by SecurityConfig)
        if (authHeader == null || !authHeader.startsWith(BEARER_PREFIX)) {
            return chain.filter(exchange);
        }

        String token = authHeader.substring(BEARER_PREFIX.length());
        String jti = extractJti(token);

        // Skip check if jti can't be extracted (malformed token — Spring Security will reject it)
        if (jti == null) {
            return chain.filter(exchange);
        }

        return redisTemplate.hasKey(BLACKLIST_PREFIX + jti)
                .flatMap(isBlacklisted -> {
                    if (Boolean.TRUE.equals(isBlacklisted)) {
                        exchange.getResponse().setStatusCode(HttpStatus.UNAUTHORIZED);
                        return exchange.getResponse().setComplete();
                    }
                    return chain.filter(exchange);
                });
    }

    /**
     * Extracts the jti claim from a JWT without full validation.
     * Returns null if parsing fails (malformed/unsigned).
     */
    private String extractJti(String token) {
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(secretKey)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            return claims.getId();
        } catch (JwtException | IllegalArgumentException e) {
            return null;
        }
    }

    @Override
    public int getOrder() {
        return -1; // Run before RbacFilter (order 0)
    }
}
