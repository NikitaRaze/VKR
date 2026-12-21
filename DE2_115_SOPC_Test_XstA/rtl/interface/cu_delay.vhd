--Подключение библиотек
library IEEE;
use IEEE.STD_LOGIC_1164.all;
--Описание внешних сигналов контроллера
entity cu_delay is
GENERIC (
CNTDLY : INTEGER := 4 -- <= 65535
);

port(
	reset   : in STD_LOGIC;
	clk, data, rd	: in STD_LOGIC;
	rdy		: out STD_LOGIC
);
end cu_delay;

architecture rtl of cu_delay is

COMPONENT DFFE IS
   PORT (d   : IN STD_LOGIC; 
        clk  : IN STD_LOGIC; 
        clrn : IN STD_LOGIC; 
        prn  : IN STD_LOGIC; 
        --ena  : IN STD_LOGIC; 
        q    : OUT STD_LOGIC ); 
END COMPONENT;
	
	signal ldelay : std_logic_vector (0 to CNTDLY);

begin

-- линия задержки 
ldelay(0) <= data;
my_delay: for i in 0 to CNTDLY-1 generate
   trg: DFFE port map (
		d 	 => ldelay(i),
        clk  => clk,
        clrn => not reset,
		    prn => '1',
        q    => ldelay(i+1));
end generate;


   trg: DFFE port map (
			d 	 => '0',
        clk  => not rd,
        clrn => not reset,
		  prn  => not ldelay(CNTDLY),
        q    => rdy);

end rtl;
