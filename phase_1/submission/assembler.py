import sys
import os

TEXT_BASE = 0x00400000
DATA_BASE = 0x10010000

# register names -> number
REGS = {"zero":0,"ra":1,"sp":2,"gp":3,"tp":4,"t0":5,"t1":6,"t2":7,
        "s0":8,"fp":8,"s1":9,"a0":10,"a1":11,"a2":12,"a3":13,"a4":14,"a5":15,
        "a6":16,"a7":17,"s2":18,"s3":19,"s4":20,"s5":21,"s6":22,"s7":23,
        "s8":24,"s9":25,"s10":26,"s11":27,"t3":28,"t4":29,"t5":30,"t6":31}
for i in range(32):
    REGS["x" + str(i)] = i

# opcode 0110011, (funct7, funct3)
R_TYPE = {"add":(0,0), "sub":(0x20,0), "sll":(0,1), "slt":(0,2), "sltu":(0,3),
          "xor":(0,4), "srl":(0,5), "sra":(0x20,5), "or":(0,6), "and":(0,7)}

# opcode 0010011, funct3
I_TYPE = {"addi":0, "slti":2, "sltiu":3, "xori":4, "ori":6, "andi":7}
# opcode 0010011, (funct3, funct7)
SHIFT_TYPE = {"slli":(1,0), "srli":(5,0), "srai":(5,0x20)}

# opcode 0000011, funct3
LOAD_TYPE = {"lb":0, "lh":1, "lw":2, "lbu":4, "lhu":5}
# opcode 0100011, funct3
STORE_TYPE = {"sb":0, "sh":1, "sw":2}
# opcode 1100011, funct3
BRANCH_TYPE = {"beq":0, "bne":1, "blt":4, "bge":5, "bltu":6, "bgeu":7}


def reg(name):
    return REGS[name.strip()]


def imm(tok):
    tok = tok.strip()
    return int(tok, 16) if tok.lower().startswith(("0x", "-0x")) else int(tok, 10)


def bits(val, n):
    return val & ((1 << n) - 1)


def mem_operand(tok):
    # "offset(reg)" -> (offset, reg_number)
    off, r = tok.strip().split("(")
    r = r.replace(")", "")
    off = off.strip()
    return (0 if off == "" else imm(off)), reg(r)


# ---------------- encoders ----------------
def enc_r(f7, rs2, rs1, f3, rd):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0b0110011


