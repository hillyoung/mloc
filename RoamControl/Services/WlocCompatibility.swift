import Foundation

/// CVE-2026-114015 的系统版本限制：
/// 修复版本为 iOS/iPadOS 27.3.1、iPadOS 17.7.12 / 18.7.13（及对应的 macOS 等平台更新）。
/// 15–27.3 放行；27.3.1+、17.7.12+、18.7.13+ 拦截。
enum WlocCompatibility {
    static var isVulnerable: Bool {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return isVulnerable(
            major: version.majorVersion,
            minor: version.minorVersion,
            patch: version.patchVersion
        )
    }

    static func isVulnerable(major: Int, minor: Int, patch: Int) -> Bool {
        switch major {
        case 27:
            return minor < 3 || (minor == 3 && patch < 1)
        case 26:
            // iOS 26 没有单独的修复版本，整条 26.x 均未修复。
            return true
        case 18:
            return minor < 7 || (minor == 7 && patch < 13)
        case 17:
            return minor < 7 || (minor == 7 && patch < 12)
        case ..<17:
            return true
        default:
            return false
        }
    }

    static var unsupportedMessage: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let current = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        return "当前系统 iOS \(current) 已修复 CVE-2026-114015。WLOC MITM 支持 iOS 15 及以上、27.3.1 / 18.7.13 / 17.7.12 之前的版本。"
    }
}
