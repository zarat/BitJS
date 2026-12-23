#!/usr/bin/env python3
"""Optional test fixture helpers only; regular builds go through shell/CMD."""
from __future__ import annotations
import hashlib, os, platform, shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ["src/core.s", "src/lexer.s", "src/symbols.s", "src/statements.s",
       "src/expressions.s", "src/string_methods.s", "src/binary.s", "src/arrays.s", "src/records.s", "src/generics.s", "src/modules.s"]
TARGETS = ("linux-x86_64", "windows-x86_64")

def default_target():
    if platform.machine().lower() not in ("x86_64", "amd64"):
        raise RuntimeError("The bootstrap compiler needs an x86-64 host.")
    if sys.platform.startswith("linux"):
        return TARGETS[0]
    if sys.platform == "win32":
        return TARGETS[1]
    raise RuntimeError("The bootstrap supports Linux and Windows hosts only.")

def tool(name, *, elf=False):
    key = "BITJS_" + ("ELF_" if elf else "") + name.upper()
    configured = os.environ.get(key)
    if configured:
        return configured
    found = shutil.which(name)
    if not found:
        raise RuntimeError(f"Tool not found: {name}. Set {key} to its executable path.")
    return found

def run(args):
    p = subprocess.run([str(x) for x in args], capture_output=True)
    if p.returncode:
        raise RuntimeError(f"{Path(args[0]).name} failed: {p.stderr.decode('utf-8', 'replace').strip()}")
    if p.stderr:
        sys.stderr.write(p.stderr.decode("utf-8", "replace"))
    return p.stdout

def read(*paths):
    return "\n".join((ROOT / x).read_text(encoding="utf-8") for x in paths) + "\n"

def image_source(target, body=None, *, compiler=False):
    win = target == TARGETS[1]
    out = f".equ WINDOWS,{int(win)}\n"
    if compiler:
        out += read(*SRC, "runtime/input_float.s", "runtime/os.s", "runtime/heap.s", "src/memory.s")
    else:
        out += read("runtime/program.s", "runtime/int128.s", "runtime/input.s", "runtime/input_float.s", "runtime/os.s", "runtime/heap.s", "runtime/string.s", "runtime/array.s", "runtime/record.s", "runtime/path.s", "runtime/unicode15-data.s") + body
    if compiler:
        out += read("src/storage.s")
    else:
        out += read("runtime/data.s")
    if not win:
        out += '\n.section .note.GNU-stack,"",@progbits\n'
    return out

# Public Windows API imports. Only import metadata is linked into the executable.
WINDOWS_IMPORTS = ("ExitProcess", "GetStdHandle", "ReadFile", "WriteFile",
                   "GetLastError", "VirtualAlloc", "VirtualFree",
                   "GetConsoleMode", "MultiByteToWideChar", "WriteConsoleW",
                   "ReadConsoleW", "WideCharToMultiByte")

def windows_import_library(temp):
    custom = os.environ.get("BITJS_WINDOWS_IMPORT_LIB")
    if custom:
        return Path(custom).resolve(strict=True)
    definition = ROOT / "runtime/kernel32.def"
    archive = temp / "kernel32-import.a"
    dlltool = os.environ.get("BITJS_DLLTOOL") or shutil.which("dlltool")
    if dlltool:
        run([dlltool, "-d", definition, "-l", archive])
    else:
        # GNU ld can generate an import archive even on ELF-only assembler hosts.
        # This temporary export object/DLL is NEVER executed or distributed.
        # It supplies names to the linker; the final imports resolve to system KERNEL32.dll.
        exports = temp / "exports.s"
        exports.write_text(".intel_syntax noprefix\n.text\n" +
            "".join(f".global {name}\n{name}: ret\n" for name in WINDOWS_IMPORTS),
            encoding="ascii")
        export_obj = temp / "exports.o"
        run([tool("as"), "--64", "-o", export_obj, exports])
        run([tool("ld"), "-m", "i386pep", "--shared", "--entry", "0",
             "--out-implib", archive, "-o", temp / "import-stub.dll",
             export_obj, definition])
    return archive

def assemble(target, source, output, *, object_only=False):
    """GNU binutils assemble/link native ELF or PE images."""
    output = Path(output).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    win = target == TARGETS[1]
    with tempfile.TemporaryDirectory(prefix="bitjs-", dir=output.parent) as temp:
        temp = Path(temp)
        asm, obj, result = temp/"program.s", temp/"program.o", temp/("result.exe" if win else "result")
        asm.write_text(source, encoding="utf-8", newline="\n")
        run([tool("as", elf=not win), "--64", "-o", obj, asm])
        if win:
            if object_only:
                raise RuntimeError("Windows COFF object emission is not implemented.")
            imports = windows_import_library(temp)
            run([tool("ld"), "-m", "i386pep", "--subsystem", "console",
                 "--entry", "_start", "--dynamicbase", "--nxcompat",
                 "--no-insert-timestamp", "-o", result, obj, imports])
            if result.read_bytes()[:2] != b"MZ":
                raise RuntimeError("Invalid PE image generated.")
        else:
            if obj.read_bytes()[:4] != b"\x7fELF":
                raise RuntimeError("ELF64 assembler required. Set BITJS_ELF_AS.")
            if object_only:
                shutil.copyfile(obj, result)
            else:
                run([tool("ld", elf=True), "-m", "elf_x86_64", "-z", "noexecstack",
                     "-o", result, obj])
                if result.read_bytes()[:4] != b"\x7fELF":
                    raise RuntimeError("Invalid ELF image generated.")
        if not win and not object_only:
            result.chmod(0o755)
        try:
            os.replace(result, output)
        except OSError as exc:
            if getattr(exc, "winerror", None) in (32, 33):
                raise RuntimeError(f"Destination/temporary file is currently locked: {output}. "
                    "Close running copies of the output and check the security log; "
                    "do not bypass endpoint protection. Try again when the file is released.") from exc
            raise

def core_path(target):
    return ROOT/"bin"/("bitjs-core-windows.exe" if target == TARGETS[1] else "bitjs-core-linux")

