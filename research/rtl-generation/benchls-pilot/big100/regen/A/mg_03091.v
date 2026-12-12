module mg_03091 (
    input  wire [15:0] instr,
    input  wire [15:0] psr,
    output reg         ext_signed,
    output reg         bSelect,
    output reg         shftSelect,
    output reg         aluSelect,
    output reg  [1:0]  wregSelect,
    output reg         jmp,
    output reg         branch,
    output reg         rwren,
    output reg         dwren
);
    wire [3:0] op = instr[15:12];
    wire [3:0] cc = instr[11:8];
    wire sl = instr[6];
    wire mj = instr[7];
    reg cond;
    always @* begin
        case (cc)
            4'd0: cond = psr[6];
            4'd1: cond = ~psr[6];
            4'd2: cond = psr[0];
            4'd3: cond = ~psr[0];
            4'd4: cond = psr[2];
            4'd5: cond = ~psr[2];
            4'd6: cond = psr[7];
            4'd7: cond = ~psr[7];
            4'd8: cond = psr[5];
            4'd9: cond = ~psr[5];
            4'd10: cond = ~psr[2] & ~psr[6];
            4'd11: cond = psr[2] | psr[6];
            4'd12: cond = ~psr[7] & ~psr[6];
            4'd13: cond = psr[6] | psr[7];
            4'd14: cond = 1'b1;
            default: cond = 1'b0;
        endcase
    end
    always @* begin
        ext_signed = 0; bSelect = 0; shftSelect = 0; aluSelect = 0;
        wregSelect = 2'd0; jmp = 0; branch = 0; rwren = 0; dwren = 0;
        case (op)
            4'd0: begin bSelect = 1; wregSelect = 2'd2; rwren = 1; end
            4'd4: begin
                if (mj) begin
                    if (sl) jmp = cond;
                    else begin jmp = 1; rwren = 1; wregSelect = 2'd1; end
                end else begin
                    if (sl) dwren = 1;
                    else begin rwren = 1; wregSelect = 2'd0; end
                end
            end
            4'd12: branch = cond;
            4'd8: begin rwren = 1; wregSelect = 2'd3; shftSelect = ~sl; end
            4'd5, 4'd9, 4'd11: begin rwren = 1; wregSelect = 2'd2; aluSelect = 1; ext_signed = 1; end
            4'd1, 4'd2, 4'd3, 4'd13, 4'd15: begin rwren = 1; wregSelect = 2'd2; aluSelect = 1; ext_signed = 0; end
            default: ;
        endcase
    end
endmodule
