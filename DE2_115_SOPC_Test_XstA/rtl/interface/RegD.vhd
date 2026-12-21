library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity RegD is
    port ( clk, reset, en: in std_logic;
				D_in : in std_logic_vector(7 downto 0);
           Q_out : out std_logic_vector(7 downto 0) 
);
end entity RegD;

architecture rtl of RegD is

--
begin


reg8: process(CLK, reset, D_in) 
begin
   IF reset = '1' THEN
		Q_out<= (others => '0');
	ELSIF CLK = '1' AND CLK'EVENT THEN
		if en = '1' then
			Q_out<=D_in; 
		end if;
	END IF;
	
end process;

end architecture rtl; -- of new_component

