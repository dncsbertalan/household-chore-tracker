package hu.dncs.tracker.image;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.ImageIO;
import javax.imageio.stream.MemoryCacheImageInputStream;
import java.awt.Color;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.*;
import java.util.Set;
import java.util.UUID;

@Service
public class LocalImageStore {
    private final Path directory;

    public LocalImageStore(@Value("${images.directory}") Path directory) {
        this.directory = directory.toAbsolutePath().normalize();
    }

    public static String url(UUID id) {
        return "/api/v1/images/" + id;
    }

    public Path file(UUID id) {
        return directory.resolve(id + ".jpg");
    }

    public UUID save(InputStream source) throws IOException {
        var image = decode(source);
        Files.createDirectories(directory);
        var temporary = Files.createTempFile(directory, ".upload-", ".tmp");
        try {
            if (!ImageIO.write(image, "jpeg", temporary.toFile())) throw new IOException("JPEG encoder unavailable");
            var id = UUID.randomUUID();
            Files.move(temporary, file(id), StandardCopyOption.ATOMIC_MOVE);
            return id;
        } finally {
            Files.deleteIfExists(temporary);
        }
    }

    /**
     * Decodes a JPEG or PNG and re-encodes it as a JPEG whose longer side is at most about {@code maxSide} pixels.
     * Re-encoding drops metadata such as location, and the smaller image is cheaper to process.
     */
    public byte[] toJpeg(InputStream source, int maxSide) throws IOException {
        var image = decode(source, maxSide);
        var output = new java.io.ByteArrayOutputStream();
        if (!ImageIO.write(image, "jpeg", output)) throw new IOException("JPEG encoder unavailable");
        return output.toByteArray();
    }

    private BufferedImage decode(InputStream source) {
        return decode(source, 2048);
    }

    private BufferedImage decode(InputStream source, int maxSide) {
        try (var input = new MemoryCacheImageInputStream(source)) {
            var readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) throw invalidImage();
            var reader = readers.next();
            try {
                reader.setInput(input);
                if (!Set.of("JPEG", "PNG").contains(reader.getFormatName().toUpperCase(java.util.Locale.ROOT))) throw invalidImage();
                int width = reader.getWidth(0);
                int height = reader.getHeight(0);
                if ((long) width * height > 50_000_000L) throw invalidImage();
                var options = reader.getDefaultReadParam();
                int sample = Math.max(1, (Math.max(width, height) + maxSide - 1) / maxSide);
                options.setSourceSubsampling(sample, sample, 0, 0);
                var decoded = reader.read(0, options);
                var rgb = new BufferedImage(decoded.getWidth(), decoded.getHeight(), BufferedImage.TYPE_INT_RGB);
                var graphics = rgb.createGraphics();
                try {
                    graphics.drawImage(decoded, 0, 0, Color.WHITE, null);
                } finally {
                    graphics.dispose();
                }
                return rgb;
            } finally {
                reader.dispose();
            }
        } catch (IOException | IllegalArgumentException e) {
            throw invalidImage();
        }
    }

    private static ResponseStatusException invalidImage() {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, "Expected a readable JPEG or PNG of at most 50 megapixels.");
    }
}
