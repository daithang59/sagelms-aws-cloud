package dev.sagelms.content.service;

import dev.sagelms.content.dto.FileUploadResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;
import software.amazon.awssdk.core.ResponseBytes;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectResponse;
import software.amazon.awssdk.services.s3.model.NoSuchKeyException;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.model.ServerSideEncryption;

import java.io.IOException;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;

/**
 * S3 implementation of FileStorageService with server-side KMS encryption.
 * Active when app.storage.provider=s3
 */
@Service
@ConditionalOnProperty(name = "app.storage.provider", havingValue = "s3")
public class S3FileStorageService implements FileStorageService {

    private static final Logger log = LoggerFactory.getLogger(S3FileStorageService.class);
    private static final Set<String> ALLOWED_EXTENSIONS = Set.of("pdf");
    private static final long MAX_FILE_SIZE_BYTES = 25L * 1024L * 1024L;

    private final S3Client s3Client;
    private final String bucketName;
    private final String kmsKeyArn;

    public S3FileStorageService(
            S3Client s3Client,
            @Value("${app.storage.s3.bucket:sagelms-dev-materials}") String bucketName,
            @Value("${app.storage.s3.kms-key-id:}") String kmsKeyArn) {
        this.s3Client = s3Client;
        this.bucketName = bucketName;
        this.kmsKeyArn = kmsKeyArn;
    }

    @Override
    public FileUploadResponse storePdf(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new IllegalArgumentException("File is required.");
        }
        if (file.getSize() > MAX_FILE_SIZE_BYTES) {
            throw new IllegalArgumentException("File size must be 25MB or less.");
        }

        String originalName = StringUtils.cleanPath(file.getOriginalFilename() != null ? file.getOriginalFilename() : "document.pdf");
        String extension = getExtension(originalName);
        if (!ALLOWED_EXTENSIONS.contains(extension)) {
            throw new IllegalArgumentException("Only PDF files are allowed.");
        }

        String contentType = file.getContentType();
        if (contentType != null && !contentType.equalsIgnoreCase("application/pdf")) {
            throw new IllegalArgumentException("Only PDF files are allowed.");
        }

        String storedFileName = UUID.randomUUID() + ".pdf";

        try {
            PutObjectRequest.Builder requestBuilder = PutObjectRequest.builder()
                    .bucket(bucketName)
                    .key("content/" + storedFileName)
                    .contentType("application/pdf");

            // Apply SSE-KMS if KMS key is configured, or use AWS-managed KMS key
            if (StringUtils.hasText(kmsKeyArn)) {
                requestBuilder.serverSideEncryption(ServerSideEncryption.AWS_KMS)
                        .ssekmsKeyId(kmsKeyArn);
            } else {
                requestBuilder.serverSideEncryption(ServerSideEncryption.AWS_KMS);
            }

            s3Client.putObject(requestBuilder.build(), RequestBody.fromInputStream(file.getInputStream(), file.getSize()));
            log.info("Stored file {} to S3 bucket {} with KMS encryption", storedFileName, bucketName);

            return new FileUploadResponse(
                    storedFileName,
                    "application/pdf",
                    file.getSize(),
                    "/content/files/" + storedFileName);
        } catch (IOException ex) {
            throw new IllegalStateException("Could not read uploaded file.", ex);
        } catch (Exception ex) {
            log.error("Failed to upload file {} to S3 bucket {}: {}", storedFileName, bucketName, ex.getMessage(), ex);
            throw new IllegalStateException("Could not upload file to S3.", ex);
        }
    }

    @Override
    public Resource load(String fileName) {
        String cleanName = StringUtils.cleanPath(fileName);
        if (cleanName.contains("..") || !cleanName.toLowerCase(Locale.ROOT).endsWith(".pdf")) {
            throw new FileNotFoundException(fileName);
        }

        try {
            GetObjectRequest getRequest = GetObjectRequest.builder()
                    .bucket(bucketName)
                    .key("content/" + cleanName)
                    .build();

            ResponseBytes<GetObjectResponse> objectBytes = s3Client.getObjectAsBytes(getRequest);
            return new ByteArrayResource(objectBytes.asByteArray()) {
                @Override
                public String getFilename() {
                    return cleanName;
                }
            };
        } catch (NoSuchKeyException ex) {
            throw new FileNotFoundException(fileName);
        } catch (Exception ex) {
            log.error("Failed to load file {} from S3 bucket {}: {}", cleanName, bucketName, ex.getMessage(), ex);
            throw new FileNotFoundException(fileName);
        }
    }

    private String getExtension(String fileName) {
        int index = fileName.lastIndexOf('.');
        if (index < 0 || index == fileName.length() - 1) {
            return "";
        }
        return fileName.substring(index + 1).toLowerCase(Locale.ROOT);
    }
}
