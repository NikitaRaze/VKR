LIBRARY ieee;
USE ieee.std_logic_1164.all;

ENTITY Shift_rg IS
Generic (
n: natural:=32
);
PORT(
	CLK, RST, WR, EN_SHFT, L_SHFT, DL, DR   : in STD_LOGIC;
	Din  : in STD_LOGIC_VECTOR(n-1 DOWNTO 0); -- input data
	QL, QR: out STD_LOGIC;
	Dout : out STD_LOGIC_VECTOR(n-1 DOWNTO 0) -- output data
	);
end Shift_rg;

ARCHITECTURE ARCH_ShiftRG OF Shift_rg IS


SIGNAL rg  :  STD_LOGIC_VECTOR(n-1 DOWNTO 0); 

BEGIN

SRG: PROCESS (clk, rst, Wr, en_shft, L_shft, rg )
BEGIN

IF RST = '1' then
rg<= (others=>'0');
elsif clk = '1' and clk'event then
	if wr = '1' then
	rg <= Din(n-1 downto 0);
	QL <= '0';
	QR <= '0';
	elsif en_shft = '1' then
		if L_SHFT ='1' then
			rg <= rg(n-2 downto 0) & DR;
			QL <= rg(n-1); 
		else
			rg <= DL & rg(n-1 downto 1);
			QR <= rg(0); 
		end if;
	end if;
end if;
Dout <= rg;
end process;
	
End ARCH_ShiftRG;

