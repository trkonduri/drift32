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
