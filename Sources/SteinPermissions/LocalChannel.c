#include "SteinPermissions.h"
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

static int newSocket(struct sockaddr_un *addr, const char *path) {
    memset(addr, 0, sizeof(*addr));
    addr->sun_family = AF_UNIX;
    addr->sun_len = sizeof(*addr);
    if (strlcpy(addr->sun_path, path, sizeof(addr->sun_path)) >= sizeof(addr->sun_path)) return -1;
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd >= 0) fcntl(fd, F_SETFD, FD_CLOEXEC);
    return fd;
}

int stein_listen(const char *path) {
    struct sockaddr_un addr;
    int fd = newSocket(&addr, path);
    if (fd < 0) return -1;
    if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) != 0) { close(fd); return -1; }
    if (chmod(path, 0600) || listen(fd, 1)) { close(fd); unlink(path); return -1; }
    return fd;
}

// Both sides check kernel credentials before sending even the first frame.
static int verified(int fd, pid_t expected) {
    if (fd < 0) return -1;
    pid_t peer = 0;
    socklen_t size = sizeof(peer);
    int yes = 1;
    uid_t uid;
    gid_t gid;
    if (expected <= 1 || getpeereid(fd, &uid, &gid) || uid != geteuid() ||
        getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &peer, &size) || peer != expected ||
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes)) ||
        fcntl(fd, F_SETFD, FD_CLOEXEC) || fcntl(fd, F_SETFL, O_NONBLOCK)) {
        close(fd);
        return -1;
    }
    return fd;
}

int stein_accept(int listener, int32_t pid) {
    struct pollfd p = { listener, POLLIN, 0 };
    if (poll(&p, 1, 10000) <= 0 || fcntl(listener, F_SETFL, O_NONBLOCK)) return -1;
    return verified(accept(listener, NULL, NULL), pid);
}

int stein_connect(const char *path, int32_t pid) {
    struct sockaddr_un addr;
    int fd = newSocket(&addr, path);
    if (fd < 0) return -1;
    if (connect(fd, (struct sockaddr *)&addr, sizeof(addr))) { close(fd); return -1; }
    return verified(fd, pid);
}

bool stein_transfer(int fd, void *buffer, size_t length, bool sending, int timeout) {
    struct pollfd p = { fd, sending ? POLLOUT : POLLIN, 0 };
    uint64_t start = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
    while (length) {
        int elapsed = (int)((clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - start) / 1000000);
        if (elapsed >= timeout) return false;
        int ready = poll(&p, 1, timeout - elapsed);
        if (ready < 0 && errno == EINTR) continue;
        if (ready <= 0) return false;
        ssize_t n = sending ? write(fd, buffer, length) : read(fd, buffer, length);
        if (n < 0 && (errno == EINTR || errno == EAGAIN)) continue;
        if (n <= 0) return false;
        buffer = (char *)buffer + n;
        length -= (size_t)n;
    }
    return true;
}
