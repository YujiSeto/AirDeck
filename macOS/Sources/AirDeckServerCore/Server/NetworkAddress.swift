import Darwin
import Foundation

public enum NetworkAddress {
    /// Returns the best local IPv4 address on Wi-Fi / Ethernet interfaces (prefers en0, then en1..en9, then others).
    public static func primaryLocalIPv4() -> String? {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let firstAddr = ifaddrPointer else {
            return nil
        }
        defer { freeifaddrs(ifaddrPointer) }

        var candidates: [(priority: Int, address: String)] = []
        var pointer: UnsafeMutablePointer<ifaddrs>? = firstAddr

        while let current = pointer {
            defer { pointer = current.pointee.ifa_next }

            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0
            guard isUp && isRunning && !isLoopback else { continue }

            guard let addr = current.pointee.ifa_addr,
                  addr.pointee.sa_family == UInt8(AF_INET) else {
                continue
            }

            let name = String(cString: current.pointee.ifa_name)
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                addr,
                socklen_t(addr.pointee.sa_len),
                &hostname,
                socklen_t(hostname.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            guard result == 0 else { continue }
            let ip = String(cString: hostname)
            // Ignore link-local 169.254.x.x
            if ip.hasPrefix("169.254.") { continue }

            let priority: Int
            if name == "en0" {
                priority = 0
            } else if name == "en1" {
                priority = 1
            } else if name.hasPrefix("en") {
                priority = 2
            } else if name.hasPrefix("bridge") {
                priority = 3
            } else if name.hasPrefix("utun") {
                priority = 5 // VPN / Tailscale fallback
            } else {
                priority = 4
            }

            candidates.append((priority, ip))
        }

        return candidates.sorted { $0.priority < $1.priority }.first?.address
    }

    public static func hostDisplayName() -> String {
        Host.current().localizedName ?? ProcessInfo.processInfo.hostName
    }
}
