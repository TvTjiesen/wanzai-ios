import XCTest
@testable import WanzaiCore

final class SkyContrastSolverTests: XCTestCase {
    func testBrightMorningSkySelectsDarkInk() {
        let resolved = SkyContrastSolver.resolveWorstCase(
            backdrops: [RGBColor(hex: 0xA9CBD8), RGBColor(hex: 0xC9DEE5), RGBColor(hex: 0xF4F6FA)],
            surfaceTint: RGBColor(hex: 0xFBFCFE),
            faceAlpha: 0.72
        )
        XCTAssertTrue(resolved.onLightFace)
        XCTAssertEqual(resolved.mainHex, 0x1A1917)
        XCTAssertGreaterThanOrEqual(resolved.worstPrimaryContrast, 4.5)
    }

    func testDarkNightSkyWithTranslucentGlassSelectsLightInk() {
        let resolved = SkyContrastSolver.resolveWorstCase(
            backdrops: [RGBColor(hex: 0x0A1226), RGBColor(hex: 0x1A243E), RGBColor(hex: 0x263252)],
            surfaceTint: RGBColor(hex: 0x1E2224),
            faceAlpha: 0.56
        )
        XCTAssertFalse(resolved.onLightFace)
        XCTAssertEqual(resolved.mainHex, 0xF2EFE7)
        XCTAssertGreaterThanOrEqual(resolved.worstPrimaryContrast, 4.5)
    }

    func testContrastIsSymmetricAndWhiteOnBlackIs21() {
        let c = SkyContrastSolver.wcagContrast(RGBColor(hex: 0xFFFFFF), RGBColor(hex: 0x000000))
        XCTAssertEqual(c, 21.0, accuracy: 0.01)
    }
}
