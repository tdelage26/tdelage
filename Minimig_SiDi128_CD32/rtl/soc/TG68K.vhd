------------------------------------------------------------------------------
------------------------------------------------------------------------------
--                                                                          --
-- Copyright (c) 2009-2011 Tobias Gubener                                   --
-- Subdesign fAMpIGA by TobiFlex                                            --
--                                                                          --
-- This is the TOP-Level for TG68KdotC_Kernel to generate 68K Bus signals   --
--                                                                          --
-- This source file is free software: you can redistribute it and/or modify --
-- it under the terms of the GNU General Public License as published        --
-- by the Free Software Foundation, either version 3 of the License, or     --
-- (at your option) any later version.                                      --
--                                                                          --
-- This source file is distributed in the hope that it will be useful,      --
-- but WITHOUT ANY WARRANTY; without even the implied warranty of           --
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the            --
-- GNU General Public License for more details.                             --
--                                                                          --
-- You should have received a copy of the GNU General Public License        --
-- along with this program.  If not, see <http://www.gnu.org/licenses/>.    --
--                                                                          --
------------------------------------------------------------------------------
------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;


entity TG68K is
generic
	(
		havertg : boolean := true;
		haveaudio : boolean := true;
		havec2p : boolean := true;
		havecart : boolean := true;
		dualsdram : boolean := false;
		useprofiler : boolean := false;
		have030 : boolean := false;
		havefpu : boolean := false;
		havece020 : boolean := false;
		early_ena : boolean := false;
		ce020_dbg : integer := 0;
		ce020_rate : integer := 2048
	);
port(
	clk           : in      std_logic;
	reset         : in      std_logic;
	clkena_in     : in      std_logic:='1';
	clk_fpu       : in      std_logic:='0';
	IPL           : in      std_logic_vector(2 downto 0):="111";
	dtack         : in      std_logic;
	freeze        : in      std_logic:='0';
	vpa           : in      std_logic:='1';
	ein           : in      std_logic:='1';
	addr          : out     std_logic_vector(31 downto 0);
	data_read     : in      std_logic_vector(15 downto 0);
	data_read2    : in      std_logic_vector(15 downto 0);
	data_write    : out     std_logic_vector(15 downto 0);
	data_write2   : out     std_logic_vector(15 downto 0);
	fast_rd       : buffer  std_logic;
	as            : out     std_logic;
	uds           : out     std_logic;
	lds           : out     std_logic;
	uds2          : out     std_logic;
	lds2          : out     std_logic;
	rw            : out     std_logic;
	vma           : buffer  std_logic:='1';
	wrd           : out     std_logic;
	ena7RDreg     : in      std_logic:='1';
	ena7WRreg     : in      std_logic:='1';
	enaWR_next    : in      std_logic:='0';
	ena7RD_next   : in      std_logic:='0';
	ena7WR_next   : in      std_logic:='0';
	fromram       : in      std_logic_vector(15 downto 0);
	toram         : out     std_logic_vector(15 downto 0);
	ramready      : in      std_logic:='0';
	cpu           : in      std_logic_vector(1 downto 0);
	ziiram_active : in      std_logic;
	ziiiram_active : in     std_logic;
	ziiiram2_active : in     std_logic;
	ziiiram3_active : in     std_logic;

	eth_en        : in      std_logic:='0';
	sel_eth       : buffer  std_logic;
	frometh       : in      std_logic_vector(15 downto 0);
	ethready      : in      std_logic;
	slow_config   : in      std_logic_vector(1 downto 0);
	aga           : in      std_logic;
	turbochipram  : in      std_logic;
	chipfast_ok   : in      std_logic := '0';
	turbokick     : in      std_logic;
	cache_inhibit : out     std_logic;
	cacheline_clr : out     std_logic;
	--    ovr           : in      std_logic;
	ramaddr       : out     std_logic_vector(31 downto 0);
	cpustate      : out     std_logic_vector(3 downto 0);
--	chipset_ramsel: out     std_logic;
	nResetOut     : buffer  std_logic;
	--    cpuDMA        : buffer  std_logic;
	ramlds        : out     std_logic;
	ramuds        : out     std_logic;
	CACR_out      : buffer  std_logic_vector(3 downto 0);
	VBR_out       : buffer  std_logic_vector(31 downto 0);
	-- RTG interface
	rtg_reg_addr : out std_logic_vector(10 downto 0);
	rtg_reg_d    : out std_logic_vector(15 downto 0);
	rtg_reg_wr   : out std_logic;
	-- Audio interface
	audio_buf : in std_logic;
	audio_ena : out std_logic;
	audio_int : out std_logic;
	-- Host interface
	host_req : out std_logic;
	host_ack : in std_logic :='0';
	host_q : in std_logic_vector(15 downto 0) := "----------------"
);
end TG68K;


ARCHITECTURE logic OF TG68K IS
SIGNAL addrtg68         : std_logic_vector(31 downto 0);
SIGNAL cpuaddr          : std_logic_vector(31 downto 0);
SIGNAL r_data           : std_logic_vector(15 downto 0);
SIGNAL cpuIPL           : std_logic_vector(2 downto 0);
signal CACR             : std_logic_vector(3 downto 0);

SIGNAL clkena_e         : std_logic;
SIGNAL clkena_f         : std_logic;
SIGNAL wr               : std_logic;
SIGNAL uds_in           : std_logic;
SIGNAL lds_in           : std_logic;
SIGNAL state            : std_logic_vector(1 downto 0);
signal longword         : std_logic;
SIGNAL clkena           : std_logic;
SIGNAL sel_ram          : std_logic;
SIGNAL sel_chip         : std_logic;
SIGNAL sel_chipram      : std_logic;
SIGNAL turbochip_d      : std_logic := '0';
SIGNAL turbokick_d      : std_logic := '0';
SIGNAL turboslow_d      : std_logic := '0';
SIGNAL slower           : std_logic_vector(3 downto 0);
signal skipfetch        : std_logic := '0';

signal datatg68_selram  : std_logic;
SIGNAL datatg68_c       : std_logic_vector(15 downto 0);
SIGNAL datatg68         : std_logic_vector(15 downto 0);
SIGNAL w_datatg68       : std_logic_vector(15 downto 0);
SIGNAL ramcs            : std_logic;

signal ena_32bit        : std_logic;

SIGNAL z2ram_ena        : std_logic;
SIGNAL z3ram_ena        : std_logic;
SIGNAL z3ram2_ena        : std_logic;
SIGNAL z3ram3_ena        : std_logic;
SIGNAL eth_base         : std_logic_vector(7 downto 0);
SIGNAL eth_cfgd         : std_logic;
SIGNAL sel_z2ram        : std_logic;
SIGNAL sel_z3ram        : std_logic;
SIGNAL sel_z3ram2       : std_logic;
SIGNAL sel_z3ram3       : std_logic;
SIGNAL sel_kick         : std_logic;
SIGNAL sel_kickram      : std_logic;
--SIGNAL sel_eth          : std_logic;
SIGNAL sel_slow         : std_logic;
SIGNAL sel_slowram      : std_logic;
SIGNAL sel_cart         : std_logic;
SIGNAL sel_32           : std_logic;
signal sel_undecoded    : std_logic;
signal sel_undecoded_d  : std_logic;
signal sel_akiko        : std_logic;
signal sel_akiko_d      : std_logic;
signal sel_audio        : std_logic;
signal sel_gayle_ide    : std_logic;

