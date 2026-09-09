package dev.sagelms.content.service;

import dev.sagelms.content.dto.FileUploadResponse;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.core.io.Resource;
import org.springframework.mock.web.MockMultipartFile;
import software.amazon.awssdk.core.ResponseBytes;
import software.amazon.awssdk.core.sync.RequestBody;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.model.GetObjectRequest;
import software.amazon.awssdk.services.s3.model.GetObjectResponse;
import software.amazon.awssdk.services.s3.model.NoSuchKeyException;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.model.PutObjectResponse;
import software.amazon.awssdk.services.s3.model.ServerSideEncryption;

import java.nio.charset.StandardCharsets;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class S3FileStorageServiceTest {

    @Mock
    private S3Client s3Client;

    private S3FileStorageService storageService;

    private static final String BUCKET = "test-bucket";
    private static final String KMS_KEY_ARN = "arn:aws:kms:ap-southeast-1:123456789012:key/test-key";

    @BeforeEach
    void setUp() {
        storageService = new S3FileStorageService(s3Client, BUCKET, KMS_KEY_ARN);
    }

    @Test
    void storePdf_withValidPdf_uploadsToS3WithKmsEncryption() {
        byte[] content = "%PDF-1.4 test content".getBytes(StandardCharsets.UTF_8);
        MockMultipartFile file = new MockMultipartFile(
                "file", "lecture1.pdf", "application/pdf", content);

        when(s3Client.putObject(any(PutObjectRequest.class), any(RequestBody.class)))
                .thenReturn(PutObjectResponse.builder().build());

        FileUploadResponse response = storageService.storePdf(file);

        assertThat(response).isNotNull();
        assertThat(response.fileName()).endsWith(".pdf");
        assertThat(response.contentType()).isEqualTo("application/pdf");
        assertThat(response.size()).isEqualTo(content.length);

        ArgumentCaptor<PutObjectRequest> requestCaptor = ArgumentCaptor.forClass(PutObjectRequest.class);
        verify(s3Client).putObject(requestCaptor.capture(), any(RequestBody.class));

        PutObjectRequest capturedRequest = requestCaptor.getValue();
        assertThat(capturedRequest.bucket()).isEqualTo(BUCKET);
        assertThat(capturedRequest.key()).startsWith("content/");
        assertThat(capturedRequest.contentType()).isEqualTo("application/pdf");
        assertThat(capturedRequest.serverSideEncryption()).isEqualTo(ServerSideEncryption.AWS_KMS);
        assertThat(capturedRequest.ssekmsKeyId()).isEqualTo(KMS_KEY_ARN);
    }

    @Test
    void storePdf_withNonPdfExtension_throwsIllegalArgumentException() {
        MockMultipartFile file = new MockMultipartFile(
                "file", "malicious.exe", "application/octet-stream", "evil".getBytes());

        assertThatThrownBy(() -> storageService.storePdf(file))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Only PDF files are allowed");
    }

    @Test
    void storePdf_withEmptyFile_throwsIllegalArgumentException() {
        MockMultipartFile file = new MockMultipartFile(
                "file", "empty.pdf", "application/pdf", new byte[0]);

        assertThatThrownBy(() -> storageService.storePdf(file))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("File is required");
    }

    @Test
    void load_withExistingFile_returnsResource() {
        byte[] expectedBytes = "%PDF-1.4 test".getBytes(StandardCharsets.UTF_8);
        GetObjectResponse getResponse = GetObjectResponse.builder()
                .contentType("application/pdf")
                .build();
        ResponseBytes<GetObjectResponse> responseBytes = ResponseBytes.fromByteArray(getResponse, expectedBytes);

        when(s3Client.getObjectAsBytes(any(GetObjectRequest.class))).thenReturn(responseBytes);

        Resource resource = storageService.load("document.pdf");

        assertThat(resource).isNotNull();
        assertThat(resource.getFilename()).isEqualTo("document.pdf");

        ArgumentCaptor<GetObjectRequest> captor = ArgumentCaptor.forClass(GetObjectRequest.class);
        verify(s3Client).getObjectAsBytes(captor.capture());
        assertThat(captor.getValue().bucket()).isEqualTo(BUCKET);
        assertThat(captor.getValue().key()).isEqualTo("content/document.pdf");
    }

    @Test
    void load_withNoSuchKey_throwsFileNotFoundException() {
        when(s3Client.getObjectAsBytes(any(GetObjectRequest.class)))
                .thenThrow(NoSuchKeyException.builder().message("Key not found").build());

        assertThatThrownBy(() -> storageService.load("missing.pdf"))
                .isInstanceOf(FileStorageService.FileNotFoundException.class)
                .hasMessageContaining("missing.pdf");
    }

    @Test
    void load_withPathTraversal_throwsFileNotFoundException() {
        assertThatThrownBy(() -> storageService.load("../secret.pdf"))
                .isInstanceOf(FileStorageService.FileNotFoundException.class);
    }
}
