#pragma once

#include <sys/types.h>

/// Returns the app that macOS holds responsible for a process, such as the app an XPC service was
/// started for. Returns the process itself if it's responsible for itself.
///
/// Part of libSystem, but missing from the public headers.
pid_t responsibility_get_pid_responsible_for_pid(pid_t pid);
