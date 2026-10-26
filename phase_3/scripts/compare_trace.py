#!/usr/bin/env python3
"""Compare a hart_dump_tb.v simulation dump against hart.trace.

Applies the same don't-care rules described in traces/README.md:
  - any column written as 'x' in the trace is not checked
  - mem_wdata is only compared on the byte lanes mem_mask selects

Usage: compare_trace.py <hart.trace> <sim_dump.txt>
Exits 0 if every vector passes, 1 otherwise (mirrors run_traces.sh).
"""
import sys

COLS = ['pc', 'inst', 'trap', 'halt', 'rs1_raddr', 'rs1_rdata',
        'rs2_raddr', 'rs2_rdata', 'rd_waddr', 'rd_wdata',
        'mem_op', 'mem_addr', 'mem_mask', 'mem_wdata', 'next_pc']
IDX = {c: i for i, c in enumerate(COLS)}


def parse_trace(path):
    vectors, groups = [], []
    grp = None
    with open(path, 'rb') as f:
        for raw in f:
            line = raw.decode(errors='replace')
            if line.startswith('# ---'):
                grp = line.strip('#- \r\n')
                continue
            if line.startswith('#') or not line.strip():
                continue
            vectors.append(line.split())
            groups.append(grp)
    return vectors, groups


def norm(v):
    v = v.lower()
    return v.lstrip('0') or '0'


def main():
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <hart.trace> <sim_dump.txt>", file=sys.stderr)
        sys.exit(2)

    trace, groups = parse_trace(sys.argv[1])
    with open(sys.argv[2]) as f:
        sim = [line.split() for line in f if line.strip()]

    if len(trace) != len(sim):
        print(f"WARNING: trace has {len(trace)} vectors, simulation retired "
              f"{len(sim)} instructions -- comparing the first "
              f"{min(len(trace), len(sim))}.")

    n = min(len(trace), len(sim))
    group_totals, group_fails = {}, {}
    mismatches = []
    printed = 0

    for i in range(n):
        t, s = trace[i], sim[i]
        g = groups[i] or "UNGROUPED"
        group_totals[g] = group_totals.get(g, 0) + 1
        row_ok = True

        for ci, cname in enumerate(COLS):
            tv = t[ci]
            if 'x' in tv.lower():
                continue
            sv = s[ci]

            if cname == 'mem_wdata':
                mask = int(t[IDX['mem_mask']], 16)
                tv_i, sv_i = int(tv, 16), int(sv, 16)
                ok = all(((tv_i >> (lane * 8)) & 0xff) == ((sv_i >> (lane * 8)) & 0xff)
                          for lane in range(4) if (mask >> lane) & 1)
                if not ok:
                    mismatches.append((i, g, cname, tv, sv))
                    row_ok = False
                continue

            if norm(tv) != norm(sv):
                mismatches.append((i, g, cname, tv, sv))
                row_ok = False

        if not row_ok:
            group_fails[g] = group_fails.get(g, 0) + 1

    if mismatches:
        for m in mismatches[:20]:
            i, g, cname, tv, sv = m
            print(f"[FAIL] vector {i} ({g}): column {cname}: "
                  f"expected {tv}, got {sv}")
            printed += 1
        if len(mismatches) > 20:
            print(f"... {len(mismatches) - 20} more failing checks not shown ...")

    print()
    print("---------- summary ----------")
    passed = n - len(set((m[0]) for m in mismatches))
    print(f"vectors: {n}   passed: {passed}   failed: {n - passed}")
    for g, total in group_totals.items():
        fails = group_fails.get(g, 0)
        p = total - fails
        marker = "  <-- FAIL" if fails else ""
        print(f"  {g:30s} {p}/{total}{marker}")

    if mismatches:
        print(f"\nTEST FAILED: {n - passed} of {n} vectors wrong.")
        sys.exit(1)
    else:
        print(f"\nALL TESTS PASSED: {n} of {n} vectors correct.")
        sys.exit(0)


if __name__ == '__main__':
    main()
