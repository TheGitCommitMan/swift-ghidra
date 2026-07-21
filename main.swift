import Foundation

// --- Color Helpers ---
let GREEN = "\u{001B}[1;32m"
let RED = "\u{001B}[1;31m"
let BLUE = "\u{001B}[1;34m"
let CYAN = "\u{001B}[1;36m"
let YELLOW = "\u{001B}[1;33m"
let BOLD = "\u{001B}[1m"
let RESET = "\u{001B}[0m"

// --- Mach-O Constants ---
let MH_MAGIC_64: UInt32 = 0xfeedfacf
let MH_CIGAM_64: UInt32 = 0xcffaedfe
let LC_SEGMENT_64: UInt32 = 0x19

// --- Data Reader Helper ---
extension Data {
    func read<T>(fromOffset offset: Int, as type: T.Type) -> T? {
        guard offset + MemoryLayout<T>.size <= self.count else { return nil }
        return self.withUnsafeBytes { $0.load(fromByteOffset: offset, as: T.self) }
    }
    
    func readString(fromOffset offset: Int, maxLength: Int) -> String {
        var bytes: [UInt8] = []
        for i in 0..<maxLength {
            guard offset + i < self.count else { break }
            let byte = self[offset + i]
            if byte == 0 { break }
            bytes.append(byte)
        }
        return String(bytes: bytes, encoding: .utf8) ?? ""
    }
}

// --- ARM64 Disassembler Engine ---
func disassembleARM64(instruction: UInt32, address: UInt64) -> String {
    // 1. Check RET
    if (instruction & 0xffc003ff) == 0xd65f03c0 {
        let reg = (instruction >> 5) & 0x1f
        if reg == 30 {
            return "ret"
        }
        return "ret  x\(reg)"
    }
    
    // 2. Check ADD (immediate)
    if (instruction & 0xffc00000) == 0x91000000 {
        let rd = instruction & 0x1f
        let rn = (instruction >> 5) & 0x1f
        let imm = (instruction >> 10) & 0xfff
        return "add  x\(rd), x\(rn), #0x\(String(imm, radix: 16))"
    }
    
    // 3. Check SUB (immediate)
    if (instruction & 0xffc00000) == 0xd1000000 {
        let rd = instruction & 0x1f
        let rn = (instruction >> 5) & 0x1f
        let imm = (instruction >> 10) & 0xfff
        return "sub  x\(rd), x\(rn), #0x\(String(imm, radix: 16))"
    }
    
    // 4. Check BL (branch link)
    if (instruction & 0xfc000000) == 0x94000000 {
        let imm26 = instruction & 0x3ffffff
        var offset = Int32(imm26)
        if (offset & 0x2000000) != 0 {
            offset |= ~0x3ffffff
        }
        let target = address + UInt64(offset * 4)
        return "bl   0x\(String(target, radix: 16))"
    }
    
    // 5. Check B (branch)
    if (instruction & 0xfc000000) == 0x14000000 {
        let imm26 = instruction & 0x3ffffff
        var offset = Int32(imm26)
        if (offset & 0x2000000) != 0 {
            offset |= ~0x3ffffff
        }
        let target = address + UInt64(offset * 4)
        return "b    0x\(String(target, radix: 16))"
    }
    
    // 6. Check MOV (wide immediate)
    if (instruction & 0x7f800000) == 0x52800000 {
        let rd = instruction & 0x1f
        let imm = (instruction >> 5) & 0xffff
        return "mov  w\(rd), #0x\(String(imm, radix: 16))"
    }
    
    if (instruction & 0x7f800000) == 0xd2800000 {
        let rd = instruction & 0x1f
        let imm = (instruction >> 5) & 0xffff
        return "mov  x\(rd), #0x\(String(imm, radix: 16))"
    }
    
    // 7. Check LDR (immediate)
    if (instruction & 0x3f000000) == 0x39000000 {
        let rt = instruction & 0x1f
        let rn = (instruction >> 5) & 0x1f
        let imm = (instruction >> 10) & 0xfff
        return "ldr  w\(rt), [x\(rn), #\(imm)]"
    }
    
    // 8. Check STR (immediate)
    if (instruction & 0x3f000000) == 0x38000000 {
        let rt = instruction & 0x1f
        let rn = (instruction >> 5) & 0x1f
        let imm = (instruction >> 10) & 0xfff
        return "str  w\(rt), [x\(rn), #\(imm)]"
    }
    
    // Fallback: Format raw opcode bytes
    let b1 = String(format: "%02x", instruction & 0xff)
    let b2 = String(format: "%02x", (instruction >> 8) & 0xff)
    let b3 = String(format: "%02x", (instruction >> 16) & 0xff)
    let b4 = String(format: "%02x", (instruction >> 24) & 0xff)
    return ".word 0x\(b4)\(b3)\(b2)\(b1)  ; (raw opcode)"
}

func printUsage() {
    print("\(BLUE)\(BOLD)⎧ 🔎 SwiftGhidra v0.1 - Mach-O SRE Engine\(RESET)")
    print("\(BOLD)Usage:\(RESET) sg <path_to_binary>")
    print("Example: sg /bin/ls")
}