signal cpu_mode         : std_logic_vector(1 downto 0);
SIGNAL cpu_internal     : std_logic;
SIGNAL cpu_fetch        : std_logic;
SIGNAL cpu_read         : std_logic;
SIGNAL cpu_write        : std_logic;
signal cpu_disablecache : std_logic;

-- Akiko registers
signal akiko_d : std_logic_vector(15 downto 0);
signal akiko_q : std_logic_vector(15 downto 0);
signal akiko_wr : std_logic;
signal akiko_req : std_logic;
signal akiko_ack : std_logic;
signal akiko_ack_d : std_logic := '0';
attribute preserve : boolean;
signal akiko_ack_e : std_logic;
signal host_req_r : std_logic;

SIGNAL sel_nmi_vector   : std_logic;

signal block_turbo : std_logic := '0';

signal cpu_030          : std_logic;
signal cpu_ce020        : std_logic;
constant ce020_fetch_dbg : boolean := ((ce020_dbg / 4) mod 2) = 1 or ((ce020_dbg / 8) mod 2) = 1;
constant ce020_fetch_all : boolean := ((ce020_dbg / 8) mod 2) = 1;
type ic_tag_t is array (0 to 63) of std_logic_vector(15 downto 0);
signal ic_tag           : ic_tag_t;
signal ic_tag_q         : std_logic_vector(15 downto 0);
signal ic_vld           : std_logic_vector(63 downto 0) := (others => '0');
signal ic_cnt           : integer range 0 to 5 := 0;
constant IC_TRACE       : boolean := false;
signal ic_wait_n        : std_logic;
signal ic_wait          : std_logic := '0';
signal ic_keep          : std_logic := '0';
signal ic_fetch_q       : std_logic := '0';
signal ic_addr_q        : std_logic_vector(23 downto 2);
signal ic_last          : std_logic_vector(23 downto 2);
signal ic_last_v        : std_logic := '0';
signal ic_fast          : std_logic := '0';
signal fetch_fast       : std_logic;
signal turbofetch_d     : std_logic := '0';
signal turbofetch_n     : std_logic;
signal cpu_hi           : std_logic;
signal cpu_32           : std_logic;

signal opc_start        : std_logic;
signal opc_out          : std_logic_vector(15 downto 0);
signal opc_cond         : std_logic;
signal opc_snd          : std_logic_vector(15 downto 0);
signal opc_dbx          : std_logic;
signal opc_cacr         : std_logic_vector(13 downto 0);
signal opc_cacr_wr      : std_logic;
signal mmu_busy         : std_logic;

signal cyc_hold         : std_logic := '0';
signal cyc_inflight     : std_logic := '0';
signal req_gate         : std_logic := '0';
signal cpu_req          : std_logic;
signal clkena_raw       : std_logic;
signal clkena_comb      : std_logic;
signal clkena_gate_r    : std_logic := '0';
signal clkena_term_r    : std_logic := '0';
signal ram_ack_l_n      : std_logic;
signal ramcs_r          : std_logic := '1';
signal req_gate_n       : std_logic;
signal cyc_inflight_n   : std_logic;
signal fast_rd_n        : std_logic;

signal mmu_ce           : std_logic;
signal ram_ok           : std_logic;
signal ram_ack_l        : std_logic := '0';
signal ram_dat_l        : std_logic_vector(15 downto 0);
signal ram_sel_d        : std_logic := '0';
signal datatg68_chk     : std_logic_vector(15 downto 0);
signal cyc_mode         : std_logic_vector(1 downto 0);
signal cyc_ce_cnt       : std_logic_vector(1 downto 0) := "00";
signal cyc_ce           : std_logic;
signal cyc_p_go, cyc_s_go       : std_logic := '0';
signal cyc_p_ack, cyc_s_ack     : std_logic := '0';
signal cyc_p_clr, cyc_s_clr     : std_logic := '0';
signal cyc_p_opc, cyc_s_opc     : std_logic_vector(15 downto 0);
signal cyc_p_snd, cyc_s_snd     : std_logic_vector(15 downto 0);
signal cyc_p_cond, cyc_s_cond   : std_logic;
signal cyc_p_state, cyc_s_state : std_logic_vector(1 downto 0);
signal cyc_p_addr, cyc_s_addr   : std_logic_vector(31 downto 0);
signal cyc_p_long, cyc_s_long   : std_logic;
signal throttle_sel : std_logic_vector(1 downto 0);

component cpu_cycles
generic (
	CLK_SHIFT : integer := 0;
	RATE020   : integer := 2048
);
port (
	clk       : in std_logic;
	ce        : in std_logic;
	reset     : in std_logic;
	ntsc      : in std_logic;
	mode      : in std_logic_vector(1 downto 0);
	opc_start : in std_logic;
	opc       : in std_logic_vector(15 downto 0);
	opc_cond  : in std_logic;
	opc_snd   : in std_logic_vector(15 downto 0);
	opc_dbx   : in std_logic;
	cpu_ena   : in std_logic;
	bus_ack   : in std_logic;
	bus_state : in std_logic_vector(1 downto 0);
	bus_addr  : in std_logic_vector(31 downto 0);
	bus_long  : in std_logic;
	bus_l1    : in std_logic;
	cacr      : in std_logic_vector(13 downto 0);
	cacr_clr  : in std_logic;
	hold      : out std_logic
);
end component;

component tg68k_fpu
	port (
		clk       : in  std_logic;
		clk_fpu   : in  std_logic;
		rst_n     : in  std_logic;
		run       : in  std_logic;
		opcode    : in  std_logic_vector(15 downto 0);
		cmd       : in  std_logic_vector(15 downto 0);
		ea        : in  std_logic_vector(31 downto 0);
		pc        : in  std_logic_vector(31 downto 0);
		spc       : in  std_logic_vector(31 downto 0);
		step      : in  std_logic;
		bus_din   : in  std_logic_vector(15 downto 0);
		done      : out std_logic;
		idle      : out std_logic;
		trap      : out std_logic;
		vec       : out std_logic_vector(7 downto 0);
		fmt       : out std_logic_vector(1 downto 0);
		jump      : out std_logic;
		npc       : out std_logic_vector(31 downto 0);
		bus_own   : out std_logic;
		bus_addr  : out std_logic_vector(31 downto 0);
		bus_state : out std_logic_vector(1 downto 0);
		bus_uds_n : out std_logic;
		bus_lds_n : out std_logic;
		bus_wdata : out std_logic_vector(15 downto 0);
		rn        : out std_logic_vector(3 downto 0);
		rq        : in  std_logic_vector(31 downto 0);
		rwe       : out std_logic;
		rd        : out std_logic_vector(31 downto 0)
	);
end component;
signal fp_en, fp_run, fp_step, fp_done, fp_trap, fp_jump, fp_bus, fp_uds, fp_lds, fp_rwe, fp_idle : std_logic;
signal fp_fmt : std_logic_vector(1 downto 0);
signal fp_din : std_logic_vector(15 downto 0);
signal fp_op, fp_cmd, fp_wd : std_logic_vector(15 downto 0);
signal fp_ea, fp_pc, fp_spc, fp_npc, fp_addr, fp_rq, fp_rd : std_logic_vector(31 downto 0);
signal fp_vec : std_logic_vector(7 downto 0);
signal fp_st : std_logic_vector(1 downto 0);
signal fp_rn : std_logic_vector(3 downto 0);

