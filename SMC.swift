import IOKit

/// Reads temperature keys from the System Management Controller.
final class SMC {
    private static let messageSize = 80
    private var connection: io_connect_t = 0

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
    }

    deinit { IOServiceClose(connection) }

    /// Value of a four-letter key that holds a 32-bit float, or nil if this Mac does not have it.
    func float(_ key: String) -> Double? {
        // Byte offsets in the driver's message: key 0, value size 28, value type 32, result 40, command 42, value 48.
        var message = [UInt8](repeating: 0, count: SMC.messageSize)
        write(SMC.code(key), to: &message, at: 0)
        message[42] = 9 // get key info
        guard let info = send(message), read(info, at: 28) == 4, read(info, at: 32) == SMC.code("flt ") else { return nil }
        write(4, to: &message, at: 28)
        message[42] = 5 // read value
        guard let reply = send(message) else { return nil }
        return Double(Float(bitPattern: read(reply, at: 48)))
    }

    private func send(_ message: [UInt8]) -> [UInt8]? {
        var reply = [UInt8](repeating: 0, count: SMC.messageSize)
        var size = SMC.messageSize
        let result = IOConnectCallStructMethod(connection, 2, message, SMC.messageSize, &reply, &size)
        return result == KERN_SUCCESS && reply[40] == 0 ? reply : nil
    }

    private static func code(_ text: String) -> UInt32 { text.utf8.reduce(0) { $0 << 8 | UInt32($1) } }

    private func read(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        (0..<4).reduce(0) { $0 | UInt32(bytes[offset + $1]) << (8 * UInt32($1)) }
    }

    private func write(_ value: UInt32, to bytes: inout [UInt8], at offset: Int) {
        for i in 0..<4 { bytes[offset + i] = UInt8(truncatingIfNeeded: value >> (8 * UInt32(i))) }
    }
}
