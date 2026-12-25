"""Check the actual MMIO stream against independently calculated clues."""
import subprocess
import string

cells = string.ascii_lowercase[:25]
mines = set("cjqx")
def clue(key):
    y, x = divmod(cells.index(key), 5)
    return str(sum(max(abs(i//5-y), abs(i%5-x)) <= 1
                   for i, k in enumerate(cells) if k in mines))

def run(keys, outcome):
    output = subprocess.check_output(["./obj_dir/Vcore", keys], text=True)
    lines = output.splitlines()
    assert lines[-1] == outcome, output
    return "".join(lines[-6:-1]).replace(" ", "")

won = run("CJQX" + "".join(k for k in cells if k not in mines), "MINEFIELD CLEAR")
assert won == "".join("!" if k in mines else clue(k) for k in cells)
assert run("ac", "SIGNAL LOST") == "01*de01hij11mnopqrstuvwxy"
for k in sorted(mines):
    assert run(k.upper()+k+k.upper()+k, "SIGNAL LOST") == cells.replace(k, "*")
print("PASS: win, flood reveal, marker protection and all four hazards")

# Small independent instruction streams. x1 points at the transmit port.
import struct
import tempfile

def check(words, expected, stalls=0, redirects=0, skipped=0, fault=False):
    with tempfile.NamedTemporaryFile() as rom:
        for word in [0x100b7, *words, 0x00100073]:
            rom.write(struct.pack("<I", word))
        rom.flush()
        p = subprocess.run(["./obj_dir/Vcore", "", rom.name],
                           capture_output=True, text=True)
    assert p.stdout == expected, (p.stdout, p.stderr)
    if fault:
        assert p.returncode == 1 and "Fault or timeout at PC c ins" in p.stderr, p.stderr
        return
    n = 1 + len(words) - skipped
    cycles = n + 4 + stalls + 2*redirects
    assert p.returncode == 0 and p.stderr.startswith(
        f"{n} instructions, {cycles} cycles, IPC "), p.stderr
    assert p.stderr.strip().endswith(f"stalls {stalls}, redirects {redirects}"), p.stderr

A = 0x04100113  # addi x2,x0,65
out = 0x0020a023  # sw x2,0(x1)
save = 0x10202023  # sw x2,256(x0)
load = 0x10002103  # lw x2,256(x0)
inc = 0x00110113
check([A, inc, inc, out], "C")  # newest writer wins
check([A, save, load, inc, out], "B", stalls=1)
check([A, save, load, out], "A", stalls=1)
check([A, save, load, 0x00200193, out], "A")  # immediate aliases x2
check([A, 0x00210663, out, 0x00100073, inc, out], "B", redirects=1, skipped=2)
check([A, save, load, 0x00210663, out, out, inc, out], "B",
      stalls=1, redirects=1, skipped=2)
check([A, 0x00c002ef, out, out, out], "A", redirects=1, skipped=2)
check([A, 0x01500193, 0x00018067, out, out], "A", redirects=1, skipped=1)
check([A, out, 0x0020a123, out], "A", fault=True)
check([A, out, 0xffffffff, out], "A", fault=True)
print("PASS: forwarding, interlocks, branch and jump flushes, precise traps")