component profile_cpu
port (
	clk : in std_logic;
	reset_n : in std_logic;
	clkena : in std_logic;
	cpustate : in std_logic_vector(1 downto 0);
	sel_chip : in std_logic;
	sel_kick : in std_logic;
	sel_fast24 : in std_logic;
	sel_fast32: in std_logic
);
end component;

BEGIN

sel_eth<='0';

	-- AMR just for convenience / clarity
	cpu_fetch    <= '1' WHEN state = "00" else '0';
	cpu_internal <= '1' WHEN state = "01" or skipfetch='1' else '0';
	cpu_read     <= '1' WHEN state = "10" else '0';
	cpu_write    <= '1' WHEN state = "11" else '0';
	cpu_disablecache <= not CACR(0);

	cpu_030   <= '1' when have030 and cpu = "01" else '0';
	cpu_ce020 <= '1' when havece020 and cpu = "10" else '0';
	cpu_hi    <= cpu(1) or cpu_030;
	cpu_32    <= '1' when cpu = "11" or cpu_030 = '1' else '0';
	cpu_req   <= not cpu_internal;

	-- NMI handling for HRTMon cartridge
	
	gen_nmi: if havecart=true generate
		nmiblock : block
			SIGNAL NMI_addr         : std_logic_vector(31 downto 0);
			SIGNAL sel_nmi_vector_addr : std_logic;
		begin
			-- NMI
			PROCESS(reset, clk,VBR_out) BEGIN
				IF reset='0' THEN
					NMI_addr <= X"0000007c";
					sel_nmi_vector_addr <= '0';
				ELSIF rising_edge(clk) THEN
					NMI_addr <= VBR_out + X"0000007c";
					sel_nmi_vector_addr <= '0';
					IF (cpuaddr(31 downto 2) = NMI_addr(31 downto 2)) THEN
						sel_nmi_vector_addr <= '1';
					END IF;
				END IF;
			END PROCESS;

			sel_nmi_vector <= '1' WHEN sel_nmi_vector_addr='1' AND cpu_read='1' ELSE '0';

		end block;
	end generate;

	no_nmi: if havecart=false generate
		sel_nmi_vector <= '0';
	end generate;

	--
	
	toram <= w_datatg68;
	wrd <= wr;

	PROCESS(clk) BEGIN
		IF rising_edge(clk) THEN
			z2ram_ena <= ziiram_active;
			z3ram_ena <= ziiiram_active;
			z3ram2_ena <= ziiiram2_active;
			z3ram3_ena <= ziiiram3_active;
			
			ena_32bit <= cpu_32 and (ziiiram_active or ziiiram2_active or ziiiram3_active);

			sel_akiko_d<=sel_akiko;
			sel_undecoded_d<=sel_32 and not sel_ram;
		END IF;
	END PROCESS;

	datatg68_chk <= ram_dat_l WHEN ram_sel_d='1' else datatg68_c;

	process(clk)
		variable set_v, sel_v : std_logic;
	begin
		if rising_edge(clk) then
			set_v := ramready and datatg68_selram and not ic_wait and not ram_ack_l and not block_turbo and not slower(0);
			if reset='0' or clkena='1' then
				sel_v := '0';
			elsif set_v='1' then
				sel_v := '1';
			else
				sel_v := ram_sel_d;
			end if;
			if sel_v='1' then
				if set_v='1' then
					datatg68 <= fromram;
				else
					datatg68 <= ram_dat_l;
				end if;
			elsif sel_undecoded_d = '1' then
				datatg68 <= X"FFFF";
			elsif sel_akiko_d = '1' then
				datatg68 <= akiko_q;
			elsif sel_eth='1' then
				datatg68 <= frometh;
			else
				datatg68 <= r_data;
			end if;
		end if;
	end process;

	process(clk) begin
		if rising_edge(clk) then
			if not is_x(datatg68_chk) and datatg68 /= datatg68_chk then
				report "datatg68 mismatch" severity error;
			end if;
		end if;
	end process;

	late_mmu: if not early_ena generate
		mmu_ce <= clkena WHEN cpu_030='1' ELSE '1';
	end generate;
	ram_ok <= ram_ack_l;

	ram_ack_l_n <= '0' when reset='0' or clkena='1' else
	               ram_ack_l or (ramready and datatg68_selram and not ic_wait and not block_turbo and not slower(0));

	process(clk) begin
		if rising_edge(clk) then
			if ramready='1' and datatg68_selram='1' and ic_wait='0' and ram_ack_l='0' and block_turbo='0' and slower(0)='0' then
				ram_dat_l <= fromram;
				ram_sel_d <= '1';
			end if;
			ram_ack_l <= ram_ack_l_n;
			if reset='0' or clkena='1' then
				ram_sel_d <= '0';
			end if;
		end if;
	end process;
--	chipset_ramsel <= sel_z2ram or sel_chipram or sel_kickram or sel_slowram;
--	chipset_ramsel <= not sel_z3ram;

	-- Register incoming data
	process(clk) begin
		if rising_edge(clk) then
			-- Block_turbo and sel_nmi_vector are both ready 4 clocks after clkena, so too late for ram_cs
			datatg68_selram <= sel_ram and (not cpu_internal) and (not block_turbo) and (not sel_nmi_vector); -- AMR - remove sel_nmi_vector's decoding from the mux path
			if sel_undecoded_d = '1' then
				datatg68_c <= X"FFFF";
			elsif sel_akiko_d = '1' then
				datatg68_c <= akiko_q;
			elsif sel_eth='1' then
				datatg68_c <= frometh;
			else
				datatg68_c <= r_data;
			end if;
		end if;
	end process;

DUALRAM_ZIII: if dualsdram=true generate
-- First block of ZIII RAM - 0x40000000 - 0x43ffffff
	sel_z3ram       <= '1' WHEN (cpuaddr(31 downto 30)="01") and cpuaddr(26)='0' else '0';
-- Second block of ZIII RAM - 32 meg from 0x44000000 - 0x45ffffff
-- Also matches third block, 16 meg from 0x46000000 - 0x46ffffff, but excludes 0x47000000 onwards since it would alias onto Bank 0 / chipram
	sel_z3ram2      <= '1' WHEN (cpuaddr(31 downto 30)="01") and cpuaddr(26)='1' else '0';
-- Third block of ZIII RAM - either 2 or 4 meg, starting at either 0x41000000 or 0x44000000
	sel_z3ram3      <= '0'; -- '1' WHEN (cpuaddr(31 downto 30)="01") and (cpuaddr(26)='1' or cpuaddr(24)='1') else '0'; 
end generate;

SINGLERAM_ZIII: if dualsdram=false generate
-- First block of ZIII RAM - 0x40000000 - 0x40ffffff
	sel_z3ram       <= '1' WHEN (cpuaddr(31 downto 30)="01") and cpuaddr(26 downto 24)="000" else '0'; -- AND z3ram_ena='1' ELSE '0';
-- Second block of ZIII RAM - 32 meg from 0x42000000 - 0x43ffffff
	sel_z3ram2      <= '1' WHEN (cpuaddr(31 downto 30)="01") and cpuaddr(25)='1' else '0'; -- AND z3ram2_ena='1' ELSE '0';
