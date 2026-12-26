#pragma once
#include <stdint.h>
#include <stdbool.h>
// Mac'in SMC çipiyle konuşur: yalnızca okur.
bool smc_open(void);
int smc_key_count(void);
bool smc_key_at(int index, char out[5]);
bool smc_read(const char *key, double *out);
