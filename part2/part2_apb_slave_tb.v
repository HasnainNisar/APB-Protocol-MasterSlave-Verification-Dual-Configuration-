// =====================================================================
// PART 2 - TESTBENCH (this is the APB SLAVE, written behaviorally here)
// Instantiates apb_master (the RTL DUT) from part2_apb_master.v
// Drives write-then-read for the same address, addr = 0 .. 15
// =====================================================================

`timescale 1ns/1ps

module testbench;

    reg         PCLK;
    reg         PRESETn;

    // command interface to the DUT master
    reg         start;
    reg         wr_en;
    reg  [3:0]  addr_in;
    reg  [31:0] wdata_in;
    wire        done;
    wire [31:0] rdata_out;
    wire        slverr_out;

    // real APB bus between DUT master and this behavioral slave
    wire        PSEL;
    wire        PENABLE;
    wire        PWRITE;
    wire [3:0]  PADDR;
    wire [31:0] PWDATA;
    reg  [31:0] PRDATA;
    reg         PREADY;
    reg         PSLVERR;

    integer     i;

    // DUT = the APB master RTL
    apb_master dut (
        .PCLK       (PCLK),
        .PRESETn    (PRESETn),
        .start      (start),
        .wr_en      (wr_en),
        .addr_in    (addr_in),
        .wdata_in   (wdata_in),
        .done       (done),
        .rdata_out  (rdata_out),
        .slverr_out (slverr_out),
        .PSEL       (PSEL),
        .PENABLE    (PENABLE),
        .PWRITE     (PWRITE),
        .PADDR      (PADDR),
        .PWDATA     (PWDATA),
        .PRDATA     (PRDATA),
        .PREADY     (PREADY),
        .PSLVERR    (PSLVERR)
    );

    // Clock: 10ns period
    initial PCLK = 0;
    always #5 PCLK = ~PCLK;

    // Reset
    initial begin
        PRESETn  = 0;
        start    = 0;
        wr_en    = 0;
        addr_in  = 0;
        wdata_in = 0;
        #20;
        PRESETn = 1;
    end

    // ---------------- BEHAVIORAL APB SLAVE (memory + variable wait) ----------------

    reg [31:0] mem [0:15];

    localparam S_IDLE   = 1'b0;
    localparam S_ACCESS = 1'b1;

    reg       s_state;
    integer   wait_count;
    integer   wait_target;
    reg [1:0] wait_gen;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            s_state    <= S_IDLE;
            PREADY     <= 1'b0;
            PSLVERR    <= 1'b0;
            wait_count <= 0;
            wait_gen   <= 2'd0;
        end
        else begin
            case (s_state)

                S_IDLE: begin
                    PREADY  <= 1'b0;
                    PSLVERR <= 1'b0;

                    if (PSEL == 1'b1 && PENABLE == 1'b0) begin
                        s_state     <= S_ACCESS;
                        wait_count  <= 0;
                        wait_target <= wait_gen;
                        wait_gen    <= wait_gen + 1; // rotates -> "variable" wait states
                    end
                end

                S_ACCESS: begin
                    if (PSEL == 1'b1 && PENABLE == 1'b1) begin
                        if (wait_count < wait_target) begin
                            PREADY     <= 1'b0;
                            wait_count <= wait_count + 1;
                        end
                        else begin
                            PREADY <= 1'b1;

                            if (PADDR >= 4'd4)
                                PSLVERR <= 1'b1;   // extra credit: error for addr >= 4
                            else
                                PSLVERR <= 1'b0;

                            if (PWRITE == 1'b1)
                                mem[PADDR] <= PWDATA;
                            else
                                PRDATA <= mem[PADDR];

                            s_state <= S_IDLE;
                        end
                    end
                end

                default: s_state <= S_IDLE;

            endcase
        end
    end

    // ---------------- STIMULUS: drive the master's command interface ----------------

    task do_write(input [3:0] addr, input [31:0] data);
        begin
            @(posedge PCLK);
            start    = 1'b1;
            wr_en    = 1'b1;
            addr_in  = addr;
            wdata_in = data;

            @(posedge PCLK);
            start = 1'b0;

            while (done == 1'b0)
                @(posedge PCLK);

            $display("[%0t] WRITE addr=%0d data=%0d PSLVERR=%0b",
                       $time, addr, data, slverr_out);
        end
    endtask

    task do_read(input [3:0] addr, input [31:0] expected);
        begin
            @(posedge PCLK);
            start    = 1'b1;
            wr_en    = 1'b0;
            addr_in  = addr;

            @(posedge PCLK);
            start = 1'b0;

            while (done == 1'b0)
                @(posedge PCLK);

            if (slverr_out == 1'b0 && rdata_out !== expected)
                $display("[%0t] READ  addr=%0d data=%0d PSLVERR=%0b  *** MISMATCH, expected=%0d ***",
                           $time, addr, rdata_out, slverr_out, expected);
            else
                $display("[%0t] READ  addr=%0d data=%0d PSLVERR=%0b  OK",
                           $time, addr, rdata_out, slverr_out, expected);
        end
    endtask

    initial begin
        @(posedge PRESETn);
        @(posedge PCLK);

        for (i = 0; i < 16; i = i + 1) begin
            do_write(i[3:0], i * 100);
            do_read (i[3:0], i * 100);
        end

        #20;
        $display("Simulation finished.");
        $finish;
    end

endmodule
