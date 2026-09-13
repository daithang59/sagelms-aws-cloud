package dev.sagelms.auth.service;

import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;

/**
 * Manages JWT access token revocation via Redis.
 *
 * <p>When a user logs out, the token's JTI (JWT ID) is stored in Redis with a TTL
 * equal to the token's remaining validity. The API Gateway checks this blacklist
 * before forwarding requests to backend services.</p>
 *
 * <p>Key format: {@code blacklist:<jti>}</p>
 */
@Service
public class TokenBlacklistService {

    private static final String BLACKLIST_PREFIX = "blacklist:";

    private final StringRedisTemplate redisTemplate;

    public TokenBlacklistService(StringRedisTemplate redisTemplate) {
        this.redisTemplate = redisTemplate;
    }

    /**
     * Adds a JWT to the blacklist with an automatic TTL.
     *
     * @param jti        The JWT ID claim from the token
     * @param ttlSeconds Remaining validity in seconds (Redis auto-expires the key)
     */
    public void blacklist(String jti, long ttlSeconds) {
        if (ttlSeconds <= 0) {
            // Token already expired — no need to blacklist
            return;
        }
        redisTemplate.opsForValue().set(
                BLACKLIST_PREFIX + jti,
                "1",
                Duration.ofSeconds(ttlSeconds)
        );
    }

    /**
     * Checks whether a JWT is blacklisted.
     *
     * @param jti The JWT ID claim to check
     * @return true if the token has been revoked
     */
    public boolean isBlacklisted(String jti) {
        return Boolean.TRUE.equals(redisTemplate.hasKey(BLACKLIST_PREFIX + jti));
    }
}
