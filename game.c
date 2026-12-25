// Drift32 Minefield. Lowercase opens a sector, uppercase toggles a marker.
#define TX (*(volatile unsigned *)0x10000)
#define RX (*(volatile unsigned *)0x10004)
static unsigned char state[25];
static void say(const char *s){ while(*s) TX=*s++; }
static int hazard(int i){ return i==2 || i==9 || i==16 || i==23; }
static int near(int i,int j){
    int r=i/5-j/5, c=i%5-j%5;
    return r>=-1 && r<=1 && c>=-1 && c<=1;
}
static int count(int i){
    int n=0;
    for(int j=0;j<25;j++) if(hazard(j) && near(i,j)) n++;
    return n;
}
static void board(void){
    for(int i=0;i<25;i++){
        TX=state[i] ? state[i] : 'a'+i;
        TX=i%5==4 ? '\n':' ';
    }
}
void play(void){
    say("DRIFT32 MINEFIELD / 4 hazards\n");
    int left=21;
    while(left){
        board();
        int k=RX;
        if(k>='A' && k<='Y'){
            int i=k-'A';
            if(state[i]=='!') state[i]=0;
            else if(!state[i]) state[i]='!';
            continue;
        }
        int i=k-'a';
        if(i<0 || i>=25 || state[i]) continue;
        if(hazard(i)){ state[i]='*'; board(); say("SIGNAL LOST\n"); return; }
        state[i]='0'+count(i);
        left--;
        int changed;
        do {
            changed=0;
            for(int j=0;j<25;j++) if(state[j]=='0')
                for(int t=0;t<25;t++) if(!state[t] && near(j,t)){
                    state[t]='0'+count(t);
                    left--; changed=1;
                }
        } while(changed);
    }
    board(); say("MINEFIELD CLEAR\n");
}
