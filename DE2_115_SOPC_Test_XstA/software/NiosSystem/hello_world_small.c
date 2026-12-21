/* 
 * "Small Hello World" example. 
 * 
 * This example prints 'Hello from Nios II' to the STDOUT stream. It runs on
 * the Nios II 'standard', 'full_featured', 'fast', and 'low_cost' example 
 * designs. It requires a STDOUT  device in your system's hardware. 
 *
 * The purpose of this example is to demonstrate the smallest possible Hello 
 * World application, using the Nios II HAL library.  The memory footprint
 * of this hosted application is ~332 bytes by default using the standard 
 * reference design.  For a more fully featured Hello World application
 * example, see the example titled "Hello World".
 *
 * The memory footprint of this example has been reduced by making the
 * following changes to the normal "Hello World" example.
 * Check in the Nios II Software Developers Manual for a more complete 
 * description.
 * 
 * In the SW Application project (small_hello_world):
 *
 *  - In the C/C++ Build page
 * 
 *    - Set the Optimization Level to -Os
 * 
 * In System Library project (small_hello_world_syslib):
 *  - In the C/C++ Build page
 * 
 *    - Set the Optimization Level to -Os
 * 
 *    - Define the preprocessor option ALT_NO_INSTRUCTION_EMULATION 
 *      This removes software exception handling, which means that you cannot 
 *      run code compiled for Nios II cpu with a hardware multiplier on a core 
 *      without a the multiply unit. Check the Nios II Software Developers 
 *      Manual for more details.
 *
 *  - In the System Library page:
 *    - Set Periodic system timer and Timestamp timer to none
 *      This prevents the automatic inclusion of the timer driver.
 *
 *    - Set Max file descriptors to 4
 *      This reduces the size of the file handle pool.
 *
 *    - Check Main function does not exit
 *    - Uncheck Clean exit (flush buffers)
 *      This removes the unneeded call to exit when main returns, since it
 *      won't.
 *
 *    - Check Don't use C++
 *      This builds without the C++ support code.
 *
 *    - Check Small C library
 *      This uses a reduced functionality C library, which lacks  
 *      support for buffering, file IO, floating point and getch(), etc. 
 *      Check the Nios II Software Developers Manual for a complete list.
 *
 *    - Check Reduced device drivers
 *      This uses reduced functionality drivers if they're available. For the
 *      standard design this means you get polled UART and JTAG UART drivers,
 *      no support for the LCD driver and you lose the ability to program 
 *      CFI compliant flash devices.
 *
 *    - Check Access device drivers directly
 *      This bypasses the device file system to access device drivers directly.
 *      This eliminates the space required for the device file system services.
 *      It also provides a HAL version of libc services that access the drivers
 *      directly, further reducing space. Only a limited number of libc
 *      functions are available in this configuration.
 *
 *    - Use ALT versions of stdio routines:
 *
 *           Function                  Description
 *        ===============  =====================================
 *        alt_printf       Only supports %s, %x, and %c ( < 1 Kbyte)
 *        alt_putstr       Smaller overhead than puts with direct drivers
 *                         Note this function doesn't add a newline.
 *        alt_putchar      Smaller overhead than putchar with direct drivers
 *        alt_getchar      Smaller overhead than getchar with direct drivers
 *
 */

//#include "sys/alt_stdio.h"
#include "alt_types.h"
#include "altera_avalon_pio_regs.h"
#include "altera_avalon_uart.h"
#include "altera_avalon_uart_regs.h"
#include "altera_avalon_timer.h"
#include "altera_avalon_timer_regs.h"
#include "sys/alt_irq.h"
#include "system.h"
//uint32 *timer_ptr = (uint32 *)TIMER_0_BASE;


static void handel_timer_0_interrupts()//void* context)
{// обработчик прерывания от таймера
alt_u8 control = 0x0;
//volatile int* timer_0_ptr = (volatile int*) context;
//volatile int  timer_0_capture;
// выполнить тело обработчика
	 control = (alt_u8) IORD_ALTERA_AVALON_PIO_DATA(LED_BASE);
	control = (control^1);
    IOWR_ALTERA_AVALON_PIO_DATA(LED_BASE, control);
// обратиться к регистру запросов и очистить (отменить) запрос
IOWR_ALTERA_AVALON_TIMER_STATUS(TIMER_0_BASE,0);
//alt_ic_irq_disable(TIMER_0_IRQ_INTERRUPT_CONTROLLER_ID, TIMER_0_IRQ);
//alt_ic_irq_enable(TIMER_0_IRQ_INTERRUPT_CONTROLLER_ID, TIMER_0_IRQ);
}