-- Third block of ZIII RAM - either 2 or 4 meg, starting at either 0x41000000 or 0x44000000
	sel_z3ram3      <= '1' WHEN (cpuaddr(31 downto 30)="01") and (cpuaddr(26)='1' or cpuaddr(25 downto 24)="01") else '0'; -- and z3ram3_ena='1' ELSE '0';
end generate;

	sel_gayle_ide <= '1' when state(1 downto 0) = "10" and cpuaddr(31 downto 14)=X"00DA"&"00" else '0';

	sel_akiko <= '1' when cpuaddr(31 downto 16)=X"00B8" else '0';
	sel_32 <= '1' when cpu_32='1' and cpuaddr(31 downto 24)/=X"00" and cpuaddr(31 downto 24)/=X"ff" else '0'; -- Decode 32-bit space, but exclude interrupt vectors
	sel_z2ram       <= '1' WHEN (cpuaddr(31 downto 24) = X"00")
	                         AND ((cpuaddr(23 downto 21) = "001")
	                           OR (cpuaddr(23 downto 21) = "010")
	                           OR (cpuaddr(23 downto 21) = "011")
	                           OR (cpuaddr(23 downto 21) = "100")) else '0'; --  AND z2ram_ena='1' ELSE '0';
	--sel_eth         <= '1' WHEN (cpuaddr(31 downto 24) = eth_base) AND eth_cfgd='1' ELSE '0';
	sel_chip        <= '1' WHEN (cpuaddr(31 downto 24) = X"00") AND (cpuaddr(23 downto 21)="000") ELSE '0'; --$000000 - $1FFFFF
	turbofetch_n    <= chipfast_ok WHEN ce020_fetch_dbg AND cpu_ce020='1' ELSE '0';
	fetch_fast      <= '1' WHEN ce020_fetch_all ELSE ic_fast;
	sel_chipram     <= '1' WHEN sel_chip = '1' AND (turbochip_d='1' OR (turbofetch_d='1' AND state="00" AND fetch_fast='1')) ELSE '0';
	sel_kick        <= '1' WHEN (cpuaddr(31 downto 24) = X"00") AND ((cpuaddr(23 downto 19)="11111") OR (cpuaddr(23 downto 19)="11100")) AND state/="11" ELSE '0'; -- $F8xxxx, $E0xxxx, read only
	sel_kickram     <= '1' WHEN sel_kick='1' AND (aga='1' OR (aga='0' AND turbokick_d='1')) ELSE '0'; -- menu option for OCS/ECS, always enable for AGA
	sel_slow        <= '1' WHEN (cpuaddr(31 downto 24) = X"00") AND ((cpuaddr(23 downto 20)=X"C" AND ((cpuaddr(19)='0' AND slow_config/="00") OR (cpuaddr(19)='1' AND slow_config(1)='1'))) OR (cpuaddr(23 downto 19)=X"D"&'0' AND slow_config="11")) ELSE '0'; -- $C00000 - $D7FFFF
	sel_slowram     <= '1' WHEN sel_slow='1' AND turboslow_d='1' ELSE '0';
	sel_cart        <= '1' WHEN (cpuaddr(31 downto 24) = X"00") AND (cpuaddr(23 downto 20)="1010") ELSE '0'; -- $A00000 - $A7FFFF (actually matches up to $AFFFFF)
	sel_audio       <= '1' WHEN (cpuaddr(31 downto 24) = X"00") AND (cpuaddr(23 downto 18)="111011") ELSE '0'; -- $EC0000 - $EFFFFF
--	sel_undecoded   <= '1' WHEN sel_32='1' and (sel_z3ram and z3ram_ena)='0' and (sel_z3ram2 and z3ram2_ena)='0' and (sel_z3ram3 and z3ram3_ena)='0' else '0';
	sel_ram         <= '1' WHEN (
         (sel_z2ram='1' and z2ram_ena='1')
      OR (sel_z3ram='1' and z3ram_ena='1')
      OR (sel_z3ram2='1' and z3ram2_ena='1')
      OR (sel_z3ram3='1' and z3ram3_ena='1')
      OR sel_chipram='1'
      OR sel_slowram='1'
      OR sel_kickram='1'
      OR sel_audio='1'
    ) ELSE '0';

  process(clk) begin
    if rising_edge(clk) then
      ramcs_r <= clkena or slower(1) or req_gate_n or ram_ack_l_n or ic_wait_n;
    end if;
  end process;
  ramcs <= NOT datatg68_selram or ramcs_r or block_turbo or sel_nmi_vector or skipfetch;
  process(clk) begin
    if rising_edge(clk) then
      if IC_TRACE and ram_ack_l_n='1' and ram_ack_l='0' and sel_chip='1' and state/="00" then
        report "DBG chip data ack adr=" & to_hstring(cpuaddr) & " st=" & to_hstring(state) & " selram=" & std_logic'image(datatg68_selram) & " sel_ram=" & std_logic'image(sel_ram) & " ic_cnt=" & integer'image(ic_cnt) & " slower=" & to_hstring(slower);
      end if;
      if ramready='1' and datatg68_selram='0' and ic_wait='0' and ram_ack_l='0' and block_turbo='0' and slower(0)='0' and cpu_internal='0' then
        report "cache ack for a chip bus access ignored" severity note;
      end if;
      if to_x01(slower(0) or req_gate or ram_ack_l or ic_wait) /= 'X' and ramcs_r /= (slower(0) or req_gate or ram_ack_l or ic_wait) then
        report "ramcs mismatch" severity error;
      end if;
    end if;
  end process;

  cpustate <= longword&ramcs&state(1 downto 0);
  ramlds <= lds_in;
  ramuds <= uds_in;

-- This is the mapping to the SDRAM
-- map $00-$1F to $00-$1F (chipram), $A0-$FF to $20-$7F. All non-fastram goes into the first
-- 8M block (i.e. SDRAM bank 0). This map should be the same as in minimig_sram_bridge.v
-- 8M Zorro II RAM $20-9F goes to $80-$FF (SDRAM bank 1)
  
-- Boolean logic can handle this mapping.  Furthermore, applying the same
-- mapping to the other three banks is harmless, so there's no point expending logic
-- to make it specific to the first bank.

-- ABCD  B|C  A^(B|C)
--
-- 0000  0    0       0 -> 0
--
-- 0010  1    1       2 -> A
-- 0100  1    1       4 -> C
-- 0110  1    1       6 -> E
-- 1000  0    1       8 -> 8
--
-- 1010  1    0       A -> 2
-- 1100  1    0       C -> 4
-- 1110  1    0       E -> 6 
 
-- On 64-meg platforms we need an extra 32 meg merged into the memory map.
-- If we configure that range second, it should end up in 42000000 - 43ffffff
-- so the extra 2 or 4 meg will end up at either 41000000 or 4400000, depending
-- on whether the extra 32 meg is configured.

-- addr(25) will be high only when 32-meg block is active
-- addr(24) will be high for the 16-meg block or the second half of the 32-meg block

