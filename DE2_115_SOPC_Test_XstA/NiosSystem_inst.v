  //Example instantiation for system 'NiosSystem'
  NiosSystem NiosSystem_inst
    (
      .clk_0                          (clk_0),
      .in_port_to_the_sw              (in_port_to_the_sw),
      .out_port_from_the_Led          (out_port_from_the_Led),
      .reset_n                        (reset_n),
      .rxd_to_the_uart_0              (rxd_to_the_uart_0),
      .timeout_pulse_from_the_timer_0 (timeout_pulse_from_the_timer_0),
      .txd_from_the_uart_0            (txd_from_the_uart_0)
    );

