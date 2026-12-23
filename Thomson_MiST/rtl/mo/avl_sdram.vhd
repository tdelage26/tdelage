LIBRARY IEEE;
USE IEEE.std_logic_1164.ALL;
USE IEEE.numeric_std.ALL;

ENTITY avl_sdram IS
  PORT (
    avl_address       : IN  unsigned(28 DOWNTO 0);
    avl_read          : IN  std_logic;
    avl_readdata      : OUT std_logic_vector(63 DOWNTO 0);
    avl_readdatavalid : OUT std_logic;
    avl_write         : IN  std_logic;
    avl_writedata     : IN  std_logic_vector(63 DOWNTO 0);
    avl_byteenable    : IN  std_logic_vector(7 DOWNTO 0);
    avl_waitrequest   : OUT std_logic;

    ext_req           : OUT std_logic;
    ext_ack           : IN  std_logic;
    ext_wr            : OUT std_logic;
    ext_be            : OUT std_logic_vector(1 DOWNTO 0);
    ext_a             : OUT unsigned(24 DOWNTO 1);
    ext_dw            : OUT std_logic_vector(15 DOWNTO 0);
    ext_dr            : IN  std_logic_vector(15 DOWNTO 0);

    clk               : IN  std_logic;
    reset_n           : IN  std_logic
    );
END ENTITY avl_sdram;

ARCHITECTURE rtl OF avl_sdram IS
  TYPE enum_state IS (sIDLE,sWRITE,sREAD,sDONE);
  SIGNAL state : enum_state;

  SIGNAL cnt   : unsigned(1 DOWNTO 0);
  SIGNAL adrs  : unsigned(24 DOWNTO 3);
  SIGNAL wdata : std_logic_vector(63 DOWNTO 0);
  SIGNAL wbe   : std_logic_vector(7 DOWNTO 0);
  SIGNAL rdata : std_logic_vector(63 DOWNTO 0);

  SIGNAL tag       : unsigned(24 DOWNTO 3);
  SIGNAL tag_valid : std_logic;

  SIGNAL map_a    : unsigned(24 DOWNTO 3);
  SIGNAL overflow : std_logic;
BEGIN

  Decode:PROCESS(avl_address) IS
  BEGIN
    IF avl_address(24)='1' THEN
      map_a    <= "01" & avl_address(19 DOWNTO 0);
      overflow <= '0';
    ELSE
      map_a    <= '1' & avl_address(20 DOWNTO 0);
      overflow <= avl_address(23) OR avl_address(22) OR avl_address(21);
    END IF;
  END PROCESS Decode;

  avl_waitrequest <= '0' WHEN state=sIDLE ELSE '1';
  avl_readdata    <= rdata;

  ext_req <= '1' WHEN state=sREAD OR (state=sWRITE AND wbe(1 DOWNTO 0)/="00") ELSE '0';
  ext_wr  <= '1' WHEN state=sWRITE ELSE '0';
  ext_be  <= wbe(1 DOWNTO 0) WHEN state=sWRITE ELSE "11";
  ext_dw  <= wdata(15 DOWNTO 0);
  ext_a   <= adrs & cnt;

  PROCESS(clk) IS
  BEGIN
    IF rising_edge(clk) THEN
      avl_readdatavalid <= '0';

      CASE state IS
        WHEN sIDLE =>
          cnt   <= "00";
          IF avl_write='1' OR avl_read='1' THEN
            adrs  <= map_a;
            wdata <= avl_writedata;
            wbe   <= avl_byteenable;
          END IF;
          IF avl_write='1' THEN
            IF overflow='0' THEN
              state <= sWRITE;
            END IF;
            IF tag=map_a THEN
              tag_valid <= '0';
            END IF;
          ELSIF avl_read='1' THEN
            IF tag=map_a AND tag_valid='1' THEN
              state <= sDONE;
            ELSE
              tag       <= map_a;
              tag_valid <= '1';
              state     <= sREAD;
            END IF;
          END IF;

        WHEN sWRITE =>
          IF ext_ack='1' OR wbe(1 DOWNTO 0)="00" THEN
            wdata <= x"0000" & wdata(63 DOWNTO 16);
            wbe   <= "00" & wbe(7 DOWNTO 2);
            cnt   <= cnt + 1;
            IF cnt="11" THEN
              state <= sIDLE;
            END IF;
          END IF;

        WHEN sREAD =>
          IF ext_ack='1' THEN
            rdata <= ext_dr & rdata(63 DOWNTO 16);
            cnt   <= cnt + 1;
            IF cnt="11" THEN
              state <= sDONE;
            END IF;
          END IF;

        WHEN sDONE =>
          avl_readdatavalid <= '1';
          state <= sIDLE;

      END CASE;

      IF reset_n='0' THEN
        state     <= sIDLE;
        tag_valid <= '0';
      END IF;
    END IF;
  END PROCESS;

END ARCHITECTURE rtl;