-- The extra ZIII mapping maps 41000000 -> 200000, (or 44000000 -> 200000)
-- bits 23 downto 20 are mapped like so:
-- 0000->0010 (1st 2 meg), 0010->0100 (2nd 2 meg),
-- 0100->0010 (3rd 2 meg, aliases 1st), 0110->0100 (4th 2 meg, aliases 2nd), 
-- addr(23) <= addr(23) and not sel_ziii_3;
-- addr(22) <= (addr(22) and not sel_ziii_3) or (addr(21) and sel_ziii_3);
-- addr(21) <= addr(21) xor sel_ziii_3;
 
DUALRAM_ADDR: if dualsdram=true generate

-- With dual SDRAM setups we have 2 64 meg RAMs, and memory configured like so:
-- 64 meg from 0x40000000 to 0x43ffffff - bit 30 set, bit 26 clr, bit 25 d/c  =>  26 set, 25 src, 24 src
-- 32 meg from 0x44000000 to 0x45ffffff - bit 30 set, bit 26 set, bit 25 clr  =>  26 clr, 25 set, 24 d/c
-- 16 meg from 0x46000000 to 0x46ffffff - bit 30 set, bit 26 set, bit 25 set  =>  26 clr, 25 clr, 24 set

  ramaddr(31 downto 27) <= "00000";
  ramaddr(26) <= sel_z3ram;
  ramaddr(25) <= cpuaddr(25) xor sel_z3ram2; -- Second block of 32 meg in 1st SDRAM.
  ramaddr(24) <= cpuaddr(24) xor cpuaddr(25);
  ramaddr(23)<=(cpuaddr(23) xor (cpuaddr(22) or cpuaddr(21))) and not sel_z3ram3; -- ZII address mangling (disabled for RAM overlaid with trapdoor RAM.)
  ramaddr(22)<=cpuaddr(21) when sel_z3ram3='1' else cpuaddr(22);
  ramaddr(21)<=cpuaddr(21) xor sel_z3ram3;
  ramaddr(20 downto 0) <= cpuaddr(20 downto 0);

end generate;

SINGLERAM_ADDR: if dualsdram=false generate

  ramaddr(31 downto 26) <= "000000";
  ramaddr(25) <= sel_z3ram2; -- Second block of 32 meg
  ramaddr(24) <= (cpuaddr(24) and sel_z3ram2) or sel_z3ram; -- Remap the first block of Zorro III RAM to 0x1000000
  ramaddr(23)<=(cpuaddr(23) xor (cpuaddr(22) or cpuaddr(21))) and not sel_z3ram3;
  ramaddr(22)<=cpuaddr(21) when sel_z3ram3='1' else cpuaddr(22);
  ramaddr(21)<=cpuaddr(21) xor sel_z3ram3;
  ramaddr(20 downto 0) <= cpuaddr(20 downto 0);

end generate;


  cpuaddr <= addrtg68 WHEN cpu_32='1' ELSE X"00" & addrtg68(23 downto 0);

  cpu_mode <= cpu_hi & (cpu_hi or cpu(0));

pf68K_Kernel_inst: entity work.TG68KdotC_Kernel
  generic map (
    SR_Read         => 2, -- 0=>user,   1=>privileged,    2=>switchable with CPU(0)
    VBR_Stackframe  => 2, -- 0=>no,     1=>yes/extended,  2=>switchable with CPU(0)
    extAddr_Mode    => 2, -- 0=>no,     1=>yes,           2=>switchable with CPU(1)
    MUL_Mode        => 2, -- 0=>16Bit,  1=>32Bit,         2=>switchable with CPU(1),  3=>no MUL,
    DIV_Mode        => 2, -- 0=>16Bit,  1=>32Bit,         2=>switchable with CPU(1),  3=>no DIV,
    BitField        => 2, -- 0=>no,     1=>yes,           2=>switchable with CPU(1)
	MUL_Hardware    => 1  -- 0=>no,     1=>yes
  )
  PORT MAP (
    clk             => clk,           -- : in std_logic;
    nReset          => reset,         -- : in std_logic:='1';      --low active
    clkena_in       => clkena,        -- : in std_logic:='1';
    data_in         => datatg68,      -- : in std_logic_vector(15 downto 0);
    IPL             => cpuIPL,        -- : in std_logic_vector(2 downto 0):="111";
    IPL_autovector  => '1',           -- : in std_logic:='0';
    CPU             => cpu_mode,
    regin_out       => open,          -- : out std_logic_vector(31 downto 0);
    addr_out        => addrtg68,      -- : buffer std_logic_vector(31 downto 0);
    data_write      => w_datatg68,    -- : out std_logic_vector(15 downto 0);
    busstate        => state,         -- : buffer std_logic_vector(1 downto 0);
	 longword        => longword,
    nWr             => wr,            -- : out std_logic;
    nUDS            => uds_in,
    nLDS            => lds_in,        -- : out std_logic;
    nResetOut       => nResetOut,
    skipFetch       => skipFetch,     -- : out std_logic
    CACR_out        => CACR,
    VBR_out         => VBR_out,
    CPU030          => cpu_030,
    EC030           => '0',
    opc_start       => opc_start,
    opc_out         => opc_out,
    opc_cond        => opc_cond,
    opc_snd         => opc_snd,
    opc_dbx         => opc_dbx,
    opc_cacr        => opc_cacr,
    opc_cacr_wr     => opc_cacr_wr,
    mmu_busy        => mmu_busy,
    mmu_ce          => mmu_ce,
    cp_en           => fp_en,
    cp_run          => fp_run,
    cp_opcode       => fp_op,
    cp_cmd          => fp_cmd,
    cp_ea           => fp_ea,
    cp_pc           => fp_pc,
    cp_spc          => fp_spc,
    cp_step         => fp_step,
    cp_fault        => open,
    cp_din          => fp_din,
    cp_idle         => fp_idle,
    cp_fmt          => fp_fmt,
    cp_done         => fp_done,
    cp_trap         => fp_trap,
    cp_vec          => fp_vec,
    cp_jump         => fp_jump,
    cp_npc          => fp_npc,
    cp_bus          => fp_bus,
    cp_addr         => fp_addr,
    cp_state        => fp_st,
    cp_uds          => fp_uds,
    cp_lds          => fp_lds,
    cp_wdata        => fp_wd,
    cp_rn           => fp_rn,
    cp_rq           => fp_rq,
    cp_rwe          => fp_rwe,
    cp_rd           => fp_rd
  );
  fp_en <= '1' when havefpu and (cpu_030='1' or cpu="11") else '0';
  genfpu: if havefpu generate
    fpu : component tg68k_fpu
    port map (
      clk => clk, clk_fpu => clk_fpu, rst_n => reset,
      run => fp_run, opcode => fp_op, cmd => fp_cmd, ea => fp_ea, pc => fp_pc, spc => fp_spc,
      step => fp_step, bus_din => fp_din,
      done => fp_done, idle => fp_idle, trap => fp_trap, vec => fp_vec, fmt => fp_fmt, jump => fp_jump, npc => fp_npc,
      bus_own => fp_bus, bus_addr => fp_addr, bus_state => fp_st, bus_uds_n => fp_uds, bus_lds_n => fp_lds,
      bus_wdata => fp_wd, rn => fp_rn, rq => fp_rq, rwe => fp_rwe, rd => fp_rd
    );
  end generate;
  gennofpu: if not havefpu generate
    fp_done <= '0'; fp_idle <= '1'; fp_fmt <= "00"; fp_trap <= '0'; fp_jump <= '0'; fp_bus <= '0'; fp_uds <= '1'; fp_lds <= '1'; fp_rwe <= '0';
    fp_vec <= (others => '0'); fp_npc <= (others => '0'); fp_addr <= (others => '0'); fp_st <= "01";
    fp_wd <= (others => '0'); fp_rn <= (others => '0'); fp_rd <= (others => '0');
  end generate;
  CACR_out <= CACR(3 downto 1) & (CACR(0) or cpu_030 or cpu_ce020);

