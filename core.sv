// Five-stage RV32I. Both ports are combinational reads, no backpressure.
module core(input logic clk, reset,
  output logic [31:0] pc, input logic [31:0] ins,
  output logic [31:0] addr, wd, output logic [3:0] we,
  input logic [31:0] data, output logic mem_read, trap, retire, stall, redirect,
  output logic [31:0] wb_pc, wb_ins);
  logic [31:0] x[0:31];
  logic dv, ev, mv, wv, mfault, wfault, mwrite, wwrite;
  logic [31:0] di, dpc, ei, epc, mi, mpc, mresult, wresult, ma, mw;
  logic [3:0] mmask;
  wire [4:0] mr=mi[11:7], wr=wb_ins[11:7];
  assign trap=wv && wfault && !reset;
  assign retire=wv && !wfault && !reset;
  wire commit=retire && wwrite && wr!=0;

  // ID: bypass the simultaneous register-file write before latching operands.
  wire [4:0] s1=di[19:15], s2=di[24:20];
  wire [6:0] dop=di[6:0];
  wire uses1=dop==7'h33 || dop==7'h13 || dop==3 || dop==7'h23 ||
             dop==7'h63 || dop==7'h67;
  wire uses2=dop==7'h33 || dop==7'h23 || dop==7'h63;
  function automatic [31:0] read_reg(input [4:0] idx);
    read_reg=idx==0 ? 0 : (commit && wr==idx ? wresult : x[idx]);
  endfunction

  // EX: the newest producer wins. A dependent load gets one bubble.
  logic [31:0] ra, rb;
  wire [4:0] rd=ei[11:7];
  wire [6:0] op=ei[6:0], hi=ei[31:25];
  wire [2:0] f=ei[14:12];
  function automatic [31:0] bypass(input [4:0] idx, input [31:0] val);
    if(mv && mwrite && mr!=0 && mr==idx) bypass=mresult;
    else if(commit && wr==idx) bypass=wresult;
    else bypass=val;
  endfunction
  wire [31:0] a=bypass(ei[19:15],ra), b=bypass(ei[24:20],rb);
  wire [31:0] imm={{20{ei[31]}},ei[31:20]};
  wire [31:0] upper={ei[31:12],12'b0};
  wire [31:0] rhs=op==7'h33 ? b:imm;
  wire [31:0] ea=a+(op==7'h23 ? {imm[31:5],rd}:imm);
  logic [31:0] result, npc;
  logic writeback, take, bad;
  logic [3:0] mask;
  always_comb begin
    npc=epc+4;
    result=npc;
    writeback=1;
    mask=0;
    bad=0;
    take=0;
    case(op)
      7'h37: result=upper;
      7'h17: result=epc+upper;
      7'h6f: npc=epc+{{12{ei[31]}},ei[19:12],ei[20],ei[30:21],1'b0};
      7'h67: begin npc=ea & ~32'd1; bad=f!=0; end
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
        if(take) npc=epc+{{20{ei[31]}},ei[7],ei[30:25],ei[11:8],1'b0};
      end
      7'h13,7'h33: begin
        if(op==7'h33 || f==1 || f==5)
          bad=hi!=0 && !(hi==7'h20 && (f==5 || (op==7'h33 && f==0)));
        case(f)
          0: result=(op==7'h33 && ei[30]) ? a-rhs:a+rhs;
          1: result=a<<rhs[4:0];
          2: result={31'b0,$signed(a)<$signed(rhs)};
          3: result={31'b0,a<rhs};
          4: result=a^rhs;
          5: if(ei[30]) result=$signed(a)>>>rhs[4:0]; else result=a>>rhs[4:0];
          6: result=a|rhs;
          7: result=a&rhs;
        endcase
      end
      7'h03: case(f)
        0,4: bad=0;
        1,5: bad=ea[0];
        2: bad=|ea[1:0];
        default: bad=1;
      endcase
      7'h23: begin
        writeback=0;
        case(f)
          0: mask=4'b1<<ea[1:0];
          1: begin mask=4'b11<<ea[1:0]; bad=ea[0]; end
          2: begin mask=15; bad=|ea[1:0]; end
          default: bad=1;
        endcase
      end
      7'h0f: begin writeback=0; bad=f!=0; end // FENCE, no outstanding accesses
      default: bad=1; // includes ECALL and EBREAK
    endcase
  end
  wire fault=ev && (bad || |npc[1:0]);
  assign redirect=ev && !fault && npc!=epc+4;
  assign stall=ev && !fault && op==3 && rd!=0 && dv &&
               ((uses1 && rd==s1) || (uses2 && rd==s2));

  // MEM: expose only valid memory operations. Load data enters MEM/WB.
  assign addr=ma;
  assign wd=mw;
  wire active_mem=mv && !mfault && !reset && !trap;
  assign mem_read=active_mem && mi[6:0]==3;
  assign we=active_mem ? mmask : 0;
  wire [31:0] lane=data>>{ma[1:0],3'b0};
  logic [31:0] load_data;
  always_comb case(mi[14:12])
    0: load_data={{24{lane[7]}},lane[7:0]};
    1: load_data={{16{lane[15]}},lane[15:0]};
    4: load_data={24'b0,lane[7:0]};
    5: load_data={16'b0,lane[15:0]};
    default: load_data=data;
  endcase

  always_ff @(posedge clk) begin
    if(reset) begin
      pc<=0; dv<=0; ev<=0; mv<=0; wv<=0;
    end else if(!trap) begin
      if(commit) x[wr]<=wresult;
      wv<=mv; wfault<=mfault; wwrite<=mwrite;
      wb_pc<=mpc; wb_ins<=mi; wresult<=mem_read ? load_data : mresult;

      mv<=ev; mfault<=fault; mwrite<=writeback;
      mi<=ei; mpc<=epc; mresult<=result;
      ma<=ea; mw<=b<<{ea[1:0],3'b0}; mmask<=mask;

      // Squash younger work and let older instructions drain before trap.
      if(fault || (mv && mfault) || redirect) begin
        dv<=0; ev<=0;
        if(redirect) pc<=npc;
        if(fault) pc<=epc;
      end else if(stall) begin
        ev<=0;
      end else begin
        ev<=dv; ei<=di; epc<=dpc;
        ra<=read_reg(s1); rb<=read_reg(s2);
        dv<=1; di<=ins; dpc<=pc; pc<=pc+4;
      end
    end
  end
endmodule
