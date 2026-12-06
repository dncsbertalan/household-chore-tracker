package hu.dncs.tracker.image;

import lombok.RequiredArgsConstructor;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.net.URI;
import java.nio.file.Files;
import java.time.Duration;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/images")
@RequiredArgsConstructor
class ImageController {
    private final LocalImageStore images;

    record UploadedImage(String url) {}

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    ResponseEntity<UploadedImage> upload(@RequestPart MultipartFile image) throws IOException {
        try (var stream = image.getInputStream()) {
            var url = LocalImageStore.url(images.save(stream));
            return ResponseEntity.created(URI.create(url)).body(new UploadedImage(url));
        }
    }

    @GetMapping("/{id}")
    ResponseEntity<FileSystemResource> get(@PathVariable UUID id) {
        var file = images.file(id);
        if (!Files.isRegularFile(file)) return ResponseEntity.notFound().build();
        return ResponseEntity.ok().contentType(MediaType.IMAGE_JPEG)
                .cacheControl(CacheControl.maxAge(Duration.ofDays(7)).cachePrivate())
                .body(new FileSystemResource(file));
    }
}
