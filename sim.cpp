#include "Vcore.h"
#include <fstream>
#include <iostream>
#include <cstdint>
int main(int argc,char**argv){
    uint32_t ram[16384]={};
    std::ifstream file("game.bin",std::ios::binary);
    if(!file || !file.read((char*)ram,sizeof ram).gcount()) return 2;
    Vcore cpu;
    auto tick=[&]{cpu.clk=1; cpu.eval(); cpu.clk=0; cpu.eval();};
    cpu.reset=1; tick(); cpu.reset=0;
    std::string moves=argc>1?argv[1]:"";
    size_t index=0;
    unsigned retired=0;
    for(unsigned cycle=0;cycle<5000000;cycle++){
        if(cpu.pc>=sizeof ram) break;
        cpu.ins=ram[cpu.pc/4]; cpu.eval();
        unsigned address=cpu.addr;
        bool load=(cpu.ins&127)==3;
        if(cpu.trap){
            if(cpu.ins==0x00100073){
                std::cerr<<retired<<" instructions, "<<cycle<<" cycles, IPC "<<(cycle ? double(retired)/cycle : 0)<<"\n"; return 0;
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
        cpu.eval(); tick(); ++retired;
    }
    std::cerr<<"Fault or timeout at PC "<<std::hex<<cpu.pc<<" ins "<<cpu.ins<<"\n";
    return 1;
}
