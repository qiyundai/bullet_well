import DeclaredAgeRange
import Foundation
import UIKit

private let lock = NSLock()
nonisolated(unsafe) private var answer = ""

/// The answers are explained in src/core/ages.gd.
@_cdecl("age_check_ask")
public func ageCheckAsk() {
    Task { @MainActor in
        let result = await check()
        lock.withLock { answer = result }
    }
}

/// Returns nothing while the answer is on its way. The caller frees the text.
@_cdecl("age_check_take")
public func ageCheckTake() -> UnsafeMutablePointer<CChar>? {
    lock.withLock {
        guard !answer.isEmpty else { return nil }
        defer { answer = "" }
        return strdup(answer)
    }
}

@MainActor
private func check() async -> String {
    guard #available(iOS 26.2, *) else { return "unable" }
    var lawApplies = false
    do {
        lawApplies = try await AgeRangeService.shared.isEligibleForAgeFeatures
        guard lawApplies else { return "free" }
        guard let screen = topScreen() else { return "later" }
        switch try await AgeRangeService.shared.requestAgeRange(ageGates: 13, in: screen) {
        case .sharing(let range):
            // No lower bound means younger than the lowest gate.
            return "from:\(range.lowerBound ?? 0)"
        default:
            return "unknown"
        }
    } catch {
        return lawApplies && !isConnection(error) ? "unknown" : "later"
    }
}

/// Apple names connection problems only from iOS 27 on.
private func isConnection(_ error: Error) -> Bool {
    #if compiler(>=6.4)
    if #available(iOS 27.0, *) { return error as? AgeRangeService.Error == .network }
    #endif
    return false
}

@MainActor
private func topScreen() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var top = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
}
