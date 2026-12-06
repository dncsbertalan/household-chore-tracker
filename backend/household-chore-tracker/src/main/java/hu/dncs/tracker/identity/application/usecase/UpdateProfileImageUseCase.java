package hu.dncs.tracker.identity.application.usecase;

import hu.dncs.tracker.identity.application.exception.CurrentUserNotFoundException;
import hu.dncs.tracker.identity.domain.model.User;
import hu.dncs.tracker.identity.infrastructure.persistence.UserRepository;
import hu.dncs.tracker.image.LocalImageStore;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.io.*;
import java.nio.file.Files;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class UpdateProfileImageUseCase {
    private final UserRepository users;
    private final LocalImageStore images;

    @Transactional(rollbackFor = IOException.class)
    public User execute(UUID userId, InputStream input) throws IOException {
        var user = users.lockById(userId).orElseThrow(CurrentUserNotFoundException::new);
        var previous = user.getProfileImageUrl();
        var id = images.save(input);
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int status) {
                try {
                    if (status == STATUS_ROLLED_BACK) Files.deleteIfExists(images.file(id));
                    if (status == STATUS_COMMITTED && previous != null) {
                        var oldId = UUID.fromString(previous.substring(previous.lastIndexOf('/') + 1));
                        Files.deleteIfExists(images.file(oldId));
                    }
                } catch (IOException e) {
                    log.warn("Unable to remove unused profile image", e);
                }
            }
        });
        user.changeProfileImage(LocalImageStore.url(id));
        return user;
    }
}
