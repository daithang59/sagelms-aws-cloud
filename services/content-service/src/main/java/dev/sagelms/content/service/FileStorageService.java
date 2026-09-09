package dev.sagelms.content.service;

import dev.sagelms.content.dto.FileUploadResponse;
import org.springframework.core.io.Resource;
import org.springframework.web.multipart.MultipartFile;

/**
 * Storage abstraction for lesson content materials.
 * Supports Local filesystem (dev/test) and Amazon S3 with SSE-KMS (AWS cloud).
 */
public interface FileStorageService {

    /**
     * Store a PDF file into the underlying storage provider.
     *
     * @param file the uploaded multipart PDF
     * @return FileUploadResponse metadata
     */
    FileUploadResponse storePdf(MultipartFile file);

    /**
     * Load a PDF file from storage as a Spring Resource.
     *
     * @param fileName file key or name
     * @return Resource representing the file stream
     */
    Resource load(String fileName);

    /**
     * Exception thrown when the requested file does not exist in storage.
     */
    class FileNotFoundException extends RuntimeException {
        public FileNotFoundException(String fileName) {
            super("File not found: " + fileName);
        }
    }
}