int main (void) __attribute__ ((weak, alias ("alt_main")));
int alt_main (void)
{
#define OPERANDA 0
#define RESULTF 0
#define OPERANDB 1

  alt_u8 control = 0x0;
  int j;
  volatile alt_u32 my_b[5], my_a[5], my_z[5];

  alt_u8 led0 = 0x60;
  alt_u8 led = 0x2;
  volatile alt_u8 rxdata = 0;
  volatile alt_u8 txrdy = 0;
 // volatile alt_u32 timedata32 = 0;
  volatile alt_u16 timedata16 = 0;
 // void* timer_0_capture_ptr = (void*) &timer_0_capture;
  // init timer (START/STOP enabled, baund delitel nofixed)
  // по умолчанию: таймер - 1 lck - 1 мкс
  // выдача на выход импульсной последовательности
  // коэф. периода = 1000 т.е. импульсы длительностью 1 мкс с периодом в 1мс
  timedata16 = 0;
  IOWR(TIMER_0_BASE, ALTERA_AVALON_TIMER_PERIODH_REG, timedata16);
  timedata16 = 1000;
  IOWR(TIMER_0_BASE, ALTERA_AVALON_TIMER_PERIODL_REG, timedata16);

  // зарегистрировать обработчик
  alt_ic_isr_register(TIMER_0_IRQ_INTERRUPT_CONTROLLER_ID,
		  1,//TIMER_0_IRQ,
		  handel_timer_0_interrupts,
		  TIMER_0_BASE,// timer_ptr,
		  0);

// запустить таймер и разрешить прерывания в блоке таймера
 timedata16 =  IORD(TIMER_0_BASE, ALTERA_AVALON_TIMER_CONTROL_REG);
 timedata16 |= (1<<ALTERA_AVALON_TIMER_CONTROL_START_OFST )
		 +(1<<ALTERA_AVALON_TIMER_CONTROL_CONT_OFST)
		 +(1<<ALTERA_AVALON_TIMER_CONTROL_ITO_OFST);
 IOWR(TIMER_0_BASE, ALTERA_AVALON_TIMER_CONTROL_REG, timedata16);

 // разрешить прерывания от таймера в IIC
 alt_ic_irq_enable(TIMER_0_IRQ_INTERRUPT_CONTROLLER_ID,1);// TIMER_0_IRQ);
 alt_irq_cpu_enable_interrupts();

  //   alt_u8 status = 0;
  rxdata = IORD_ALTERA_AVALON_UART_RXDATA(UART_0_BASE);
  rxdata = IORD_ALTERA_AVALON_UART_STATUS(UART_0_BASE);
  rxdata = IORD_ALTERA_AVALON_UART_CONTROL(UART_0_BASE);
   //j = 0;

  rxdata = 0x75;

  my_a[0] = 0x3F800000;
  my_a[1] = 0x40000000;
  my_a[2] = 0x40000000;
  my_a[3] = 0x3FC00000;
  my_a[4] = 0x40133333;

   my_b[0] = 0x3E7CED91;
   my_b[1] = 0x40000000;
   my_b[2] = 0x3DFBE76D;
   my_b[3] = 0x41C48937;
   my_b[4] = 0x4173EB85;

j = 0;
  while (1)
  {

//    IOWR_ALTERA_AVALON_PIO_DATA(RG_DATA_BASE, (alt_u32) my_data[j]);
//    IOWR_ALTERA_AVALON_PIO_DATA(RG_A_BASE, (alt_u32) my_a[j]);
 //   control2 = IORD_ALTERA_AVALON_PIO_DATA(AddrINPORTA);
 //   IOWR_ALTERA_AVALON_PIO_DATA(RG_CTRL_BASE, (alt_u8) (0x80 | 0x0));
 //   IOWR_ALTERA_AVALON_PIO_DATA(RG_CTRL_BASE, (alt_u8) (0x1));

         //
 //   op_a = led;
	  IOWR(INTO_EXTFUNC_0_BASE, OPERANDA, (alt_u32) my_a[j]);
	  IOWR(INTO_EXTFUNC_0_BASE, OPERANDB, (alt_u32) my_b[j]);
	led0 = ((alt_u8) IORD_ALTERA_AVALON_PIO_DATA(LED_BASE)&0x1)|led;
    IOWR_ALTERA_AVALON_PIO_DATA(LED_BASE, led0);
    if (control&0x1){
        rxdata = 0x75;
      if (led ==0x80) led = 0x02;
      led<<=1;
    }
    if ((~control)&0x1){
        rxdata = 0x82;
    	if (led ==0x02) led = 0x80;
      led>>=1;
    }
    txrdy = 0;
/*
    while (txrdy == 0){
       	txrdy = (IORD_ALTERA_AVALON_UART_STATUS(UART_0_BASE) & (1<<ALTERA_AVALON_UART_STATUS_TRDY_OFST));
       	if (txrdy != 0) IOWR_ALTERA_AVALON_UART_TXDATA(UART_0_BASE, (alt_u8)rxdata);
    }
*/

     control = (alt_u8) IORD_ALTERA_AVALON_PIO_DATA(SW_BASE);
while ((control&0x2)==0)
{
	control = (alt_u8) IORD_ALTERA_AVALON_PIO_DATA(SW_BASE);
	}
     my_z[j] = IORD(INTO_EXTFUNC_0_BASE, RESULTF);

     j++;
     j = j % 5;
     }
  return 0;
}

