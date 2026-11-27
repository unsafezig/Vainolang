#!/usr/bin/env python3
"""Rewrite @divCeil(a, b) call sites for the bootstrap rung.

The rung is a throwaway copy of this tree built by the stock Zig 0.16
bootstrap compiler, which predates A-1 and rejects @divCeil at Sema.
The @divCeil *implementation* stays intact, so the rung compiler knows
the builtin; only its own call sites use the pre-A-1 arithmetic form.
The shipped compiler is built from the unmodified tree by the rung.

Integer sites: (a + b - 1) / b
Float sites:   @ceil(a / b)   (A-1 lowering helpers in Sema/arith.zig)
Comment text is left untouched.
"""
import os
import sys

FLOAT_SITES = {
    ("src/Sema/arith.zig", 2197), ("src/Sema/arith.zig", 2198),
    ("src/Sema/arith.zig", 2199), ("src/Sema/arith.zig", 2200),
    ("src/Sema/arith.zig", 2201),
}


def split_args(s):
    depth = 0
    parts, cur = [], []
    for ch in s:
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append("".join(cur).strip())
            cur = []
        else:
            cur.append(ch)
    if cur:
        parts.append("".join(cur).strip())
    return parts


def rewrite(path, relpath):
    with open(path, "r", encoding="utf-8") as f:
        lines = f.readlines()
    out = []
    n = 0
    for lineno, line in enumerate(lines, 1):
        code_end = line.find("//")
        if code_end < 0:
            code_end = len(line)
        res = []
        i = 0
        while True:
            j = line.find("@divCeil(", i)
            if j < 0 or j >= code_end:
                break
            start = j + len("@divCeil(")
            k = start
            depth = 1
            while k < len(line) and depth:
                if line[k] == "(":
                    depth += 1
                elif line[k] == ")":
                    depth -= 1
                k += 1
            if depth:
                raise SystemExit("unbalanced call at %s:%d" % (relpath, lineno))
            args = split_args(line[start:k - 1])
            if (relpath, lineno) in FLOAT_SITES:
                expr = "@ceil(%s / %s)" % (args[0], args[1])
            else:
                expr = "(%s + %s - 1) / %s" % (args[0], args[1], args[1])
            res.append(line[i:j])
            res.append(expr)
            i = k
            n += 1
        res.append(line[i:])
        out.append("".join(res))
    if n:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.writelines(out)
    return n


def main(root):
    total = 0
    for sub in ("src", "lib"):
        for dirpath, _dirnames, filenames in os.walk(os.path.join(root, sub)):
            for fn in filenames:
                if not fn.endswith(".zig"):
                    continue
                p = os.path.join(dirpath, fn)
                rel = os.path.relpath(p, root).replace(os.sep, "/")
                c = rewrite(p, rel)
                if c:
                    print("%-45s %d" % (rel, c))
                    total += c
    print("TOTAL %d" % total)


if __name__ == "__main__":
    main(sys.argv[1])
