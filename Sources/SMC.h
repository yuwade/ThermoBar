#pragma once
#include <stdint.h>

uint32_t smc_open(void);
void smc_close(uint32_t connection);
float smc_read_celsius(uint32_t connection, const char *name);
