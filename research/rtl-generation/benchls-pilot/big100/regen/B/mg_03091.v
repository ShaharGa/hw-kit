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
    wire [3:0] cd = instr[11:8];
    wire mj = instr[7];
    wire sl = instr[6];
    reg cf;
    always @(*) begin
        case (cd)
            4'd0:  cf = psr[6];
            4'd1:  cf = ~psr[6];
            4'd2:  cf = psr[0];
            4'd3:  cf = ~psr[0];
            4'd4:  cf = psr[2];
            4'd5:  cf = ~psr[2];
            4'd6:  cf = psr[7];
            4'd7:  cf = ~psr[7];
            4'd8:  cf = psr[5];
            4'd9:  cf = ~psr[5];
            4'd10: cf = ~psr[2] & ~psr[6];
            4'd11: cf = psr[2] | psr[6];
            4'd12: cf = ~psr[7] & ~psr[6];
            4'd13: cf = psr[6] | psr[7];
            4'd14: cf = 1'b1;
            default: cf = 1'b0;
        endcase
    end
    always @(*) begin
        ext_signed = 1'b0; bSelect = 1'b0; shftSelect = 1'b0; aluSelect = 1'b0;
        wregSelect = 2'd0; jmp = 1'b0; branch = 1'b0; rwren = 1'b0; dwren = 1'b0;
        case (op)
            4'd0: begin bSelect = 1'b1; wregSelect = 2'd2; rwren = 1'b1; end
            4'd4: begin
                if (mj & sl) jmp = cf;
                else if (mj) begin jmp = 1'b1; rwren = 1'b1; wregSelect = 2'd1; end
                else if (sl) dwren = 1'b1;
                else rwren = 1'b1;
            end
            4'd12: branch = cf;
            4'd8: begin rwren = 1'b1; wregSelect = 2'd3; shftSelect = ~sl; end
            4'd5, 4'd9, 4'd11: begin rwren = 1'b1; wregSelect = 2'd2; aluSelect = 1'b1; ext_signed = 1'b1; end
            4'd1, 4'd2, 4'd3, 4'd13, 4'd15: begin rwren = 1'b1; wregSelect = 2'd2; aluSelect = 1'b1; end
            default: ;
        endcase
    end
endmodule
