-- new_component.vhd

library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity into_extfunc is
Port (
clk, reset: in std_logic;--
Address: in std_logic_vector(1 downto 0);--
nBE: in std_logic_vector(3 downto 0);--
chipselect,RD, WR: in std_logic;--
writedata: in std_logic_vector(31 downto 0);--
readdata: out std_logic_vector(31 downto 0);
waitrequest: out std_logic;
readdatavalid: out std_logic;
ex_writedataA,ex_writedataB: out std_logic_vector(31 downto 0);
ex_readdata: in std_logic_vector(31 downto 0);
ex_nwait, ex_rdy: in std_logic;
ex_wrstrobe, ex_rdstrobe, ex_clk, ex_reset: out std_logic
);
end entity into_extfunc;

architecture rtl of into_extfunc is
    signal reg_index : std_logic_vector(15 downto 0);
    signal data_access : std_logic;
    signal stalled : std_logic;
begin
    -- Keep the generated SOPC conduit and expose an indexed Avalon-MM port.
    -- Word 0 selects a DCT register, word 1 transfers its data.
    data_access <= chipselect when Address = "01" else '0';
    stalled <= data_access and ex_nwait;
    waitrequest <= stalled;
    ex_clk <= clk;
    ex_reset <= reset;
    ex_writedataA <= x"000" & nBE & reg_index;
    ex_writedataB <= writedata;
    ex_wrstrobe <= data_access and WR;
    ex_rdstrobe <= data_access and RD;

    process(clk, reset)
    begin
        if reset = '1' then
            reg_index <= (others => '0');
            readdata <= (others => '0');
            readdatavalid <= '0';
        elsif rising_edge(clk) then
            readdatavalid <= '0';
            if chipselect = '1' and WR = '1' and Address = "00" then
                if nBE(0) = '1' then
                    reg_index(7 downto 0) <= writedata(7 downto 0);
                end if;
                if nBE(1) = '1' then
                    reg_index(15 downto 8) <= writedata(15 downto 8);
                end if;
            end if;
            -- PeakRDL returns data in the request cycle. SOPC expects it
            -- registered with readdatavalid on the following cycle.
            if chipselect = '1' and RD = '1' and stalled = '0' then
                readdatavalid <= '1';
                case Address is
                    when "00" => readdata <= x"0000" & reg_index;
                    when "01" =>
                        readdata <= ex_readdata;
                        readdatavalid <= ex_rdy;
                    when others => readdata <= (others => '0');
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