def enc_i(im, rs1, f3, rd, opcode):
    return (bits(im, 12) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | opcode


def enc_s(im, rs2, rs1, f3):
    im = bits(im, 12)
    return ((im >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | ((im & 0x1F) << 7) | 0b0100011


def enc_b(im, rs2, rs1, f3):
    im = bits(im, 13)
    b12 = (im >> 12) & 1
    b11 = (im >> 11) & 1
    b10_5 = (im >> 5) & 0x3F
    b4_1 = (im >> 1) & 0xF
    return (b12 << 31) | (b10_5 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (b4_1 << 8) | (b11 << 7) | 0b1100011


def enc_u(im, rd, opcode):
    return (bits(im, 20) << 12) | (rd << 7) | opcode


def enc_j(im, rd):
    im = bits(im, 21)
    b20 = (im >> 20) & 1
    b19_12 = (im >> 12) & 0xFF
    b11 = (im >> 11) & 1
    b10_1 = (im >> 1) & 0x3FF
    return (b20 << 31) | (b10_1 << 21) | (b11 << 20) | (b19_12 << 12) | (rd << 7) | 0b1101111


# ---------------- read + clean source ----------------
def load_lines(path):
    lines = []
    section = "text"
    for raw in open(path):
        line = raw.split("#")[0].strip()
        if not line:
            continue
        if line == ".data":
            section = "data"
            continue
        if line == ".text":
            section = "text"
            continue
        if line.startswith(".globl") or line.startswith(".global"):
            continue

        label = None
        if ":" in line:
            before, after = line.split(":", 1)
            label = before.strip()
            line = after.strip()

        if not line:
            lines.append((section, label, None, None))
            continue

        parts = line.split(None, 1)
        op = parts[0].lower()
        rest = parts[1] if len(parts) > 1 else ""

        if op == ".word":
            values = [imm(v) for v in rest.split(",")]
            lines.append((section, label, ".word", values))
        else:
            operands = [o.strip() for o in rest.split(",")] if rest else []
            lines.append((section, label, op, operands))
    return lines


# ---------------- pass 1: addresses + symbol table ----------------
def build_symbols(lines):
    symtab = {}
    text_addr = TEXT_BASE
    data_addr = DATA_BASE
    addrs = []
    for section, label, op, operands in lines:
        addr = data_addr if section == "data" else text_addr
        if label:
            symtab[label] = addr
        addrs.append(addr)
        if op == ".word":
            data_addr += 4 * len(operands)
        elif op is not None:
            text_addr += 4
    return symtab, addrs


# ---------------- pass 2: encode ----------------
def assemble(path):
    lines = load_lines(path)
    symtab, addrs = build_symbols(lines)

    instr_words = []
    data_words = []

    for (section, label, op, operands), addr in zip(lines, addrs):
        if op is None:
            continue

        if section == "data":
            if op == ".word":
                for v in operands:
                    data_words.append(bits(v, 32))
            continue

        # section == text
        if op in R_TYPE:
            rd, rs1, rs2 = reg(operands[0]), reg(operands[1]), reg(operands[2])
            f7, f3 = R_TYPE[op]
            word = enc_r(f7, rs2, rs1, f3, rd)

        elif op in I_TYPE:
            rd, rs1 = reg(operands[0]), reg(operands[1])
            word = enc_i(imm(operands[2]), rs1, I_TYPE[op], rd, 0b0010011)

        elif op in SHIFT_TYPE:
            rd, rs1 = reg(operands[0]), reg(operands[1])
            f3, f7 = SHIFT_TYPE[op]
            shamt = imm(operands[2]) & 0x1F
            word = enc_i((f7 << 5) | shamt, rs1, f3, rd, 0b0010011)

        elif op in LOAD_TYPE:
            rd = reg(operands[0])
            off, rs1 = mem_operand(operands[1])
            word = enc_i(off, rs1, LOAD_TYPE[op], rd, 0b0000011)

        elif op == "jalr":
            rd = reg(operands[0])
            if len(operands) == 3:
                # 3-operand form: jalr rd, rs1, imm
                rs1 = reg(operands[1])
                off = imm(operands[2])
            elif "(" in operands[1]:
                # 2-operand form: jalr rd, offset(rs1)
                off, rs1 = mem_operand(operands[1])
            else:
                # 2-operand form with no offset: jalr rd, rs1
                rs1 = reg(operands[1])
                off = 0
            word = enc_i(off, rs1, 0, rd, 0b1100111)

        elif op in STORE_TYPE:
            rs2 = reg(operands[0])
            off, rs1 = mem_operand(operands[1])
            word = enc_s(off, rs2, rs1, STORE_TYPE[op])

        elif op in BRANCH_TYPE:
            rs1, rs2 = reg(operands[0]), reg(operands[1])
            target = symtab[operands[2]] if operands[2] in symtab else imm(operands[2])
            word = enc_b(target - addr, rs2, rs1, BRANCH_TYPE[op])

        elif op == "lui":
            word = enc_u(imm(operands[1]), reg(operands[0]), 0b0110111)

        elif op == "auipc":
            word = enc_u(imm(operands[1]), reg(operands[0]), 0b0010111)

        elif op == "jal":
            rd = reg(operands[0])
            target = symtab[operands[1]] if operands[1] in symtab else imm(operands[1])
            word = enc_j(target - addr, rd)

        elif op == "ecall":
            word = enc_i(0, 0, 0, 0, 0b1110011)

        elif op == "ebreak":
            word = enc_i(1, 0, 0, 0, 0b1110011)

        else:
            raise ValueError("unsupported instruction: " + op)

        instr_words.append(word)

    return instr_words, data_words


# ---------------- write output files ----------------
def words_to_bytes(words):
    b = bytearray()
    for w in words:
        w &= 0xFFFFFFFF
        b += bytes([w & 0xFF, (w >> 8) & 0xFF, (w >> 16) & 0xFF, (w >> 24) & 0xFF])
    return b


def write_hex(path, data):
    with open(path, "w") as f:
        for byte in data:
            f.write("0x%02X\n" % byte)


def write_bin(path, data):
    with open(path, "w") as f:
        for byte in data:
            f.write(format(byte, "08b") + "\n")


def main():
    if len(sys.argv) != 2:
        print("Usage: python assembler.py <assembly_file>")
        sys.exit(1)

    assembly_file = sys.argv[1]
    base = os.path.splitext(os.path.basename(assembly_file))[0]

    instr_words, data_words = assemble(assembly_file)
    instr_bytes = words_to_bytes(instr_words)
    data_bytes = words_to_bytes(data_words)

    write_hex(base + ".hex.txt", instr_bytes)
    write_bin(base + ".bin.txt", instr_bytes)
    write_hex(base + "_data.hex.txt", data_bytes)
    write_bin(base + "_data.bin.txt", data_bytes)


if __name__ == "__main__":
    main()
