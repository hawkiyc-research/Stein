#pragma once

#include <stdbool.h>

#define STEIN_PERMISSION_PROBE "--stein-app-management-preflight"

// The child only reads its own permission. Only the foreground parent can request it.
int stein_permission_child(void);
int stein_read_app_management(void);
bool stein_request_app_management(void);
