package hu.dncs.tracker.identity.application.usecase;

import hu.dncs.tracker.identity.application.exception.CurrentUserNotFoundException;
import hu.dncs.tracker.identity.domain.model.User;
import hu.dncs.tracker.identity.infrastructure.persistence.UserRepository;
import hu.dncs.tracker.image.LocalImageStore;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.*;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class UpdateProfileImageUseCase {
    private final UserRepository users;
    private final LocalImageStore images;

    @Transactional(rollbackFor = IOException.class)
    public User execute(UUID userId, InputStream input) throws IOException {
        var user = users.lockById(userId).orElseThrow(CurrentUserNotFoundException::new);
        var id = images.save(input);
        images.replaceOnCommit(id, user.getProfileImageUrl());
        user.changeProfileImage(LocalImageStore.url(id));
        return user;
    }

    /** Goes back to the initials avatar; the old picture is deleted once that is saved. */
    @Transactional
    public User remove(UUID userId) {
        var user = users.lockById(userId).orElseThrow(CurrentUserNotFoundException::new);
        images.replaceOnCommit(null, user.getProfileImageUrl());
        user.changeProfileImage(null);
        return user;
    }
}
