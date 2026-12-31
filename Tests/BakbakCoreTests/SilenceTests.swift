import Testing
@testable import BakbakCore

struct SilenceTests {
    func noise(_ level: Float, seconds: Double) -> [Float] {
        (0..<Int(seconds * 16_000)).map { $0 % 2 == 0 ? level : -level }
    }

    @Test func emptyAndBackgroundNoiseAreSilent() {
        #expect(isSilent([]))
        #expect(isSilent(noise(0.0015, seconds: 2)))
    }

    @Test func aShortQuietWordIsNotSilent() {
        #expect(!isSilent(noise(0.0015, seconds: 1) + noise(0.02, seconds: 0.1) + noise(0.0015, seconds: 1)))
    }
}
