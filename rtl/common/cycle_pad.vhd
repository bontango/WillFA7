-- cycle_pad
-- pads every cpu68 instruction to the cycle count of a real 6800 via 'hold'
-- part of WillFA11, taken over unchanged into WillFA7 (x.31, 11.2026)
-- bontango 09.2026
--
-- v 1.0 replaces the fixed wait state rate of WillFA11 v1.25..v1.28
--
-- cpu68 needs fewer cycles than a 6800 for most instructions (JSR ext 6
-- instead of 9, STAA idx 4 instead of 6, INX 2 instead of 4 ...). Some Data
-- East games (Lethal Weapon 3) count time in main loop rounds, so they run too
-- fast. A fixed hold rate only matched the average of one scene.
-- WillFA7: the System 3 operating system (white1/white2) times sound and
-- lamp sequences and score/credit counting with software delay loops
-- ($731A/$7324/$732E), reported too fast on Hot Tip and Lucky Seven.
--
-- Here each instruction gets exactly the 6800 cycle count:
--  * an instruction starts with its opcode fetch (cpu68 fetch_state) and ends
--    with the cycle before the next opcode fetch
--  * 'used' counts the cpu_clk cycles of the running instruction, 'need' is
--    its 6800 cycle count (table below, loaded in decode_state)
--  * when the next fetch comes too early, the fetch cycle is repeated via
--    'hold' until used = need. The bus then only shows a repeated ROM read,
--    PIA accesses are never stretched
--  * an interrupt has no decode_state, 'need' stays at 12 (6800 IRQ/NMI
--    sequence incl. the aborted fetch, like MAME/pinmame m6800)
--  * cpu68 is slower than a 6800 only for JMP ext (4 instead of 3); the excess
--    is kept as credit for the next instruction, limited to 3 cycles (a WAI
--    would otherwise give an endless credit)
--  * undefined 6800 opcodes (6801 extensions in cpu68) have 0 = no padding
--
-- Timing: cpu68 changes state and samples 'hold' on the falling clk edge.
-- This process runs on the rising edge, so it sees the state of the current
-- cycle and its 'hold' is taken over at the end of that cycle.
--
-- v 1.1 WillFA7 (11.2026): the opcode table is read unconditionally every
-- cycle into 'tab_q' so Quartus can put it into a memory block (M4K/M9K)
-- instead of ~60 LE of logic - Cyclone II did not fit otherwise (291 of 288
-- LABs). The block registers its address, so 'tab_q' is valid one cycle
-- after decode_state. 'need_eff' bridges that cycle: when the next opcode
-- fetch follows decode directly (2 cycle instructions) it compares against
-- the fresh table value. Behaviour is the same as v1.0 of WillFA11.

