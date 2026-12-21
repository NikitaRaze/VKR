#include "system.h"
#include "io.h"
#include "altera_avalon_pio_regs.h"
#include "altera_avalon_jtag_uart_regs.h"
#include "dct_image.h"

/* Avalon-MM register indices in 32-bit words. */
enum {
    DCT_VERSION, DCT_RESET, DCT_START, DCT_STATUS, DCT_ERROR,
    DCT_BLOCK_COUNT, DCT_MEM_IN_DATA, DCT_MEM_ADDR, DCT_MEM_CMD, DCT_MEM_OUT_DATA
};
enum { READY = 1, BUSY = 2, DONE = 4, MEM_RD_VALID = 8 };
enum { WRITE_PIXEL = 1, READ_COEFFICIENT = 2, START_MEMORY = 3 };

/* Retain signed results and diagnostics for the Nios II debugger. */
volatile alt_16 coefficients[256];
volatile alt_u32 mismatches, error_flags, last_status;

static void dct_write(unsigned index, alt_u32 data)
{
    IOWR(DCT_SOPC_0_BASE, index, data);
}

static alt_u32 dct_read(unsigned index)
{
    return IORD(DCT_SOPC_0_BASE, index);
}

static int wait_status(unsigned expected)
{
    unsigned timeout = 10000;
    do {
        last_status = dct_read(DCT_STATUS);
        if (last_status == expected)
            return 1;
    } while (--timeout);
    return 0;
}

static unsigned test_image(void)
{
    unsigned i;
    if (dct_read(DCT_VERSION) != 0x00010000)
        return 1;
    dct_write(DCT_RESET, 1);
    if (!wait_status(READY))
        return 2;

    for (i = 0; i < 256; ++i) {
        dct_write(DCT_MEM_ADDR, i);
        dct_write(DCT_MEM_IN_DATA, (alt_u32)pixels[i] & 0x1ffu);
        dct_write(DCT_MEM_CMD, WRITE_PIXEL);
    }
    dct_write(DCT_BLOCK_COUNT, 4);
    dct_write(DCT_START, START_MEMORY);
    if (!wait_status(READY | DONE))
        return 3;

    for (i = 0; i < 256; ++i) {
        int value;
        dct_write(DCT_MEM_ADDR, i);
        dct_write(DCT_MEM_CMD, READ_COEFFICIENT);
        if (!wait_status(READY | DONE | MEM_RD_VALID))
            return 4;
        value = dct_read(DCT_MEM_OUT_DATA) & 0x7ff;
        if (value & 0x400)
            value -= 0x800;
        coefficients[i] = value;
        if (value != expected_coefficients[i])
            ++mismatches;
    }
    return mismatches ? 5 : 0;
}

/* A disconnected terminal must not block the hardware test. */
static void report(const char *text)
{
    while (*text) {
        if (!(IORD_ALTERA_AVALON_JTAG_UART_CONTROL(JTAG_UART_0_BASE) &
              ALTERA_AVALON_JTAG_UART_CONTROL_WSPACE_MSK))
            break;
        IOWR_ALTERA_AVALON_JTAG_UART_DATA(JTAG_UART_0_BASE, *text++);
    }
}

int main(void) __attribute__((weak, alias("alt_main")));
int alt_main(void)
{
    unsigned result;
    IOWR_ALTERA_AVALON_PIO_DATA(LED_BASE, 0x40);
    mismatches = 0;
    result = test_image();
    error_flags = dct_read(DCT_ERROR);
    if (!result && error_flags)
        result = 6;

    IOWR_ALTERA_AVALON_PIO_DATA(LED_BASE, result ? (0x80 | result) : 1);
    report(result ? "FAIL: DCT, see LEDG and debugger\n" :
                    "PASS: DCT 16x16, 4 blocks, 256/256 coefficients\n");
    return 0; /* The BSP startup code waits here until the next reset. */
}

