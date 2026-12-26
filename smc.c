// Yalnızca okur.
#include "smc.h"
#include <IOKit/IOKitLib.h>
#include <string.h>

typedef struct { uint8_t major, minor, build, reserved; uint16_t release; } Vers;
typedef struct { uint16_t version, length; uint32_t cpu, gpu, mem; } PLimit;
typedef struct { uint32_t size, type; uint8_t attr; } Info;
typedef struct {
    uint32_t key; Vers vers; PLimit limit; Info info;
    uint8_t result, status, cmd; uint32_t data32; uint8_t bytes[32];
} Msg;
_Static_assert(sizeof(Msg) == 80, "SMC mesaj boyutu 80 olmali");
enum { READ = 5, KEY_AT = 8, INFO = 9 };

static io_connect_t conn;

bool smc_open(void) {
    if (conn) return true;
    io_service_t s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!s) return false;
    kern_return_t r = IOServiceOpen(s, mach_task_self(), 0, &conn);
    IOObjectRelease(s);
    return r == KERN_SUCCESS;
}

static int call(Msg *in, Msg *out) {
    size_t n = sizeof(Msg);
    memset(out, 0, n);
    kern_return_t r = IOConnectCallStructMethod(conn, 2, in, sizeof(Msg), out, &n);
    return r != KERN_SUCCESS ? (int)r : out->result;
}

static uint32_t code(const char *k) {
    return (uint32_t)(uint8_t)k[0] << 24 | (uint32_t)(uint8_t)k[1] << 16 | (uint32_t)(uint8_t)k[2] << 8 | (uint8_t)k[3];
}

static int info(uint32_t key, Info *i) {
    Msg in = { .key = key, .cmd = INFO }, out;
    int r = call(&in, &out);
    *i = out.info;
    return r;
}

static bool raw(uint32_t key, Info *i, uint8_t b[32]) {
    if (info(key, i) || i->size > 32) return false;
    Msg in = { .key = key, .cmd = READ, .info.size = i->size }, out;
    if (call(&in, &out)) return false;
    memcpy(b, out.bytes, 32);
    return true;
}

int smc_key_count(void) {
    Info i; uint8_t b[32];
    if (!raw(code("#KEY"), &i, b)) return 0;
    return b[0] << 24 | b[1] << 16 | b[2] << 8 | b[3];
}

bool smc_key_at(int index, char o[5]) {
    Msg in = { .cmd = KEY_AT, .data32 = (uint32_t)index }, out;
    if (call(&in, &out)) return false;
    for (int j = 0; j < 4; j++) o[j] = (char)(out.key >> (24 - 8 * j));
    o[4] = 0;
    return true;
}

bool smc_read(const char *key, double *o) {
    Info i; uint8_t b[32];
    if (!raw(code(key), &i, b)) return false;
    if (i.type == code("flt ") && i.size == 4) { float f; memcpy(&f, b, 4); *o = f; return true; }
    if (i.type == code("ui8 ") && i.size == 1) { *o = b[0]; return true; }
    return false;
}
