package dev.sagelms.content.config;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;

@Configuration
@ConditionalOnProperty(name = "app.storage.provider", havingValue = "s3")
public class S3Config {

    private static final Logger log = LoggerFactory.getLogger(S3Config.class);

    @Value("${app.storage.s3.region:ap-southeast-1}")
    private String region;

    @Bean(destroyMethod = "close")
    public S3Client s3Client() {
        log.info("Initializing S3Client for region: {}", region);
        return S3Client.builder()
                .region(Region.of(region))
                .build();
    }
}