gen_ce020: if havece020 generate
	cyc_mode <= '0' & cpu_ce020;
	cyc_ce   <= '1' when cyc_ce_cnt = "11" else '0';

	process (clk) begin
		if rising_edge(clk) then
			cyc_ce_cnt <= cyc_ce_cnt + 1;
			if cyc_ce = '1' then
				cyc_s_go    <= cyc_p_go;
				cyc_s_ack   <= cyc_p_ack;
				cyc_s_clr   <= cyc_p_clr;
				cyc_s_opc   <= cyc_p_opc;
				cyc_s_snd   <= cyc_p_snd;
				cyc_s_cond  <= cyc_p_cond;
				cyc_s_state <= cyc_p_state;
				cyc_s_addr  <= cyc_p_addr;
				cyc_s_long  <= cyc_p_long;
				cyc_p_go    <= '0';
				cyc_p_ack   <= '0';
				cyc_p_clr   <= '0';
			end if;
			if clkena = '1' then
				if opc_start = '1' and mmu_busy = '0' then
					cyc_p_go   <= '1';
					cyc_p_opc  <= opc_out;
					cyc_p_snd  <= opc_snd;
					cyc_p_cond <= opc_cond;
				end if;
				if cpu_req = '1' then
					cyc_p_ack   <= '1';
					cyc_p_state <= state;
					cyc_p_addr  <= cpuaddr;
					cyc_p_long  <= longword;
				end if;
			end if;
			if opc_cacr_wr = '1' and opc_cacr(3) = '1' then
				cyc_p_clr <= '1';
			end if;
		end if;
	end process;

	cycles : component cpu_cycles
	generic map (
		CLK_SHIFT => 0,
		RATE020   => ce020_rate
	)
	port map (
		clk       => clk,
		ce        => cyc_ce,
		reset     => reset,
		ntsc      => '0',
		mode      => cyc_mode,
		opc_start => cyc_s_go,
		opc       => cyc_s_opc,
		opc_cond  => cyc_s_cond,
		opc_snd   => cyc_s_snd,
		opc_dbx   => opc_dbx,
		cpu_ena   => '1',
		bus_ack   => cyc_s_ack,
		bus_state => cyc_s_state,
		bus_addr  => cyc_s_addr,
		bus_long  => cyc_s_long,
		bus_l1    => '0',
		cacr      => opc_cacr,
		cacr_clr  => cyc_s_clr,
		hold      => cyc_hold
	);

	cyc_inflight_n <= '0' when reset = '0' or cpu_ce020 = '0' else
	                  cpu_req and longword when clkena = '1' else
	                  '1' when cpu_req = '1' and req_gate = '0' and ic_wait = '0' else
	                  cyc_inflight;
	req_gate_n <= '0' when reset = '0' or cpu_ce020 = '0' or (ce020_dbg mod 2) = 1 else cyc_hold and not cyc_inflight_n;

	ic_wait_n <= '1' when cpu_ce020 = '1' and turbofetch_d = '1' and not ce020_fetch_all and reset = '1' and
	                      (clkena = '1' or ic_cnt > 1) else '0';
	process (clk)
		variable idx : integer range 0 to 63;
		variable hit : boolean;
	begin
		if rising_edge(clk) then
			if clkena = '1' then
				ic_cnt <= 5;
				ic_keep <= cpu_req and longword;
			elsif ic_cnt /= 0 then
				ic_cnt <= ic_cnt - 1;
			end if;
			ic_tag_q <= ic_tag(conv_integer(cpuaddr(7 downto 2)));
			ic_wait <= ic_wait_n;
			if ic_cnt = 3 then
				ic_addr_q <= cpuaddr(23 downto 2);
				if state = "00" then ic_fetch_q <= '1'; else ic_fetch_q <= '0'; end if;
			end if;
			if ic_cnt = 2 and ic_fetch_q = '1' then
				idx := conv_integer(ic_addr_q(7 downto 2));
				hit := opc_cacr(0) = '1' and ic_vld(idx) = '1' and ic_tag_q = ic_addr_q(23 downto 8);
				if ic_keep = '1' then
					null;
				elsif hit or (ic_last_v = '1' and ic_last = ic_addr_q) then
					ic_fast <= '1';
				else
					ic_fast <= '0';
				end if;
				ic_last <= ic_addr_q;
				ic_last_v <= '1';
				if IC_TRACE then
					report "IC " & to_hstring(ic_addr_q & "00") & " hit=" & boolean'image(hit) & " last=" & to_hstring(ic_last & "00") & " cacr=" & to_hstring(opc_cacr(3 downto 0));
				end if;
				if not hit and opc_cacr(0) = '1' and opc_cacr(1) = '0' then
					ic_tag(idx) <= ic_addr_q(23 downto 8);
					ic_vld(idx) <= '1';
				end if;
			end if;
			if reset = '0' or cpu_ce020 = '0' or (opc_cacr_wr = '1' and opc_cacr(3) = '1') then
				ic_vld <= (others => '0');
				ic_last_v <= '0';
			end if;
			if reset = '0' or cpu_ce020 = '0' then
				ic_fast <= '0';
			end if;
		end if;
	end process;

	process (clk)
	begin
		if rising_edge(clk) then
			cyc_inflight <= cyc_inflight_n;
			req_gate <= req_gate_n;
		end if;
	end process;
end generate;

no_ce020: if not havece020 generate
	cyc_hold <= '0';
	cyc_inflight <= '0';
	cyc_inflight_n <= '0';
	req_gate <= '0';
	req_gate_n <= '0';
	ic_fast <= '0';
	ic_wait_n <= '0';
	ic_wait <= '0';
end generate;

PROCESS (clk) BEGIN
  IF rising_edge(clk) THEN
    IF (reset='0' OR nResetOut='0') THEN
      turbochip_d <= '0';
      turbokick_d <= '0';
      turboslow_d <= '0';
      turbofetch_d <= '0';
      cacheline_clr <= '0';
    ELSIF cpu_internal='1' THEN -- No mem access, so safe to switch chipram access mode
      turbofetch_d <= turbofetch_n;
      IF cpu_ce020='1' and ((ce020_dbg / 2) mod 2) = 1 THEN
        turbochip_d <= '1';
        turbokick_d <= '1';
        turboslow_d <= '0';
        cacheline_clr <= (not turbochip_d) or (not turbokick_d) or (turbofetch_n xor turbofetch_d);
      ELSE
        turbochip_d <= turbochipram OR (turbokick AND aga);
        turbokick_d <= turbokick;
        turboslow_d <= turbochipram OR (turbokick AND aga);
        cacheline_clr <= ((turbochipram OR (turbokick AND aga)) XOR turbochip_d) OR (turbokick XOR turbokick_d) OR (turbofetch_n XOR turbofetch_d);
      END IF;
    END IF;
  END IF;
END PROCESS;

