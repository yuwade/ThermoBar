#include "SMC.h"
#include <IOKit/IOKitLib.h>
#include <math.h>
#include <string.h>

// AppleSMC's user client expects a fixed layout, including the unused fields.
typedef struct {
    uint32_t key;
    uint8_t versionAndLimits[24];
    struct {
        uint32_t size;
        uint32_t type;
        uint8_t flags;
    } info;
    uint8_t result;
    uint8_t status;
    uint8_t command;
    uint32_t index;
    uint8_t bytes[32];
} SMCMessage;

_Static_assert(sizeof(SMCMessage) == 80, "Unexpected AppleSMC message layout");
_Static_assert(offsetof(SMCMessage, bytes) == 48, "Unexpected AppleSMC data offset");

uint32_t smc_open(void) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault,
                                                        IOServiceMatching("AppleSMC"));
    if (!service) return 0;
    io_connect_t connection = 0;
    kern_return_t status = IOServiceOpen(service, mach_task_self(), 0, &connection);
    IOObjectRelease(service);
    return status == KERN_SUCCESS ? connection : 0;
}

void smc_close(uint32_t connection) {
    if (connection) IOServiceClose(connection);
}

static bool query(io_connect_t connection, SMCMessage *input, SMCMessage *output) {
    size_t size = sizeof(*output);
    kern_return_t status = IOConnectCallStructMethod(connection, 2, input, sizeof(*input),
                                                    output, &size);
    return status == KERN_SUCCESS && size == sizeof(*output) && output->result == 0;
}

float smc_read_celsius(uint32_t connection, const char *name) {
    if (!connection || strlen(name) != 4 || name[0] != 'T') return NAN;
    SMCMessage request = {0}, reply = {0};
    for (int i = 0; i < 4; ++i) request.key = (request.key << 8) | (uint8_t)name[i];

    request.command = 9; // Read key metadata.
    if (!query(connection, &request, &reply) || reply.info.size != sizeof(float)
        || reply.info.type != 0x666c7420) return NAN; // "flt "
    request.info.size = reply.info.size;
    request.command = 5; // Read bytes.
    if (!query(connection, &request, &reply)) return NAN;
    float value;
    memcpy(&value, reply.bytes, sizeof(value));
    return value;
}
