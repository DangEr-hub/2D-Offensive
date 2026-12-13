"""Read crash coordinates and stack address candidates from a Windows x64 dump.

Uses only Python's standard library. Stack candidates are not a validated unwind.
Does not print the application's strings or other player data from memory.
"""
import bisect
import mmap
from pathlib import Path
import struct
import sys


with open(sys.argv[1], "rb") as source:
    with mmap.mmap(source.fileno(), 0, access=mmap.ACCESS_READ) as data:
        def unpack(fmt, offset):
            return struct.unpack_from("<" + fmt, data, offset)

        assert data[:4] == b"MDMP", "Not a Windows minidump"
        stream_count, directory = unpack("II", 8)
        streams = {}
        for index in range(stream_count):
            kind, size, offset = unpack("III", directory + index * 12)
            streams[kind] = offset

        modules = []
        runner_path = None
        module_stream = streams[4]
        for index in range(unpack("I", module_stream)[0]):
            offset = module_stream + 4 + index * 108
            base, size = unpack("QI", offset)
            name_rva = unpack("I", offset + 20)[0]
            name_size = unpack("I", name_rva)[0]
            name = data[name_rva + 4:name_rva + 4 + name_size].decode("utf-16-le")
            modules.append((base, base + size, Path(name).name))
            if Path(name).name.lower() == "runner.exe":
                runner_path = name

        def describe(address):
            for base, end, name in modules:
                if base <= address < end:
                    return f"{name}+0x{address - base:x}"
            return None

        regions = []
        if 9 in streams:
            count, file_offset = unpack("QQ", streams[9])
            for index in range(count):
                start, size = unpack("QQ", streams[9] + 16 + index * 16)
                regions.append((start, start + size, file_offset))
                file_offset += size
        elif 5 in streams:
            count = unpack("I", streams[5])[0]
            for index in range(count):
                start, size, file_offset = unpack("QII", streams[5] + 4 + index * 16)
                regions.append((start, start + size, file_offset))
        regions.sort()
        starts = [region[0] for region in regions]

        def memory(address, size):
            index = bisect.bisect_right(starts, address) - 1
            if index >= 0:
                start, end, offset = regions[index]
                if address + size <= end:
                    return data[offset + address - start:offset + address - start + size]
            return b""

        exception = streams[6]
        thread_id = unpack("I", exception)[0]
        code = unpack("I", exception + 8)[0]
        instruction = unpack("Q", exception + 24)[0]
        parameter_count = unpack("I", exception + 32)[0]
        parameters = unpack("Q" * min(parameter_count, 15), exception + 40)
        context_size, context = unpack("II", exception + 160)
        registers = {}
        for index, name in enumerate(["rax", "rcx", "rdx", "rbx", "rsp", "rbp", "rsi", "rdi",
                                      "r8", "r9", "r10", "r11", "r12", "r13", "r14", "r15", "rip"]):
            registers[name] = unpack("Q", context + 120 + index * 8)[0]
        print(f"Exception 0x{code:08x}, thread {thread_id}, {describe(instruction)}")
        print("Exception parameters:", [hex(value) for value in parameters])
        print("Registers:", {name: hex(value) for name, value in registers.items()})
        print("Instruction bytes at RIP:", memory(instruction, 48).hex(" "))
        print("Stack code-address candidates (NOT a validated call stack):")
        stack = memory(registers["rsp"], 1024)
        for index in range(len(stack) // 8):
            value = struct.unpack_from("<Q", stack, index * 8)[0]
            label = describe(value)
            if label:
                print(f"  rsp+0x{index * 8:03x}: {label}")

        if runner_path and Path(runner_path).exists():
            image = Path(runner_path).read_bytes()
            pe = struct.unpack_from("<I", image, 60)[0]
            section_count = struct.unpack_from("<H", image, pe + 6)[0]
            optional_size = struct.unpack_from("<H", image, pe + 20)[0]
            optional = pe + 24
            sections = []
            for i in range(section_count):
                off = optional + optional_size + i * 40
                virtual_size, virtual_address, raw_size, raw_offset = struct.unpack_from("<IIII", image, off + 8)
                sections.append((virtual_address, virtual_address + max(virtual_size, raw_size), raw_offset))

            def rva_offset(rva):
                for start, end, raw in sections:
                    if start <= rva < end:
                        return raw + rva - start
                raise ValueError(f"Unmapped executable RVA {rva:x}")

            exception_rva, exception_size = struct.unpack_from("<II", image, optional + 112 + 24)
            table = rva_offset(exception_rva)
            functions = [struct.unpack_from("<III", image, table + i * 12) for i in range(exception_size // 12)]
            function_starts = [entry[0] for entry in functions]
            runner_base = next(base for base, end, name in modules if name.lower() == "runner.exe")
            reg_names = ["rax", "rcx", "rdx", "rbx", "rsp", "rbp", "rsi", "rdi"] + [f"r{i}" for i in range(8, 16)]
            regs = registers.copy()

            def read_qword(address):
                chunk = memory(address, 8)
                if len(chunk) != 8:
                    raise ValueError(f"Stack address unavailable: {address:x}")
                return struct.unpack("<Q", chunk)[0]

            print("Runner frames reconstructed using x64 unwind metadata:")
            for frame_index in range(16):
                pc = regs["rip"] - runner_base
                entry_index = bisect.bisect_right(function_starts, pc) - 1
                if entry_index < 0 or not functions[entry_index][0] <= pc < functions[entry_index][1]:
                    print("  Stopped outside Runner unwind table:", describe(regs["rip"]))
                    break
                begin, end, unwind = functions[entry_index]
                print(f"  #{frame_index}: Runner.exe+0x{pc:x}, function +0x{begin:x}..+0x{end:x}")
                while True:
                    info = rva_offset(unwind)
                    version_flags, prolog_size, count, frame_reg = struct.unpack_from("<BBBB", image, info)
                    if version_flags & 7 != 1:
                        raise ValueError("Unsupported unwind version")
                    slot = 0
                    while slot < count:
                        code_offset, operation = struct.unpack_from("<BB", image, info + 4 + slot * 2)
                        op, op_info = operation & 15, operation >> 4
                        slot += 1
                        argument_offset = info + 4 + slot * 2
                        argument = 0
                        if op in (1, 4, 5, 8, 9):
                            slots = 2 if op in (5, 9) or (op == 1 and op_info == 1) else 1
                            argument = int.from_bytes(image[argument_offset:argument_offset + slots * 2], "little")
                            slot += slots
                        if pc - begin < code_offset:
                            continue
                        if op == 0:
                            regs[reg_names[op_info]] = read_qword(regs["rsp"])
                            regs["rsp"] += 8
                        elif op == 1:
                            regs["rsp"] += argument * (8 if op_info == 0 else 1)
                        elif op == 2:
                            regs["rsp"] += op_info * 8 + 8
                        elif op == 3:
                            regs["rsp"] = regs[reg_names[frame_reg & 15]] - (frame_reg >> 4) * 16
                        elif op in (4, 5):
                            regs[reg_names[op_info]] = read_qword(regs["rsp"] + argument * (8 if op == 4 else 1))
                        elif op not in (8, 9):
                            raise ValueError(f"Unsupported unwind operation {op}")
                    if version_flags >> 3 & 4:
                        begin, end, unwind = struct.unpack_from("<III", image, info + 4 + ((count + 1) & ~1) * 2)
                        continue
                    break
                regs["rip"] = read_qword(regs["rsp"])
                regs["rsp"] += 8

