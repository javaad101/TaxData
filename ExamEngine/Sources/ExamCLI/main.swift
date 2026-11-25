import Foundation
import ExamKernel

let args = CommandLine.arguments
if args.count >= 4 && args[1] == "--emit-q1" {
    let count = Int(args[2]) ?? 100
    let outPath = args[3]
    var lines: [String] = []
    lines.reserveCapacity(count)
    for i in 0..<count {
        lines.append(try BasisSynthesizer.makeTrainingLine(seed: i))
    }
    let payload = lines.joined(separator: "\n") + "\n"
    try payload.write(toFile: outPath, atomically: true, encoding: .utf8)
    print("Wrote \(count) Question-1 MLX chat examples to \(outPath)")
} else {
    print("=== QUESTION 1 DEMO: LAWKSY basisproblems.py vs. ENACTED OBBBA ===")
    for seed in [0, 1, 2, 3] {
        let (prompt, facts) = BasisSynthesizer.sampleFactPattern(seed: seed)
        let dual = BasisSolver.solveDual(facts)
        print("\nPROMPT:\n\(prompt)")
        print("\nDUAL-WORLD EXAM4 OUTPUT (diverges=\(dual.diverges)):\n\(dual.renderExam4Prose())")
        print(String(repeating: "-", count: 72))
    }
}
