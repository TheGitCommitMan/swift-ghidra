# SwiftGhidra (sg)

[![License: CC BY-SA 4.0](https://img.shields.io/badge/License-CC_BY--SA_4.0-lightgrey.svg)](http://creativecommons.org/licenses/by-sa/4.0/)
[![Swift: 6.0+](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org/)
[![Platform: macOS](https://img.shields.io/badge/Platform-macOS-blue.svg)](https://apple.com)

A high-performance, native Mach-O binary security reverse engineering (SRE) engine and ARM64 disassembler written from scratch in pure Swift. 

It parses Mach-O headers, segments, and sections, and disassembles executable ARM64 instructions in real-time.

---

## Features

- ⚙️ **Pure Swift Mach-O Parser:** Reads Magic headers (`0xfeedfacf`), load commands, segments (`__TEXT`, `__DATA`, etc.), and sections (`__text`, `__cstring`).
- ⚡ **ARM64 Disassembler Engine:** Decodes ARM64 assembly opcodes (including branches `b`/`bl`, arithmetic `add`/`sub`, loads/stores `ldr`/`str`, registers `mov`, and stack returns `ret`) without any external C dependencies.
- 🎨 **Visual Terminal SRE Dashboard:** Prints a clean, color-coded structure of segments, sections, and entry-point instruction streams.

---

## Installation

### Build from Source
Compile the Swift binary using `swiftc`:

```bash
# Clone the repository
git clone https://github.com/TheGitCommitMan/swift-ghidra.git
cd swift-ghidra

# Compile with swiftc
swiftc main.swift -o sg

# (Optional) Move to your local bin path
mv sg ~/.local/bin/sg
```

---

## Usage

Run the compiled binary `sg` against any 64-bit Mach-O executable (e.g., system utilities or compiled binaries):

```bash
# Disassemble a local binary
sg ~/.local/bin/sg

# Disassemble a system utility
sg /bin/ls
```

---

## License

Distributed under the Creative Commons Attribution-ShareAlike 4.0 International License (CC BY-SA 4.0). See `LICENSE` for more information.
