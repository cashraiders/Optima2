import Foundation

struct ForgeSpectrum {
    let magnitudes: [Double]
    let binWidth: Double
    let peak: Int?

    init(_ values: [Double], step: Double) {
        var size = 1
        while size < values.count { size <<= 1 }
        guard values.count > 2, step.isFinite && step > 0 else {
            magnitudes = []
            binWidth = 0
            peak = nil
            return
        }
        let mean = values.reduce(0, +) / Double(values.count)
        let swing = (values.max() ?? 0) - (values.min() ?? 0)
        let resolution = 1 / (step * Double(size))
        binWidth = resolution
        if swing <= 1e-10 {
            magnitudes = Array(repeating: 0, count: size / 2 + 1)
            peak = nil
            return
        }

        var real = Array(repeating: 0.0, count: size)
        var imaginary = real
        var weight = 0.0
        for index in values.indices {
            let window = 0.5 - 0.5 * cos(2 * .pi * Double(index) / Double(values.count - 1))
            real[index] = (values[index] - mean) * window
            weight += window
        }
        var reversed = 0
        for index in 1..<size {
            var bit = size >> 1
            while reversed & bit != 0 {
                reversed ^= bit
                bit >>= 1
            }
            reversed ^= bit
            if index < reversed { real.swapAt(index, reversed) }
        }
        var span = 2
        while span <= size {
            let angle = -2 * Double.pi / Double(span)
            let cosine = cos(angle), sine = sin(angle)
            for block in stride(from: 0, to: size, by: span) {
                var wr = 1.0, wi = 0.0
                for index in block..<(block + span / 2) {
                    let other = index + span / 2
                    let vr = real[other] * wr - imaginary[other] * wi
                    let vi = real[other] * wi + imaginary[other] * wr
                    real[other] = real[index] - vr
                    imaginary[other] = imaginary[index] - vi
                    real[index] += vr
                    imaginary[index] += vi
                    (wr, wi) = (wr * cosine - wi * sine, wr * sine + wi * cosine)
                }
            }
            span <<= 1
        }
        let amplitudes = (0...size / 2).map { index in
            let sideband = (index == 0 || index == size / 2) ? 1.0 : 2.0
            return sideband * hypot(real[index], imaginary[index]) / weight
        }
        magnitudes = amplitudes
        peak = amplitudes.indices.dropFirst().max { amplitudes[$0] < amplitudes[$1] }
    }
}
