-- into_extfunc_0.vhd

-- This file was auto-generated as part of a SOPC Builder generate operation.
-- If you edit it your changes will probably be lost.

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity into_extfunc_0 is
	port (
		clk           : in  std_logic                     := '0';             --          clock.clk
		reset         : in  std_logic                     := '0';             --          reset.reset
		Address       : in  std_logic_vector(1 downto 0)  := (others => '0'); -- avalon_slave_0.address
		nBE           : in  std_logic_vector(3 downto 0)  := (others => '0'); --               .byteenable
		RD            : in  std_logic                     := '0';             --               .read
		WR            : in  std_logic                     := '0';             --               .write
		writedata     : in  std_logic_vector(31 downto 0) := (others => '0'); --               .writedata
		readdata      : out std_logic_vector(31 downto 0);                    --               .readdata
		readdatavalid : out std_logic;                                        --               .readdatavalid
		waitrequest   : out std_logic;                                        --               .waitrequest
		chipselect    : in  std_logic                     := '0';             --               .chipselect
		ex_nwait      : in  std_logic                     := '0';             --    conduit_end.export
		ex_writedataA : out std_logic_vector(31 downto 0);                    --               .export
		ex_writedataB : out std_logic_vector(31 downto 0);                    --               .export
		ex_clk        : out std_logic;                                        --               .export
		ex_wrstrobe   : out std_logic;                                        --               .export
		ex_rdstrobe   : out std_logic;                                        --               .export
		ex_readdata   : in  std_logic_vector(31 downto 0) := (others => '0'); --               .export
		ex_reset      : out std_logic;                                        --               .export
		ex_rdy        : in  std_logic                     := '0'              --               .export
	);
end entity into_extfunc_0;

architecture rtl of into_extfunc_0 is
	component into_extfunc is
		port (
			clk           : in  std_logic                     := 'X';             -- clk
			reset         : in  std_logic                     := 'X';             -- reset
			Address       : in  std_logic_vector(1 downto 0)  := (others => 'X'); -- address
			nBE           : in  std_logic_vector(3 downto 0)  := (others => 'X'); -- byteenable
			RD            : in  std_logic                     := 'X';             -- read
			WR            : in  std_logic                     := 'X';             -- write
			writedata     : in  std_logic_vector(31 downto 0) := (others => 'X'); -- writedata
			readdata      : out std_logic_vector(31 downto 0);                    -- readdata
			readdatavalid : out std_logic;                                        -- readdatavalid
			waitrequest   : out std_logic;                                        -- waitrequest
			chipselect    : in  std_logic                     := 'X';             -- chipselect
			ex_nwait      : in  std_logic                     := 'X';             -- export
			ex_writedataA : out std_logic_vector(31 downto 0);                    -- export
			ex_writedataB : out std_logic_vector(31 downto 0);                    -- export
			ex_clk        : out std_logic;                                        -- export
			ex_wrstrobe   : out std_logic;                                        -- export
			ex_rdstrobe   : out std_logic;                                        -- export
			ex_readdata   : in  std_logic_vector(31 downto 0) := (others => 'X'); -- export
			ex_reset      : out std_logic;                                        -- export
			ex_rdy        : in  std_logic                     := 'X'              -- export
		);
	end component into_extfunc;

begin

	into_extfunc_0 : component into_extfunc
		port map (
			clk           => clk,           --          clock.clk
			reset         => reset,         --          reset.reset
			Address       => Address,       -- avalon_slave_0.address
			nBE           => nBE,           --               .byteenable
			RD            => RD,            --               .read
			WR            => WR,            --               .write
			writedata     => writedata,     --               .writedata
			readdata      => readdata,      --               .readdata
			readdatavalid => readdatavalid, --               .readdatavalid
			waitrequest   => waitrequest,   --               .waitrequest
			chipselect    => chipselect,    --               .chipselect
			ex_nwait      => ex_nwait,      --    conduit_end.export
			ex_writedataA => ex_writedataA, --               .export
			ex_writedataB => ex_writedataB, --               .export
			ex_clk        => ex_clk,        --               .export
			ex_wrstrobe   => ex_wrstrobe,   --               .export
			ex_rdstrobe   => ex_rdstrobe,   --               .export
			ex_readdata   => ex_readdata,   --               .export
			ex_reset      => ex_reset,      --               .export
			ex_rdy        => ex_rdy         --               .export
		);

end architecture rtl; -- of into_extfunc_0