func main() {
    let args = CommandLine.arguments
    guard args.count > 1 else {
        printUsage()
        exit(1)
    }
    
    let path = args[1]
    let fileURL = URL(fileURLWithPath: path)
    
    guard let fileData = try? Data(contentsOf: fileURL) else {
        print("\(RED)Error: Unable to open file at \(path)\(RESET)")
        exit(1)
    }
    
    // Parse Magic Number
    guard let magic = fileData.read(fromOffset: 0, as: UInt32.self) else {
        print("\(RED)Error: Failed to read binary header.\(RESET)")
        exit(1)
    }
    
    let is64Bit = (magic == MH_MAGIC_64 || magic == MH_CIGAM_64)
    guard is64Bit else {
        print("\(RED)Error: Only 64-bit Mach-O binaries are supported.\(RESET)")
        if magic == 0xcafebabe || magic == 0xbebafeca {
            print("\(YELLOW)Info: This is a Fat / Universal binary. Extract the 64-bit Mach-O slice first.\(RESET)")
        } else {
            print("\(YELLOW)Info: Magic read was: 0x\(String(magic, radix: 16))\(RESET)")
        }
        exit(1)
    }
    
    // Header parsing
    guard let ncmds = fileData.read(fromOffset: 16, as: UInt32.self),
          let sizeofcmds = fileData.read(fromOffset: 20, as: UInt32.self),
          let cputype = fileData.read(fromOffset: 4, as: Int32.self) else {
        print("\(RED)Error: Failed parsing load commands header.\(RESET)")
        exit(1)
    }
    
    let cpuName = (cputype == 16777212 || cputype == 7) ? "Intel x86_64" : (cputype == 16777228 || cputype == 12) ? "ARM64" : "Unknown (0x\(String(cputype, radix: 16)))"
    
    print("\n\(BLUE)\(BOLD)⎧ 🔎 SwiftGhidra SRE Dashboard\(RESET)")
    print("\(BOLD)┝ Target:\(RESET) \(CYAN)\(fileURL.lastPathComponent)\(RESET) (\(path))")
    print("\(BOLD)┝ CPU Type:\(RESET) \(cpuName)")
    print("\(BOLD)┝ Load Commands:\(RESET) \(ncmds) (size: \(sizeofcmds) bytes)")
    print("========================================")
    
    var offset = 32 // Offset of the first load command after mach_header_64
    
    var textSectionOffset: UInt32 = 0
    var textSectionSize: UInt64 = 0
    var textSectionAddr: UInt64 = 0
    
    // Loop through load commands
    for _ in 0..<ncmds {
        guard let cmd = fileData.read(fromOffset: offset, as: UInt32.self),
              let cmdsize = fileData.read(fromOffset: offset + 4, as: UInt32.self) else {
            break
        }
        
        if cmd == LC_SEGMENT_64 {
            let segname = fileData.readString(fromOffset: offset + 8, maxLength: 16)
            let vmaddr = fileData.read(fromOffset: offset + 24, as: UInt64.self) ?? 0
            let vmsize = fileData.read(fromOffset: offset + 32, as: UInt64.self) ?? 0
            let nsects = fileData.read(fromOffset: offset + 64, as: UInt32.self) ?? 0
            
            print(" \(YELLOW)🟢 Segment:\(RESET) \(BOLD)\(segname)\(RESET) (vmaddr: 0x\(String(vmaddr, radix: 16)), vmsize: 0x\(String(vmsize, radix: 16)), sections: \(nsects))")
            
            // Loop through sections in this segment
            var sectOffset = offset + 72 // sections follow segment_command_64
            for _ in 0..<nsects {
                let sectname = fileData.readString(fromOffset: sectOffset, maxLength: 16)
                let addr = fileData.read(fromOffset: sectOffset + 32, as: UInt64.self) ?? 0
                let size = fileData.read(fromOffset: sectOffset + 40, as: UInt64.self) ?? 0
                let sectOff = fileData.read(fromOffset: sectOffset + 48, as: UInt32.self) ?? 0
                
                print("   ├── \(CYAN)\(sectname)\(RESET) (addr: 0x\(String(addr, radix: 16)), size: 0x\(String(size, radix: 16)))")
                
                if sectname == "__text" {
                    textSectionOffset = sectOff
                    textSectionSize = size
                    textSectionAddr = addr
                }
                
                sectOffset += 80 // size of section_64 struct
            }
        }
        
        offset += Int(cmdsize)
    }
    
    print("========================================")
    
    // Disassembly of __text section
    if textSectionOffset > 0 && textSectionSize > 0 {
        print("\(GREEN)\(BOLD)Disassembly of __text Section (Entry Preview):\(RESET)")
        print("----------------------------------------")
        
        let displayCount = min(40, Int(textSectionSize / 4)) // print first 40 instructions
        
        for i in 0..<displayCount {
            let instOffset = Int(textSectionOffset) + (i * 4)
            guard let inst = fileData.read(fromOffset: instOffset, as: UInt32.self) else {
                break
            }
            
            let addr = textSectionAddr + UInt64(i * 4)
            let disasm = disassembleARM64(instruction: inst, address: addr)
            
            // Print address and instruction bytes
            let b1 = String(format: "%02x", inst & 0xff)
            let b2 = String(format: "%02x", (inst >> 8) & 0xff)
            let b3 = String(format: "%02x", (inst >> 16) & 0xff)
            let b4 = String(format: "%02x", (inst >> 24) & 0xff)
            
            print(String(format: "%08llx  %@ %@ %@ %@   %@", addr, b1, b2, b3, b4, disasm))
        }
        
        if Int(textSectionSize / 4) > displayCount {
            print("... (truncated \(Int(textSectionSize / 4) - displayCount) instructions) ...")
        }
    } else {
        print("\(RED)Error: __text section not found in Segment.__TEXT\(RESET)")
    }
    print("----------------------------------------")
}

main()
