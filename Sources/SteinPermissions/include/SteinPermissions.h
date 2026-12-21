#pragma once

#include <stdbool.h>

#define STEIN_PERMISSION_PROBE "--stein-app-management-preflight"

// The child only reads its own permission. Only the foreground parent can request it.
int stein_permission_child(void);
int stein_read_app_management(void);
bool stein_request_app_management(void);

#include <stdint.h>
#include <stddef.h>
int stein_listen(const char *path);
int stein_accept(int listener, int32_t pid);
int stein_connect(const char *path, int32_t pid);
bool stein_transfer(int fd, void *buffer, size_t length, bool sending, int timeout);
