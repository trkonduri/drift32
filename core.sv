// Harvard ports, zero wait states. Data reads return the containing word.
module core(input logic clk, reset,
  output logic [31:0] pc, input logic [31:0] ins,
  output logic [31:0] addr, wd, output logic [3:0] we,
  input logic [31:0] data, output logic trap);
  logic [31:0] x[0:31];
  wire [4:0] rd=ins[11:7], rs=ins[19:15], rt=ins[24:20];
  wire [31:0] a=rs==0 ? 0:x[rs], b=rt==0 ? 0:x[rt];
  wire [2:0] f=ins[14:12];
  wire [6:0] op=ins[6:0], hi=ins[31:25];
  wire [31:0] imm={{20{ins[31]}},ins[31:20]};
  wire [31:0] upper={ins[31:12],12'b0};
  wire [31:0] rhs=op==7'h33 ? b:imm;
  assign addr=a+(op==7'h23 ? {imm[31:5],rd}:imm);
  wire [4:0] shift={addr[1:0],3'b0};
  wire [31:0] lane=data>>shift;
  assign wd=b<<shift;
  logic [31:0] result, npc;
  logic writeback, take, bad;
  logic [3:0] mask;
  always_comb begin
    npc=pc+4;
    result=npc;
    writeback=1;
    mask=0;
    bad=0;
    take=0;
    case(op)
      7'h37: result=upper;
      7'h17: result=pc+upper;
      7'h6f: npc=pc+{{12{ins[31]}},ins[19:12],ins[20],ins[30:21],1'b0};
      7'h67: begin npc=addr & ~32'd1; bad=f!=0; end
      7'h63: begin
        writeback=0;
        case(f)
          0: take=a==b;
          1: take=a!=b;
          4: take=$signed(a)<$signed(b);
          5: take=$signed(a)>=$signed(b);
          6: take=a<b;
          7: take=a>=b;
          default: bad=1;
        endcase
        if(take) npc=pc+{{20{ins[31]}},ins[7],ins[30:25],ins[11:8],1'b0};
      end
      7'h13,7'h33: begin
        if(op==7'h33 || f==1 || f==5)
          bad=hi!=0 && !(hi==7'h20 && (f==5 || (op==7'h33 && f==0)));
        case(f)
          0: result=(op==7'h33 && ins[30]) ? a-rhs:a+rhs;
          1: result=a<<rhs[4:0];
          2: result={31'b0,$signed(a)<$signed(rhs)};
          3: result={31'b0,a<rhs};
          4: result=a^rhs;
          5: if(ins[30]) result=$signed(a)>>>rhs[4:0]; else result=a>>rhs[4:0];
          6: result=a|rhs;
          7: result=a&rhs;
        endcase
      end
      7'h03: case(f)
        0: result={{24{lane[7]}},lane[7:0]};
        1: begin result={{16{lane[15]}},lane[15:0]}; bad=addr[0]; end
        2: begin result=data; bad=|addr[1:0]; end
        4: result={24'b0,lane[7:0]};
        5: begin result={16'b0,lane[15:0]}; bad=addr[0]; end
        default: bad=1;
      endcase
      7'h23: begin
        writeback=0;
        case(f)
          0: mask=4'b1<<addr[1:0];
          1: begin mask=4'b11<<addr[1:0]; bad=addr[0]; end
          2: begin mask=15; bad=|addr[1:0]; end
          default: bad=1;
        endcase
      end
      7'h0f: begin writeback=0; bad=f!=0; end // FENCE, no outstanding accesses
      default: bad=1; // includes ECALL and EBREAK
    endcase
    trap=bad || |npc[1:0];
    we=(reset || trap) ? 0:mask;
  end
  always_ff @(posedge clk)
    if(reset) pc<=0;
    else if(!trap) begin
      pc<=npc;
      if(writeback && rd!=0) x[rd]<=result;
    end
endmodule
