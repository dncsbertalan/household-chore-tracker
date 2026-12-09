package hu.dncs.tracker.identity.api.web;

import hu.dncs.tracker.identity.api.web.response.CurrentUserResponse;
import hu.dncs.tracker.identity.application.usecase.GetCurrentUserUseCase;
import hu.dncs.tracker.identity.application.usecase.UpdateProfileImageUseCase;
import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/users")
@RequiredArgsConstructor
class UserController {
    private final GetCurrentUserUseCase getCurrentUser;
    private final UpdateProfileImageUseCase updateProfileImage;

    @PutMapping(value = "/me/profile-image", consumes = "multipart/form-data")
    CurrentUserResponse updateImage(@CurrentUserId UUID userId,
            @RequestPart MultipartFile image)
            throws IOException {
        try (var input = image.getInputStream()) {
            return CurrentUserResponse.from(updateProfileImage.execute(userId, input));
        }
    }

    @DeleteMapping("/me/profile-image")
    CurrentUserResponse removeImage(@CurrentUserId UUID userId) {
        return CurrentUserResponse.from(updateProfileImage.remove(userId));
    }

    @GetMapping("/me")
    ResponseEntity<CurrentUserResponse> me(Authentication authentication) {
        // The resource server validates the JWT subject as a UUID before this adapter runs.
        var user = getCurrentUser.execute(UUID.fromString(authentication.getName()));
        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .body(CurrentUserResponse.from(user));
    }
}
