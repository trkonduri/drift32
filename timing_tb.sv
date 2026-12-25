// Seven-instruction forwarding waveform. Sample immediately before each rising edge.
module timing_tb;
  logic clk=0, reset=1;
  wire [31:0] pc, addr, wd, wb_pc, wb_ins;
  wire [3:0] we;
  wire mem_read, trap, retire, stall, redirect;
  logic [31:0] ins;
  wire [31:0] data=addr==128 ? 32'd25 : 0;
  core dut(.*);
  always #5 clk=~clk;
  always_comb case(pc)
     0: ins=32'h00500093; // addi x1,x0,5
     4: ins=32'h00700113; // addi x2,x0,7
     8: ins=32'h002081b3; // add  x3,x1,x2
    12: ins=32'h00308233; // add  x4,x1,x3
    16: ins=32'h08002283; // lw   x5,128(x0)
    20: ins=32'h00428333; // add  x6,x5,x4
    24: ins=32'h08602223; // sw   x6,132(x0)
    default: ins=32'h00100073; // ebreak
  endcase

  function automatic integer tag(input logic valid, input logic [31:0] ip);
    return valid && ip<28 ? 1+(ip>>2) : 0;
  endfunction
  initial begin
    $dumpfile("timing.vcd");
    $dumpvars(0,timing_tb);
    @(negedge clk);
    reset=0;
    $display("C  IF ID EX MEM WB stall   (0 = outside the seven-instruction window)");
    for(int c=1;c<=12;c++) begin
      @(posedge clk);
      $display("%2d  %0d  %0d  %0d   %0d  %0d   %b",c,tag(1,pc),tag(dut.dv,dut.dpc),
        tag(dut.ev,dut.epc),tag(dut.mv,dut.mpc),tag(dut.wv,wb_pc),stall);
      assert(!trap && !redirect && stall==(c==7));
      assert(retire==((c>=5)&&(c!=10)));
      assert(mem_read==(c==8));
      assert(we==((c==11)?4'hf:4'h0));
      case(c)
        5: assert(dut.a==5 && dut.b==7 && dut.result==12 && dut.mr==2 && dut.wr==1);
        6: assert(dut.ra==5 && dut.b==12 && dut.result==17);
        8: assert(!dut.ev && dut.dpc==20 && pc==24 && data==25);
        9: assert(dut.a==25 && dut.rb==17 && dut.result==42);
        10: assert(dut.b==42 && dut.mr==6);
        11: assert(addr==132 && wd==42);
        12: assert(wb_pc==24 && dut.x[6]==42);
        default: ;
      endcase
    end
    $display("PASS: 7 instructions, 12 cycles, 1 stall, RAM write 42");
    $finish;
  end
endmodule
