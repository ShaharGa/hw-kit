module prio_encode (
    input  wire [5:0] reqs,
    output reg  [2:0] out
);
    always @(*) begin
        if (reqs[0]) out = 3'd1;
        else if (reqs[1]) out = 3'd2;
        else if (reqs[2]) out = 3'd3;
        else if (reqs[3]) out = 3'd4;
        else if (reqs[4]) out = 3'd5;
        else if (reqs[5]) out = 3'd6;
        else out = 3'd0;
    end
endmodule