host_req<=host_req_r;
myakiko : entity work.akiko
generic map
(
	havertg => havertg,
	haveaudio => haveaudio,
	havec2p => havec2p
)
port map
(
	clk => clk,
	reset_n => reset,
	addr => cpuaddr(10 downto 0),
	d => akiko_d,
	q => akiko_q,
	wr => akiko_wr,
	req => akiko_req,
	ack => akiko_ack,
	host_req => host_req_r,
	host_ack => host_ack,
	host_q => host_q,
	rtg_reg_addr => rtg_reg_addr,
	rtg_reg_d => rtg_reg_d,
	rtg_reg_wr => rtg_reg_wr,
	audio_buf => audio_buf,
	audio_ena => audio_ena,
	audio_int => audio_int
);


akiko_d <= w_datatg68;
process(clk,cpuaddr) begin
	if rising_edge(clk) then
		if sel_akiko='0' then
			akiko_req<='0';
			akiko_wr<='0';
		end if;
		if sel_akiko='1' and state(1)='1' and slower(2)='0' and req_gate='0' then
			akiko_req<=not clkena;
			if state(0)='1' then -- write cycle
				akiko_wr<='1';
			end if;	
		end if;
	end if;
end process;


buslogic : block
	signal throttle         : std_logic_vector(2 downto 0);
	signal chipset_cycle    : std_logic;
	SIGNAL vpad             : std_logic;
	SIGNAL waitm            : std_logic;
	SIGNAL S_state          : std_logic_vector(1 downto 0);
	SIGNAL s_done_early     : std_logic;
	SIGNAL vmaena           : std_logic;
	SIGNAL eind             : std_logic;
	SIGNAL eindd            : std_logic;
	TYPE   sync_states      IS (sync0, sync1, sync2, sync3, sync4, sync5, sync6, sync7, sync8, sync9);
	SIGNAL sync_state       : sync_states;
	signal sel_chip_d       : std_logic; 
	signal fast_rd_d        : std_logic;
	signal clkena_pre		: std_logic;
begin
  process(clk) begin
    if rising_edge(clk) then
      if IC_TRACE and (clkena='1' or ic_cnt=2) and (cpuaddr(23 downto 4)=x"0003F" or cpuaddr(23 downto 4)=x"0003E" or cpuaddr(23 downto 4)=x"0004D" or cpuaddr(23 downto 4)=x"0004E" or cpuaddr(23 downto 4)=x"F80CD") then
        report "STEP ena=" & std_logic'image(clkena) & " adr=" & to_hstring(cpuaddr(23 downto 0)) & " st=" & to_hstring(state) & " lw=" & std_logic'image(longword) & " S=" & to_hstring(S_state) & " e=" & std_logic'image(clkena_e) & " f=" & std_logic'image(clkena_f) & " rg=" & std_logic'image(req_gate) & " icf=" & std_logic'image(ic_fast) & " selram=" & std_logic'image(datatg68_selram) & " ack=" & std_logic'image(ram_ack_l) & " e7r=" & std_logic'image(ena7RDreg) & " e7w=" & std_logic'image(ena7WRreg) & " infl=" & std_logic'image(cyc_inflight) & " cnt=" & integer'image(ic_cnt) & " int=" & std_logic'image(cpu_internal) & " frd=" & std_logic'image(fast_rd) & " und=" & std_logic'image(sel_undecoded_d) & " ak=" & std_logic'image(akiko_ack_e) & " cin=" & std_logic'image(clkena_in) & " sl=" & to_hstring(slower) & " tn=" & std_logic'image(clkena_term_r);
      end if;
    end if;
  end process;

--	process(clk) begin
--		if rising_edge(clk) then
--			clkena_pre <= '0';
--			if clkena='0' and ((slower(2)='0' and cpu_internal='1') or (slower(1)='0' and (sel_undecoded_d='1' or akiko_ack='1'))) then
--				clkena_pre <= '1';
--			end if;
--		end if;
--	end process;

