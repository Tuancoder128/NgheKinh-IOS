import Foundation

/**
 Tạo tiếng chuông cho ChantSounds: cộng các hoạ âm tắt dần như chuông đồng thật, rồi thêm tiếng vang của chánh điện.
 Tự tạo âm chứ không dùng file ghi âm, nên không vướng bản quyền.
 */
enum ChantSoundSynthesis {
    private static let sampleRate = 44_100
    /// Độ dài tiếng chuông (giây).
    private static let bellSeconds = 8.0
    /// Hai tần số của một hoạ âm chuông lệch nhau chừng này, tạo tiếng ngân lên xuống khoảng một lần mỗi giây.
    private static let beat = 0.0025

    /**
     Tiếng chuông như chuông bát (chuông gia trì): các hoạ âm không chẵn bội của chuông đồng, hoạ âm cao tắt nhanh hơn,
     âm gốc ngân lâu. Mỗi hoạ âm gồm hai tần số rất gần nhau để tiếng chuông ngân "u… u…" như chuông thật.
     */
    static func bell() -> [Int16] {
        let base = 392.0
        // Tỉ lệ tần số so với âm gốc, độ to và thời gian tắt (giây) của từng hoạ âm.
        let partials: [(ratio: Double, amplitude: Double, decay: Double)] = [
            (1.0, 1.0, 4.5),
            (2.71, 0.5, 2.6),
            (5.12, 0.25, 1.2),
            (8.35, 0.12, 0.5),
        ]
        var random = SeededRandom(seed: 11)
        let length = Int((Double(sampleRate) * bellSeconds).rounded())
        var dry = [Double](repeating: 0, count: length)
        let twoPi = 2 * Double.pi
        for i in 0..<length {
            let t = Double(i) / Double(sampleRate)
            var value = 0.0
            for partial in partials {
                let frequency = base * partial.ratio
                let ring = sin(twoPi * frequency * t) + sin(twoPi * frequency * (1 + beat) * t + 0.7)
                value += partial.amplitude * exp(-t / partial.decay) * ring / 2
            }
            value += 0.2 * exp(-t / 0.004) * (random.nextDouble() * 2 - 1)
            dry[i] = value * min(1, t / 0.002)
        }
        let hall = hallReverb(dry, length: length, feedback: 0.86)
        var samples = [Double](repeating: 0, count: length)
        for i in 0..<length {
            let t = Double(i) / Double(sampleRate)
            let fade = max(0, min(1, (bellSeconds - t) / 1.0))
            samples[i] = (dry[i] + 0.35 * hall[i]) * fade
        }
        return toPcm(samples, peak: 0.85)
    }

    /// File WAV mono 16 bit.
    static func wav(_ samples: [Int16]) -> Data {
        let dataSize = samples.count * 2
        var data = Data(capacity: 44 + dataSize)
        func appendString(_ text: String) { data.append(contentsOf: Array(text.utf8)) }
        func appendUInt32(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        func appendUInt16(_ value: UInt16) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        appendString("RIFF")
        appendUInt32(UInt32(36 + dataSize))
        appendString("WAVE")
        appendString("fmt ")
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(1) // mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2))
        appendUInt16(2)
        appendUInt16(16)
        appendString("data")
        appendUInt32(UInt32(dataSize))
        let littleEndian = samples.map { $0.littleEndian }
        littleEndian.withUnsafeBytes { data.append(contentsOf: $0) }
        return data
    }

    /**
     Tiếng vang trong một gian phòng lớn (cách làm của Schroeder): bốn vòng lặp tiếng có độ trễ khác nhau chạy song
     song, mỗi vòng lọc bớt âm cao như tường gỗ, rồi qua hai bộ làm nhoè để tiếng vang liền.
     */
    private static func hallReverb(_ input: [Double], length: Int, feedback: Double) -> [Double] {
        var combs = [Double](repeating: 0, count: length)
        for (delay, spread) in [(0.0297, 0.0), (0.0371, 0.02), (0.0411, 0.04), (0.0437, 0.06)] {
            var buffer = [Double](repeating: 0, count: Int((delay * Double(sampleRate)).rounded()))
            var index = 0
            var damped = 0.0
            for i in 0..<length {
                let out = buffer[index]
                damped = out * 0.7 + damped * 0.3
                buffer[index] = (i < input.count ? input[i] : 0) + damped * (feedback - spread)
                index = (index + 1) % buffer.count
                combs[i] += out / 4
            }
        }
        var signal = combs
        for delay in [0.005, 0.0017] {
            let source = signal
            var buffer = [Double](repeating: 0, count: Int((delay * Double(sampleRate)).rounded()))
            var index = 0
            var output = [Double](repeating: 0, count: length)
            for i in 0..<length {
                let buffered = buffer[index]
                let out = -0.7 * source[i] + buffered
                buffer[index] = source[i] + 0.7 * out
                index = (index + 1) % buffer.count
                output[i] = out
            }
            signal = output
        }
        return signal
    }

    /// Chuẩn hoá cho tiếng to nhất bằng [peak] (phần của mức to nhất), rồi đổi sang mẫu 16 bit.
    private static func toPcm(_ samples: [Double], peak: Double) -> [Int16] {
        let loudest = samples.reduce(0.0) { max($0, abs($1)) }
        let scale = (loudest > 0 ? 1 / loudest : 1) * peak * Double(Int16.max)
        return samples.map { Int16(($0 * scale).rounded().clamped(Double(Int16.min), Double(Int16.max))) }
    }
}

/// Dãy số ngẫu nhiên cố định theo [seed] (xorshift), để tiếng chuông lần nào tạo cũng như nhau.
private struct SeededRandom {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed &* 0x9E37_79B9_7F4A_7C15 | 1
    }

    mutating func nextDouble() -> Double {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return Double(state >> 11) / Double(UInt64(1) << 53)
    }
}
