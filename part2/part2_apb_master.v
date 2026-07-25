// =====================================================================
// PART 2 - APB MASTER (this is the RTL / DUT for Part 2)
// Simple command interface: give it start/wr_en/addr/wdata,
// it drives the real APB protocol and reports done + rdata + slverr.
// =====================================================================

module apb_master (
    input             PCLK,
    input             PRESETn,

    // simple "command" interface driven by the testbench
    input             start,
    input             wr_en,      // 1 = write, 0 = read
    input      [3:0]  addr_in,
    input      [31:0] wdata_in,
    output reg        done,
    output reg [31:0] rdata_out,
    output reg        slverr_out,

    // real APB bus, goes out to the (testbench) slave
    output reg        PSEL,
    output reg        PENABLE,
    output reg        PWRITE,
    output reg [3:0]  PADDR,
    output reg [31:0] PWDATA,
    input      [31:0] PRDATA,
    input             PREADY,
    input             PSLVERR
);

    localparam IDLE   = 2'b00;
    localparam SETUP  = 2'b01;
    localparam ACCESS = 2'b10;

    reg [1:0] state;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            state      <= IDLE;
            PSEL       <= 1'b0;
            PENABLE    <= 1'b0;
            PWRITE     <= 1'b0;
            PADDR      <= 4'd0;
            PWDATA     <= 32'd0;
            done       <= 1'b0;
            rdata_out  <= 32'd0;
            slverr_out <= 1'b0;
        end
        else begin
            case (state)

                IDLE: begin
                    done <= 1'b0;
                    if (start == 1'b1) begin
                        // Setup phase: latch the command, assert PSEL only
                        PADDR   <= addr_in;
                        PWDATA  <= wdata_in;
                        PWRITE  <= wr_en;
                        PSEL    <= 1'b1;
                        PENABLE <= 1'b0;
                        state   <= ACCESS;
                    end
                end

                ACCESS: begin
                    // First cycle in this state: turn on PENABLE (access phase)
                    if (PENABLE == 1'b0) begin
                        PENABLE <= 1'b1;
                    end
                    else if (PREADY == 1'b1) begin
                        // Transaction completes this cycle
                        if (PWRITE == 1'b0)
                            rdata_out <= PRDATA;

                        slverr_out <= PSLVERR;
                        done       <= 1'b1;

                        PSEL    <= 1'b0;
                        PENABLE <= 1'b0;
                        state   <= IDLE;
                    end
                    // else: PREADY still 0, just wait (slave inserting wait states)
                end

                default: state <= IDLE;

            endcase
        end
    end

endmodule