LIBRARY ieee;
USE ieee.std_logic_1164.all;
USE ieee.numeric_std.all;

	entity cycle_pad is
		port(
			clk		: in  std_logic;	-- cpu_clk
			rst		: in  std_logic;	-- active high, same reset as cpu68
			enable	: in  std_logic;	-- '1' = pad to 6800 cycles, '0' = cpu68 unchanged
			fetch		: in  std_logic;	-- cpu68 fetch_o
			decode	: in  std_logic;	-- cpu68 decode_o
			opcode	: in  std_logic_vector(7 downto 0);	-- cpu68 opcode_o
			hold		: out std_logic	-- to cpu68 hold
			);
	end cycle_pad;

	architecture rtl of cycle_pad is
		type cycle_table is array (0 to 255) of unsigned(3 downto 0);
		-- MC6800 cycles per opcode, 0 = not a 6800 opcode (no padding)
		constant CYC_6800 : cycle_table := (
		--  0  1  2  3  4  5  6  7  8  9  A  B  C  D  E  F
			x"0",x"2",x"0",x"0",x"0",x"0",x"2",x"2",x"4",x"4",x"2",x"2",x"2",x"2",x"2",x"2",	-- 0x  nop tap tpa inx dex clv sev clc sec cli sei
			x"2",x"2",x"0",x"0",x"0",x"0",x"2",x"2",x"0",x"2",x"0",x"2",x"0",x"0",x"0",x"0",	-- 1x  sba cba tab tba daa aba
			x"4",x"0",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",	-- 2x  branches (taken or not)
			x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"4",x"0",x"5",x"0",x"A",x"0",x"0",x"9",x"C",	-- 3x  tsx ins pul des txs psh rts rti wai swi
			x"2",x"0",x"0",x"2",x"2",x"0",x"2",x"2",x"2",x"2",x"2",x"0",x"2",x"2",x"0",x"2",	-- 4x  acca inherent
			x"2",x"0",x"0",x"2",x"2",x"0",x"2",x"2",x"2",x"2",x"2",x"0",x"2",x"2",x"0",x"2",	-- 5x  accb inherent
			x"7",x"0",x"0",x"7",x"7",x"0",x"7",x"7",x"7",x"7",x"7",x"0",x"7",x"7",x"4",x"7",	-- 6x  indexed single op, jmp 4
			x"6",x"0",x"0",x"6",x"6",x"0",x"6",x"6",x"6",x"6",x"6",x"0",x"6",x"6",x"3",x"6",	-- 7x  extended single op, jmp 3
			x"2",x"2",x"2",x"0",x"2",x"2",x"2",x"0",x"2",x"2",x"2",x"2",x"3",x"8",x"3",x"0",	-- 8x  acca immediate, cpx lds 3, bsr 8
			x"3",x"3",x"3",x"0",x"3",x"3",x"3",x"4",x"3",x"3",x"3",x"3",x"4",x"0",x"4",x"5",	-- 9x  acca direct
			x"5",x"5",x"5",x"0",x"5",x"5",x"5",x"6",x"5",x"5",x"5",x"5",x"6",x"8",x"6",x"7",	-- Ax  acca indexed, jsr 8
			x"4",x"4",x"4",x"0",x"4",x"4",x"4",x"5",x"4",x"4",x"4",x"4",x"5",x"9",x"5",x"6",	-- Bx  acca extended, jsr 9
			x"2",x"2",x"2",x"0",x"2",x"2",x"2",x"0",x"2",x"2",x"2",x"2",x"0",x"0",x"3",x"0",	-- Cx  accb immediate, ldx 3
			x"3",x"3",x"3",x"0",x"3",x"3",x"3",x"4",x"3",x"3",x"3",x"3",x"0",x"0",x"4",x"5",	-- Dx  accb direct
			x"5",x"5",x"5",x"0",x"5",x"5",x"5",x"6",x"5",x"5",x"5",x"5",x"0",x"0",x"6",x"7",	-- Ex  accb indexed
			x"4",x"4",x"4",x"0",x"4",x"4",x"4",x"5",x"4",x"4",x"4",x"4",x"0",x"0",x"5",x"6"		-- Fx  accb extended
		);
		constant CYC_INT		: natural := 12;	-- IRQ/NMI sequence of a 6800
		constant MAX_CREDIT	: natural := 3;

		signal tab_q		: unsigned(3 downto 0) := (others => '0');
		signal decode_d	: std_logic := '0';
		signal need_eff	: natural range 0 to 15;
		signal used		: natural range 0 to 31 := 0;
		signal need		: natural range 0 to 15 := 0;
		signal hold_i	: std_logic := '0';
	begin
		hold <= hold_i;

		-- table read, unconditional so it maps onto a memory block
		tab: process (clk)
		begin
			if rising_edge(clk) then
				tab_q <= CYC_6800(to_integer(unsigned(opcode)));
			end if;
		end process;

		-- 'need' of the running instruction, with the table value of the cycle
		-- right after decode_state
		need_eff <= to_integer(tab_q) when decode_d = '1' else need;

		pad: process (clk)
		begin
			if rising_edge(clk) then
				if rst = '1' or enable = '0' then
					used <= 0;
					need <= 0;
					decode_d <= '0';
					hold_i <= '0';
				else
					decode_d <= decode;
					if fetch = '1' then
						if used < need_eff then
							-- previous instruction was too short: repeat this fetch cycle
							used <= used + 1;
							need <= need_eff;
							hold_i <= '1';
						else
							-- this fetch is the first cycle of the next instruction
							if need_eff = 0 then
								used <= 1;	-- reset or not a 6800 opcode: no credit
							elsif used - need_eff > MAX_CREDIT then
								used <= 1 + MAX_CREDIT;
							else
								used <= 1 + used - need_eff;
							end if;
							need <= CYC_INT;	-- until decode: interrupt sequence
							hold_i <= '0';
						end if;
					else
						need <= need_eff;
						if used < 31 then
							used <= used + 1;
						end if;
						hold_i <= '0';
					end if;
				end if;
			end if;
		end process;
	end rtl;
