// The message format of the AppleSMC driver, which has no public header.

#pragma once

#include <stddef.h>
#include <stdint.h>

typedef struct {
  uint8_t major;
  uint8_t minor;
  uint8_t build;
  uint8_t reserved;
  uint16_t release;
} SMCVersion;

typedef struct {
  uint16_t version;
  uint16_t length;
  uint32_t cpuLimit;
  uint32_t gpuLimit;
  uint32_t memoryLimit;
} SMCPowerLimits;

typedef struct {
  uint32_t dataSize;
  uint32_t dataType;
  uint8_t dataAttributes;
} SMCKeyInfo;

/// The input and output of every call to the driver.
typedef struct {
  uint32_t key;
  SMCVersion version;
  SMCPowerLimits powerLimits;
  SMCKeyInfo keyInfo;
  uint8_t result;
  uint8_t status;
  uint8_t command;
  uint32_t index;
  uint8_t bytes[32];
} SMCMessage;

_Static_assert(offsetof(SMCMessage, keyInfo) == 28, "layout must match the driver");
_Static_assert(offsetof(SMCMessage, command) == 42, "layout must match the driver");
_Static_assert(offsetof(SMCMessage, bytes) == 48, "layout must match the driver");
_Static_assert(sizeof(SMCMessage) == 80, "layout must match the driver");
