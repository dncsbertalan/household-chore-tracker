package hu.dncs.tracker.ai;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;
import tools.jackson.databind.json.JsonMapper;

import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.*;

/**
 * Sends one structured-output request to Gemini and returns the JSON text it produced.
 * Shared by the assistants, so they agree on timeouts, error messages and the thinking-level fallback.
 */
@Component
public class GeminiClient {
    /**
     * @param feature what the feature calls itself in error messages, such as "Chore assistance"
     * @param failureMessage shown when generation fails, such as "Could not generate a chore. Try again."
     */
    public record Request(String feature, String failureMessage, String instructions, String contextJson, byte[] photoJpeg,
                          Map<String, Object> responseSchema, int maxOutputTokens) {}

    private final JsonMapper json;
    private final String key;
    private final String model;
    private final String thinkingLevel;
    /** Shared so connections (HTTP/2, TLS) are reused between requests instead of being set up every time. */
    private final HttpClient client = HttpClient.newBuilder().version(HttpClient.Version.HTTP_2)
            .connectTimeout(Duration.ofSeconds(8)).build();
    /** Set once the model rejected a thinking level, so later requests skip the failing attempt. */
    private volatile boolean thinkingUnsupported;

    public GeminiClient(JsonMapper json, @Value("${GEMINI_API_KEY:}") String key,
                        @Value("${GEMINI_MODEL:gemini-3.5-flash-lite}") String model,
                        @Value("${GEMINI_THINKING_LEVEL:low}") String thinkingLevel) {
        this.json = json;
        this.key = key;
        this.model = model;
        this.thinkingLevel = thinkingLevel;
    }

    /** @return the model's JSON answer as text, never a provider body or error detail */
    public String generate(Request request) {
        if (key.isBlank() || !model.matches("[a-zA-Z0-9.-]+")) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, request.feature() + " is not configured.");
        }
        try {
            var useThinking = !thinkingUnsupported && !thinkingLevel.isBlank();
            var response = send(request, useThinking);
            if (useThinking && response.statusCode() == 400) {
                // Some models reject a thinking level. Remember that and retry without it.
                response.body().close();
                thinkingUnsupported = true;
                response = send(request, false);
            }
            try (var stream = response.body()) {
                var bytes = stream.readNBytes(65537);
                if (response.statusCode() == 404) {
                    throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                            "The configured Gemini model is unavailable. Update GEMINI_MODEL and restart the backend.");
                }
                if (response.statusCode() == 429) {
                    throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                            request.feature() + " quota reached. Try again later.");
                }
                if (response.statusCode() != 200 || bytes.length > 65536) {
                    throw new IllegalStateException();
                }
                return text(bytes);
            }
        } catch (ResponseStatusException e) {
            throw e;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Generation was interrupted.");
        } catch (Exception e) {
            // Never expose provider bodies, credentials, or user context in errors/logs.
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, request.failureMessage());
        }
    }

    private HttpResponse<InputStream> send(Request request, boolean thinking) throws Exception {
        var config = new LinkedHashMap<String, Object>();
        // Suggestions are short structured JSON: a tight limit and little thinking keep latency low.
        config.put("maxOutputTokens", request.maxOutputTokens());
        config.put("candidateCount", 1);
        config.put("responseMimeType", "application/json");
        config.put("responseJsonSchema", request.responseSchema());
        if (thinking) config.put("thinkingConfig", Map.of("thinkingLevel", thinkingLevel));
        var body = Map.of(
                "systemInstruction", Map.of("parts", List.of(Map.of("text", request.instructions()))),
                "contents", List.of(Map.of("role", "user", "parts", parts(request.contextJson(), request.photoJpeg()))),
                "generationConfig", config);
        var http = HttpRequest.newBuilder(URI.create("https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent"))
                .timeout(Duration.ofSeconds(request.photoJpeg() == null ? 45 : 60)).header("x-goog-api-key", key)
                .header("Content-Type", "application/json").POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body))).build();
        return client.send(http, HttpResponse.BodyHandlers.ofInputStream());
    }

    static List<Map<String, Object>> parts(String contextJson, byte[] photoJpeg) {
        var parts = new ArrayList<Map<String, Object>>();
        // The image goes first: models answer image questions best when the image precedes the text.
        if (photoJpeg != null) {
            parts.add(Map.of("inlineData", Map.of("mimeType", "image/jpeg", "data", Base64.getEncoder().encodeToString(photoJpeg))));
        }
        parts.add(Map.of("text", contextJson));
        return parts;
    }

    /** Extracts the answer text from a generateContent response, skipping thought parts. */
    String text(byte[] bytes) {
        var result = json.readTree(bytes);
        if (result.path("promptFeedback").has("blockReason")) throw new IllegalStateException();
        var candidates = result.path("candidates");
        if (!candidates.isArray() || candidates.size() != 1) throw new IllegalStateException();
        var candidate = candidates.get(0);
        if (!"STOP".equals(candidate.path("finishReason").asString())) throw new IllegalStateException();
        var text = new StringBuilder();
        for (var part : candidate.path("content").path("parts")) {
            if (part.path("thought").asBoolean(false)) continue;
            if (!part.path("text").isString()) throw new IllegalStateException();
            text.append(part.path("text").asString());
        }
        if (text.isEmpty()) throw new IllegalStateException();
        return text.toString();
    }
}
