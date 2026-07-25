// =====================================================================
// PART 1 - APB SLAVE (this is the RTL / DUT for Part 1)
// 4-bit address, 32-bit data, variable wait states, PSLVERR for addr>=4
// =====================================================================

module apb_slave (
    input             PCLK,
    input             PRESETn,
    input             PSEL,
    input             PENABLE,
    input             PWRITE,
    input      [3:0]  PADDR,
    input      [31:0] PWDATA,
    output reg [31:0] PRDATA,
    output reg        PREADY,
    output reg        PSLVERR
);

    // 16 locations x 32-bit memory (4-bit address = 16 words)
    reg [31:0] mem [0:15];

    // Simple state machine: IDLE -> ACCESS -> IDLE
    localparam IDLE   = 1'b0;
    localparam ACCESS = 1'b1;

    reg       state;
    integer   wait_count;   // how many wait cycles we have done so far
    integer   wait_target;  // how many wait cycles this transaction needs
    reg [1:0] wait_gen;     // rotates 0,1,2,3,0,1,2... -> gives "variable" wait states

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            state      <= IDLE;
            PREADY     <= 1'b0;
            PSLVERR    <= 1'b0;
            wait_count <= 0;
            wait_gen   <= 2'd0;
        end
        else begin
            case (state)

                IDLE: begin
                    PREADY  <= 1'b0;
                    PSLVERR <= 1'b0;

                    if (PSEL == 1'b1 && PENABLE == 1'b0) begin
                        // Setup phase seen -> next transaction starting
                        state       <= ACCESS;
                        wait_count  <= 0;
                        wait_target <= wait_gen;      // assign this transaction's wait states
                        wait_gen    <= wait_gen + 1;  // next transaction gets a different value
                    end
                end

                ACCESS: begin
                    if (PSEL == 1'b1 && PENABLE == 1'b1) begin
                        if (wait_count < wait_target) begin
                            // Still inserting wait states
                            PREADY     <= 1'b0;
                            wait_count <= wait_count + 1;
                        end
                        else begin
                            // Finish the transaction this cycle
                            PREADY <= 1'b1;

                            if (PADDR >= 4'd4)
                                PSLVERR <= 1'b1;   // extra credit: error for addr >= 4
                            else
                                PSLVERR <= 1'b0;

                            if (PWRITE == 1'b1)
                                mem[PADDR] <= PWDATA;
                            else
                                PRDATA <= mem[PADDR];

                            state <= IDLE;
                        end
                    end
                end

                default: state <= IDLE;

            endcase
        end
    end

endmodule
