#include "Vcore.h"
#include <fstream>
#include <iostream>
#include <cstdint>
int main(int argc,char**argv){
    uint32_t ram[16384]={};
    std::ifstream file(argc>2?argv[2]:"game.bin",std::ios::binary);
    if(!file || !file.read((char*)ram,sizeof ram).gcount()) return 2;
    Vcore cpu;
    auto tick=[&]{cpu.clk=1; cpu.eval(); cpu.clk=0; cpu.eval();};
    cpu.reset=1; tick(); cpu.reset=0;
    std::string moves=argc>1?argv[1]:"";
    size_t index=0;
    // Optional settled input activity for OpenSTA. Exclude reset and EBREAK.
    unsigned ones[64]={}, changes[64]={};
    uint64_t previous=0;
    unsigned retired=0, stalls=0, redirects=0;
    const bool region=argc>4 && std::string(argv[4])=="--region";
    bool measuring=!region, finished=false;
    unsigned cycle=0;
    for(unsigned elapsed=0;elapsed<10000000;elapsed++){
        cpu.ins=cpu.pc<sizeof ram ? ram[cpu.pc/4] : 0; cpu.eval();
        unsigned address=cpu.addr;
        bool load=cpu.mem_read;
        if(cpu.trap){
            if(cpu.wb_ins==0x00100073){
                if(region && (!finished || !retired)) return 5;
                if(argc>3 && cycle>1){
                    std::ofstream tcl(argv[3]);
                    for(int bit=0;bit<64;++bit){
                        tcl<<"set_power_activity -input_ports [get_ports {"
                           <<(bit<32?"ins":"data")<<"["<<bit%32<<"]}] -activity "
                           <<double(changes[bit])/(cycle-1)<<" -duty "
                           <<double(ones[bit])/cycle<<"\n";
                    }
                    if(!tcl) return 4;
                }
                std::cerr<<retired<<" instructions, "<<cycle<<" cycles, IPC "<<(cycle ? double(retired)/cycle : 0)<<", stalls "<<stalls<<", redirects "<<redirects<<"\n"; return 0;
            }
            break;
        }
        if(load && address==65540){
            char key;
            if(argc>1){
                if(index==moves.size()) return 3;
                key=moves[index++];
            }else if(!(std::cin>>key)) return 3;
            cpu.data=key;
        }else if(cpu.we && address==65536){
            std::cout<<char(cpu.wd)<<std::flush;
        }else if(address<sizeof ram){
            auto &word=ram[address/4];
            cpu.data=word;
            for(int i=0;i<4;i++) if(cpu.we&(1<<i)){
                unsigned mask=255u<<(8*i);
                word=(word&~mask)|(cpu.wd&mask);
            }
        }else if(load || cpu.we) break;
        cpu.eval();
        // Markers are distinct ADDI x0,x0,imm hints. Exclude both.
        bool begin=region && cpu.retire && cpu.wb_ins==0x12300013;
        if(region && cpu.retire && cpu.wb_ins==0x45600013){
            if(!measuring) return 5;
            measuring=false;
            finished=true;
        }
        if(measuring && argc>3){
            uint64_t sample=cpu.ins | (uint64_t(cpu.data)<<32);
            for(int bit=0;bit<64;++bit){
                ones[bit]+=(sample>>bit)&1;
                if(cycle) changes[bit]+=((sample^previous)>>bit)&1;
            }
            previous=sample;
        }
        if(measuring){
            ++cycle;
            retired+=cpu.retire; stalls+=cpu.stall; redirects+=cpu.redirect;
        }
        if(begin){
            if(measuring || finished) return 5;
            measuring=true;
        }
        tick();
    }
    std::cerr<<"Fault or timeout at PC "<<std::hex<<cpu.wb_pc<<" ins "<<cpu.wb_ins<<"\n";
    return 1;
}
