// =====================================================================
// PART 1 - TESTBENCH (this is the APB MASTER, written as tasks here)
// Drives write-then-read for the same address, addr = 0 .. 15
// Instantiates apb_slave (the RTL DUT) from part1_apb_slave.v
// =====================================================================

`timescale 1ns/1ps

module testbench;

    reg         PCLK;
    reg         PRESETn;
    reg         PSEL;
    reg         PENABLE;
    reg         PWRITE;
    reg  [3:0]  PADDR;
    reg  [31:0] PWDATA;
    wire [31:0] PRDATA;
    wire        PREADY;
    wire        PSLVERR;

    integer     i;

    // DUT = the APB slave RTL
    apb_slave dut (
        .PCLK    (PCLK),
        .PRESETn (PRESETn),
        .PSEL    (PSEL),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PADDR   (PADDR),
        .PWDATA  (PWDATA),
        .PRDATA  (PRDATA),
        .PREADY  (PREADY),
        .PSLVERR (PSLVERR)
    );

    // Clock: 10ns period
    initial PCLK = 0;
    always #5 PCLK = ~PCLK;

    // Reset
    initial begin
        PRESETn = 0;
        PSEL    = 0;
        PENABLE = 0;
        PWRITE  = 0;
        PADDR   = 0;
        PWDATA  = 0;
        #20;
        PRESETn = 1;
    end

    // ---------------- APB MASTER TASKS ----------------

    task apb_write(input [3:0] addr, input [31:0] data);
        begin
            @(posedge PCLK);
            PADDR   = addr;
            PWDATA  = data;
            PWRITE  = 1'b1;
            PSEL    = 1'b1;
            PENABLE = 1'b0;

            @(posedge PCLK);
            PENABLE = 1'b1;

            while (PREADY == 1'b0)
                @(posedge PCLK);

            $display("[%0t] WRITE addr=%0d data=%0d PSLVERR=%0b",
                       $time, addr, data, PSLVERR);

            PSEL    = 1'b0;
            PENABLE = 1'b0;
            PWRITE  = 1'b0;
        end
    endtask

    task apb_read(input [3:0] addr, input [31:0] expected);
        begin
            @(posedge PCLK);
            PADDR   = addr;
            PWRITE  = 1'b0;
            PSEL    = 1'b1;
            PENABLE = 1'b0;

            @(posedge PCLK);
            PENABLE = 1'b1;

            while (PREADY == 1'b0)
                @(posedge PCLK);

            if (PSLVERR == 1'b0 && PRDATA !== expected)
                $display("[%0t] READ  addr=%0d data=%0d PSLVERR=%0b  *** MISMATCH, expected=%0d ***",
                           $time, addr, PRDATA, PSLVERR, expected);
            else
                $display("[%0t] READ  addr=%0d data=%0d PSLVERR=%0b  OK",
                           $time, addr, PRDATA, PSLVERR);

            PSEL    = 1'b0;
            PENABLE = 1'b0;
        end
    endtask

    // ---------------- STIMULUS ----------------

    initial begin
        @(posedge PRESETn);
        @(posedge PCLK);

        for (i = 0; i < 16; i = i + 1) begin
            apb_write(i[3:0], i * 100);   // write value i*100 into address i
            apb_read (i[3:0], i * 100);   // read it back and check
        end

        #20;
        $display("Simulation finished.");
        $finish;
    end

endmodule
