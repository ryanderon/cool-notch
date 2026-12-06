import Darwin
import Foundation

/// CPU time the whole Mac has spent in each mode since boot, summed over all cores. The kernel counts in
/// 32-bit ticks (100 per second per core), so on a 10-core Mac these wrap about every seven weeks.
nonisolated struct CPUTickCounters: Equatable, Sendable {
    var user: UInt32
    var system: UInt32
    var idle: UInt32
    var nice: UInt32
}

/// Page counts from the kernel's VM statistics, plus what is needed to turn them into bytes.
nonisolated struct MemoryPageCounters: Equatable, Sendable {
    /// Anonymous pages (app memory), purgeable ones included.
    var anonymousPages: UInt64
    var purgeablePages: UInt64
    var wiredPages: UInt64
    var compressorPages: UInt64
    var pageSize: UInt64
    var physicalBytes: UInt64
}

/// Bytes one network interface has moved since it came up. `if_data` keeps these as 32-bit counters,
/// so they wrap every 4 GB.
nonisolated struct InterfaceByteCounters: Equatable, Sendable {
    var received: UInt32
    var sent: UInt32
}

nonisolated enum SystemStatsError: Error, Equatable {
    case hostStatistics(kern_return_t)
    case pageSize(kern_return_t)
    case interfaceList(errno: Int32)
}

/// The only place that talks to Mach and BSD for system counters. It returns raw counters and keeps no
/// state: rates and percentages are computed elsewhere from two readings.
nonisolated struct SystemStatsReader: Sendable {
    /// `mach_host_self()` hands out a new port right on every call, so it is asked for once.
    private let host = mach_host_self()

    func cpuTicks() throws -> CPUTickCounters {
        var load = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &load) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { throw SystemStatsError.hostStatistics(status) }
        // The tuple is indexed by CPU_STATE_USER (0), CPU_STATE_SYSTEM (1), CPU_STATE_IDLE (2), CPU_STATE_NICE (3).
        let ticks = load.cpu_ticks
        return CPUTickCounters(user: ticks.0, system: ticks.1, idle: ticks.2, nice: ticks.3)
    }

    func memoryPages() throws -> MemoryPageCounters {
        var statistics = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let status = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { throw SystemStatsError.hostStatistics(status) }
        var pageSize: vm_size_t = 0
        let pageSizeStatus = host_page_size(host, &pageSize)
        guard pageSizeStatus == KERN_SUCCESS else { throw SystemStatsError.pageSize(pageSizeStatus) }
        return MemoryPageCounters(
            anonymousPages: UInt64(statistics.internal_page_count),
            purgeablePages: UInt64(statistics.purgeable_count),
            wiredPages: UInt64(statistics.wire_count),
            compressorPages: UInt64(statistics.compressor_page_count),
            pageSize: UInt64(pageSize),
            physicalBytes: ProcessInfo.processInfo.physicalMemory
        )
    }

    /// Byte counters per interface name, loopback excluded: traffic the Mac sends to itself is not throughput.
    func networkByteCounters() throws -> [String: InterfaceByteCounters] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { throw SystemStatsError.interfaceList(errno: errno) }
        defer { freeifaddrs(first) }
        var counters: [String: InterfaceByteCounters] = [:]
        var cursor = first
        while let entry = cursor?.pointee {
            cursor = entry.ifa_next
            // Only the link-level entry of an interface carries `if_data`; its address entries do not.
            guard entry.ifa_addr?.pointee.sa_family == sa_family_t(AF_LINK),
                  entry.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  let data = entry.ifa_data else { continue }
            let statistics = data.assumingMemoryBound(to: if_data.self).pointee
            counters[String(cString: entry.ifa_name)] = InterfaceByteCounters(
                received: statistics.ifi_ibytes, sent: statistics.ifi_obytes
            )
        }
        return counters
    }
}