--	clkena <= '1' WHEN clkena_pre='1' or (slower(0)='0' and
	clkena_raw <= '1' WHEN slower(0)='0' and
					   ((clkena_in='1' and ((ena7RDreg='1' AND clkena_e='1') OR (ena7WRreg='1' AND clkena_f='1') or fast_rd='1')) OR
					   cpu_internal='1' or sel_undecoded_d='1' OR akiko_ack_e='1' or ram_ok='1')
				  ELSE '0';
	clkena_comb <= clkena_raw and not req_gate;
	process (clk) begin
		if rising_edge(clk) then
			akiko_ack_d <= akiko_ack;
		end if;
	end process;
	akiko_ack_e <= akiko_ack_d when early_ena else akiko_ack;

	late_ena: if not early_ena generate
		clkena <= clkena_comb;
	end generate;

	reg_ena: if early_ena generate
		signal gate_n, term_n : std_logic;
		signal mmu_gate_r, mmu_term_r : std_logic := '0';
		attribute preserve of mmu_gate_r : signal is true;
		attribute preserve of mmu_term_r : signal is true;
	begin
		gate_n <= '1' when clkena='0' and slower(1)='0' and req_gate_n='0' else '0';
		term_n <= '1' when (enaWR_next='1' and ((ena7RD_next='1' and clkena_e='1' and s_done_early='0') or (ena7WR_next='1' and clkena_f='1') or fast_rd_n='1'))
		                   or cpu_internal='1' or reset='0' or (sel_32='1' and sel_ram='0') or ram_ack_l_n='1' or akiko_ack='1' else '0';
		process (clk) begin
			if rising_edge(clk) then
				clkena_gate_r <= gate_n;
				clkena_term_r <= term_n;
				mmu_gate_r <= gate_n;
				mmu_term_r <= term_n;
			end if;
		end process;
		clkena <= clkena_gate_r and clkena_term_r;
		mmu_ce <= (mmu_gate_r and mmu_term_r) WHEN cpu_030='1' ELSE '1';

		process (clk) begin
			if rising_edge(clk) then
				if to_x01(clkena_comb) /= 'X' and to_x01(clkena) /= 'X' and clkena /= clkena_comb then
					report "clkena mismatch: registered " & std_logic'image(clkena) &
					       " expected " & std_logic'image(clkena_comb) severity error;
				end if;
			end if;
		end process;
	end generate;

	-- AMR - attempt to imitate A1200 speed more closely on chipram fetches:
	-- Perform throttling of the CPU depending on turbo mode:  (Temporary mapping for evaluation)
	-- Turbo set to both: no throttling
	-- Turbo set to kick only: mild throttling
	-- Turbo set to chip only: more severe throttling
	-- Turbo set to none: severe throttling selected but has no effect since all chipram accesses go through the slow path.

	-- When throttling is enabled:
	--   Data reads to Chip RAM go through the slow path as normal
	--   Fetches go via the cache (unless CACR says otherwise) but the CPU is slowed by the throttling
	--   Writes go through the fast path (since real AGA hardware buffers writes.) but again the CPU is slowed by throttling.

	-- Need to decide how to handle C00000 RAM and Fast RAM in throttled modes
	--   For compatibility, C00000 RAM should probably run at chip RAM speeds
	--   Fast RAM should perhaps be throttled in Chip (i.e. A1200) mode, but not otherwise?

	PROCESS (clk) BEGIN
		IF rising_edge(clk) THEN
			IF (reset='0' OR nResetOut='0') THEN
				throttle_sel <= "00";
			elsif clkena='1' then
				-- If throttling is enabled, block turbo for CPU data reads, and instruction fetch if cache is disabled.
				throttle_sel(0) <= (freeze or (turbochipram xor turbokick)) and not cpu_ce020;
				throttle_sel(1) <= (freeze or (turbochipram and not turbokick)) and not cpu_ce020;
			END IF;
--			sel_chip_d  <= sel_chip;
			-- All contributing signals are valid 3 clocks after clkena, so valid after clkena+4
			block_turbo <= sel_chip and (cpu_read or (cpu_fetch and cpu_disablecache)) and (aga and throttle_sel(0));
--			cache_inhibit <= sel_kickram and aga and (throttle_sel(1) or throttle_sel(0));

		END IF;
	END PROCESS;

	cache_inhibit <= '0';

	process (clk) begin
		if rising_edge(clk) then
			if (clkena='1' or freeze='1') and cpu_write='0' and block_turbo='0' then
				if throttle_sel(1)='1' or (sel_chip='1' and throttle_sel(0)='1') then
					throttle<="111";
				end if;
			elsif clkena_in='1' then
				throttle<='0'&throttle(throttle'high downto 1);
			end if;
		end if;
	end process;

	PROCESS (clk) BEGIN
		IF rising_edge(clk) THEN
			IF clkena='1' THEN
				slower <= throttle_sel(0)&"111"; -- AMR - in Turbo Chip and Kick modes allow one extra cycle for block_turbo etc to propagate
			ELSE
--				slower<= '0'&slower(slower'high downto 1);
				slower<= (aga and throttle(0))&slower(slower'high downto 1); -- enaWRreg&slower(3 downto 1);
			END IF;
		END IF;
	END PROCESS;

	-- Block_turbo is only valid on the 4th cycle after clkena, but is only high when throttling is enabled, at which point
	-- slower(0) is guaranteed to be high for more than 4 cycles.
	-- When throttling chip-only cycles, block_turbo and sel_nmi_vector will prevent ram_cs going low, so their being late here shouldn't matter.
	chipset_cycle <= '1' when cpu_internal='0' and clkena_in='1' and slower(0)='0' and (sel_ram='0' OR sel_nmi_vector='1' or block_turbo='1')
		 and sel_gayle_ide='0' AND sel_akiko='0' and sel_undecoded_d='0' and req_gate='0' and ic_wait='0' else '0';

	PROCESS (clk) BEGIN
	  IF rising_edge(clk) THEN
		IF ena7WRreg='1' THEN
		  eind <= ein;
		  eindd <= eind;
		  CASE sync_state IS
			WHEN sync0  => sync_state <= sync1;
			WHEN sync1  => sync_state <= sync2;
			WHEN sync2  => sync_state <= sync3;
			WHEN sync3  => sync_state <= sync4;
					 vma <= vpa;
			WHEN sync4  => sync_state <= sync5;
			WHEN sync5  => sync_state <= sync6;
			WHEN sync6  => sync_state <= sync7;
			WHEN sync7  => sync_state <= sync8;
			WHEN sync8  => sync_state <= sync9;
			WHEN OTHERS => sync_state <= sync0;
					 vma <= '1';
		  END CASE;
		  IF eind='1' AND eindd='0' THEN
			sync_state <= sync7;
		  END IF;
		END IF;
	  END IF;
	END PROCESS;

	s_done_early <= '1' when S_state="11" and clkena_e='1' and clkena_f='0' and clkena='1' and ena7RDreg='0' else '0';

	fast_rd_n <= '0' when fast_rd='1' and clkena_in='1' else
	             '1' when slower(0)='0' and clkena_in='1' and sel_gayle_ide='1' and S_state="00" and req_gate='0' else
	             fast_rd;

	PROCESS (clk, reset)
	BEGIN
		IF reset='0' THEN
			S_state <= "00";
			as <= '1';
			rw <= '1';
			uds <= '1';
			lds <= '1';
			uds2 <= '1';
			lds2 <= '1';
			clkena_e <= '0';
			clkena_f <= '0';
		ELSIF rising_edge(clk) THEN
			IF S_state = "01" AND clkena_e = '1' THEN
				uds2 <= uds_in;
				lds2 <= lds_in;
				data_write2 <= w_datatg68;
			END IF;

			-- AMR - Fast chipset path for Gayle
			if slower(0)='0' and clkena_in='1' and sel_gayle_ide='1' and S_state="00" and req_gate='0' then
				addr <= cpuaddr;
			end if;
			fast_rd <= fast_rd_n;

			if fast_rd='1' then
				r_data <= data_read;
			end if;

			-- Regular chipset path
			
			IF ena7WRreg='1' THEN
				CASE S_state IS
					WHEN "00" =>
						IF cpu_internal='0' AND chipset_cycle='1' THEN
							uds <= uds_in;
							lds <= lds_in;
							uds2 <= '1';
							lds2 <= '1';
							as <= '0';
							rw <= wr;
							data_write <= w_datatg68;
							addr <= cpuaddr;
							IF aga = '1' AND cpu_hi = '1' AND longword = '1' AND cpu_write = '1' AND cpuaddr(1 downto 0) = "00" AND sel_chip = '1' THEN
								-- 32 bit write
								clkena_e <= '1';
							END IF;
							S_state <= "01";
						END IF;
					WHEN "01" =>
						clkena_e <= '0';
						S_state <= "10";
					WHEN "10" =>
						IF waitm='0' OR (vma='0' AND sync_state=sync9) THEN
							S_state <= "11";
						END IF;
					WHEN "11" =>
						IF clkena_f = '1' THEN
							clkena_f <= '0';
							r_data <= data_read2;
						END IF;
					WHEN OTHERS => null;
				END CASE;
			ELSIF ena7RDreg='1' THEN
				clkena_f <= '0';
				CASE S_state IS
					WHEN "00" =>
						cpuIPL <= IPL;
					WHEN "01" =>
					WHEN "10" =>
						cpuIPL <= IPL;
						waitm <= dtack;
					WHEN "11" =>
						as <= '1';
						rw <= '1';
						uds <= '1';
						lds <= '1';
						uds2 <= '1';
						lds2 <= '1';
						IF clkena_e = '0' THEN
							r_data <= data_read;
						END IF;

						clkena_e <= '1';
						-- AMR - can't do 32-bit read when reading NMI vector
						IF aga = '1' AND sel_nmi_vector='0' and cpu_hi = '1' AND longword = '1' AND state(0) = '0' AND cpuaddr(1 downto 0) = "00" AND (sel_chip = '1' OR sel_kick = '1') THEN
							-- 32 bit read
							clkena_f <= '1';
						END IF;
						IF clkena = '1' THEN
							S_state <= "00";
							clkena_e <= '0';
						END IF;
					WHEN OTHERS => null;
				END CASE;
			END IF;
			IF s_done_early='1' THEN
				S_state <= "00";
				clkena_e <= '0';
			END IF;
		END IF;
	END PROCESS;

end block;


genprofiler : if useprofiler generate
	profiler : component profile_cpu
	port map (
		clk => clk,
		reset_n => reset,
		clkena => clkena,
		cpustate => state,
		sel_chip => sel_chip,
		sel_kick => sel_kick,
		sel_fast24 => sel_z2ram,
		sel_fast32 => sel_z3ram
	);
end generate;

END;
