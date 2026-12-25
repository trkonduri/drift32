"""Build and run the SiFive Dhrystone 2.1 port on Drift32."""
import hashlib
from pathlib import Path
import subprocess as sp
import sys

root = Path(__file__).resolve().parent
build = root/'build45'/'dhry'
build.mkdir(exist_ok=True, parents=True)
base = 'https://raw.githubusercontent.com/sifive/benchmark-dhrystone/0ddff533cc9052c524990d5ace4560372053314b/'
def run(*args):
    sp.run(args, cwd=build, check=True)

for name, digest in {
    'dhry.h':'e99827a51a006a91fbcddc7fc44ea2303a45eddf39b1d3f887fde8306a2e2e04',
    'dhry_1.c':'18797298a8d4278ef076fdc0845ab501074bd7f2e7539541f188c951f0cfd069',
    'dhry_2.c':'7954383013caead70e8283375b249ecbaa1aaf092b526acbcac3f187a015c108',
}.items():
    src = build/(name+'.orig')
    if not src.exists():
        run('curl','-fsSL','--retry','2',base+name,'-o',src)
    if hashlib.sha256(src.read_bytes()).hexdigest()!=digest:
        sys.exit('Unexpected source hash for '+name)
    s = src.read_text()
    if name=='dhry.h':
        s=s.replace('#include <stdio.h>', 'char *strcpy(char *, const char *); int strcmp(const char *,const char *);')
    if name=='dhry_1.c':
        # Keep the original loop and procedures. Replace OS time and I/O.
        s=s[:s.index('/* variables for time measurement')]+s[s.index('main ()'):]
        s=s.replace('main ()','void play(void)').replace('extern char     *malloc ();','static Rec_Type records[2];')
        s=s.replace('(Rec_Pointer) malloc (sizeof (Rec_Type))','&records[1]',1)
        s=s.replace('(Rec_Pointer) malloc (sizeof (Rec_Type))','&records[0]',1)
        s=s[:s.index('  printf')]+'''
  Number_Of_Runs = DHRY_ITERS;
  __asm__ volatile (".word 0x12300013" ::: "memory");
'''+s[s.index('  for (Run_Index'):s.index('  /* Stop timer')]+'''
  __asm__ volatile (".word 0x45600013" ::: "memory");
  if (Int_Glob!=5 || Bool_Glob!=1 || Ch_1_Glob!='A' || Ch_2_Glob!='B' ||
      Arr_1_Glob[8]!=7 || Arr_2_Glob[8][7]!=DHRY_ITERS+10 ||
      Ptr_Glob->Ptr_Comp!=Next_Ptr_Glob || Next_Ptr_Glob->Ptr_Comp!=Next_Ptr_Glob ||
      Ptr_Glob->Discr!=0 || Next_Ptr_Glob->Discr!=0 ||
      Ptr_Glob->variant.var_1.Enum_Comp!=2 || Ptr_Glob->variant.var_1.Int_Comp!=17 ||
      Next_Ptr_Glob->variant.var_1.Enum_Comp!=1 || Next_Ptr_Glob->variant.var_1.Int_Comp!=18 ||
      strcmp(Ptr_Glob->variant.var_1.Str_Comp,"DHRYSTONE PROGRAM, SOME STRING") ||
      strcmp(Next_Ptr_Glob->variant.var_1.Str_Comp,"DHRYSTONE PROGRAM, SOME STRING") ||
      Int_1_Loc!=5 || Int_2_Loc!=13 || Int_3_Loc!=7 || Enum_Loc!=1 ||
      strcmp(Str_1_Loc,"DHRYSTONE PROGRAM, 1'ST STRING") ||
      strcmp(Str_2_Loc,"DHRYSTONE PROGRAM, 2'ND STRING"))
      __asm__ volatile ("ecall");
  *(volatile unsigned *)65536='P';
}
'''+s[s.index('\nProc_1 (Ptr_Val_Par)'):]
    (build/name).write_text(s)

(build/'strings.c').write_text("""
char *strcpy(char *dst, const char *src) {
    char *p=dst;
    while ((*p++=*src++)) {}
    return dst;
}
int strcmp(const char *a, const char *b) {
    while (*a && *a==*b) {++a; ++b;}
    return (unsigned char)*a-(unsigned char)*b;
}
""")
zig=[sys.executable,'-m','ziglang']
run(*zig,'cc','-target','riscv32-freestanding','-mcpu=generic_rv32','-std=gnu89',
    '-Wno-deprecated-non-prototype','-O2','-fno-builtin','-nostdlib','-DTIME',
    '-DDHRY_ITERS=1000','-T'+str(root/'link.ld'),root/'start.S','dhry_1.c','dhry_2.c',
    'strings.c','-o','dhry.elf')
run(*zig,'objcopy','-O','binary','dhry.elf','dhry.bin')
r=sp.run([root/'obj_dir/Vcore','','dhry.bin','activity.tcl','--region'],
         cwd=build,check=True,capture_output=True,text=True)
if r.stdout!='P':
    sys.exit('Dhrystone validation failed')
print('Dhrystone 2.1, 1000 iterations, final state PASS')
print(r.stderr.strip())
(build/'result.txt').write_text(r.stderr)
