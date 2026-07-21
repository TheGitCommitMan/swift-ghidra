import Foundation

// --- ANSI Graphics and Colors ---
let GREEN = "\u{001B}[1;32m"
let RED = "\u{001B}[1;31m"
let BLUE = "\u{001B}[1;34m"
let CYAN = "\u{001B}[1;36m"
let YELLOW = "\u{001B}[1;33m"
let BOLD = "\u{001B}[1m"
let MAGENTA = "\u{001B}[1;35m"
let RESET = "\u{001B}[0m"

struct FunctionData: Codable {
    let name: String
    let address: String
    let decompiled: String
    let assembly: [AsmLine]
}

struct AsmLine: Codable {
    let address: String
    let bytes: String
    let label: String
    let mnemonic: String
    let operands: String
}

func printHeader() {
    print("\n\(BLUE)\(BOLD)⎧ 🔎 SwiftGhidra (sg) Frontend\(RESET)")
    print("========================================")
}

func main() {
    let args = CommandLine.arguments
    guard args.count > 1 else {
        printHeader()
        print("\(BOLD)Usage:\(RESET) sg <path_to_binary>")
        print("Runs Ghidra's headless decompiler under the hood and renders the SRE workspace.")
        exit(1)
    }

    let targetPath = args[1]
    let fm = FileManager.default
    guard fm.fileExists(atPath: targetPath) else {
        print("\(RED)Error: File not found at \(targetPath)\(RESET)")
        exit(1)
    }

    let homeDir = "/Users/leochester"
    let projectParentDir = "\(homeDir)/GhidraTempProject"
    let projectDir = "\(projectParentDir)/TempProj"
    let jsonOutputPath = "\(projectParentDir)/ghidra_output.json"

    // Clear and recreate previous runs
    try? fm.removeItem(atPath: projectParentDir)
    try? fm.createDirectory(atPath: projectParentDir, withIntermediateDirectories: true, attributes: nil)

    print("\(YELLOW)⚡ Running Ghidra Headless Analyzer (Decompiler & Disassembler)...\(RESET)")
    print("   [This might take a brief moment to analyze the binary structures]")

    let ghidraPath = "/opt/homebrew/Cellar/ghidra/12.1.2/libexec/support/analyzeHeadless"
    let scriptDir = homeDir
    let scriptName = "DumpDecompilation.java"

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/bash")
    process.arguments = [
        "-c",
        "export JAVA_HOME=/opt/homebrew/opt/openjdk@21 && export PATH=$JAVA_HOME/bin:$PATH && \"\(ghidraPath)\" \"\(projectParentDir)\" TempProj -import \"\(targetPath)\" -scriptPath \"\(scriptDir)\" -postScript \"\(scriptName)\" \"\(jsonOutputPath)\" -deleteProject > /dev/null 2>&1"
    ]

    do {
        try process.run()
        process.waitUntilExit()
    } catch {
        print("\(RED)Error executing Ghidra Headless Analyzer: \(error)\(RESET)")
        exit(1)
    }

    guard fm.fileExists(atPath: jsonOutputPath) else {
        print("\(RED)Error: Ghidra did not generate an analysis output.\(RESET)")
        exit(1)
    }

    guard let jsonData = try? Data(contentsOf: URL(fileURLWithPath: jsonOutputPath)),
          let functions = try? JSONDecoder().decode([FunctionData].self, from: jsonData) else {
        print("\(RED)Error: Failed to parse decompiled output JSON.\(RESET)")
        exit(1)
    }

    let count = functions.count
    printHeader()
    print("┝ Target: \(targetPath)")
    print("┝ Total Functions Found: \(count)")
    print("========================================")

    for (index, fn) in functions.enumerated() {
        print("[\(index + 1)] \(GREEN)Function \(fn.name)\(RESET) at address \(MAGENTA)\(fn.address)\(RESET)")
    }

    while true {
        print("\nSelect function index to view (or type 'q' to quit): ", terminator: "")
        guard let input = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines) else { break }
        if input.lowercased() == "q" { break }

        guard let selIndex = Int(input), selIndex > 0, selIndex <= functions.count else {
            print("\(RED)Invalid selection.\(RESET)")
            continue
        }

        let fn = functions[selIndex - 1]
        print("\n\(BLUE)========================================\(RESET)")
        print("\(BOLD)Function: \(fn.name) (\(fn.address))\(RESET)")
        print("\(BLUE)========================================\(RESET)")
        
        print("\n\(YELLOW)[1] View Full Assembly (Disassembly)\(RESET)")
        print("\(YELLOW)[2] View Decompiled C Code (Decompiler)\(RESET)")
        print("Select option: ", terminator: "")
        
        let opt = readLine()?.trimmingCharacters(in: .whitespacesAndNewlines)
        if opt == "1" {
            print("\n\(CYAN)=== Assembly Disassembly Preview ===\(RESET)")
            for line in fn.assembly {
                let labelStr = line.label.isEmpty ? "" : " <\(line.label)>"
                print(String(format: "%-16@  %-32@ %@", line.address, line.bytes, labelStr))
            }
        } else if opt == "2" {
            print("\n\(GREEN)=== Decompiled C Code Preview ===\(RESET)")
            if fn.decompiled.isEmpty {
                print("\(RED)(No decompiler output generated for this function)\(RESET)")
            } else {
                print(fn.decompiled)
            }
        } else {
            print("\(RED)Invalid option selected.\(RESET)")
        }
        print("\(BLUE)========================================\(RESET)")
    }
}

main()
