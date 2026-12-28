import XCTest
@testable import WanzaiCore

final class GrokBallEngineTests: XCTestCase {
    func testAllTwelveStatesEmit48FiniteParallelEyePoints() {
        for state in GrokBallState.allCases {
            let face = GrokBallFace.of(state)
            let left = GrokBallFace.eyePoints(for: face, centerX: -GrokBallFace.eyeCenterX)
            let right = GrokBallFace.eyePoints(for: face, centerX: GrokBallFace.eyeCenterX)
            XCTAssertEqual(left.count, 48, "state \(state)")
            XCTAssertEqual(right.count, 48, "state \(state)")
            for (l, r) in zip(left, right) {
                XCTAssertTrue(l.x.isFinite && l.y.isFinite && r.x.isFinite && r.y.isFinite)
                // Parallel horizontal stadiums: corresponding vertices share identical Y coordinate.
                XCTAssertEqual(l.y, r.y, accuracy: 1e-9, "tilt detected in \(state)")
            }
        }
    }

    func testSpinSpringIsCriticallyDampedAndSettlesToFullTurn() {
        var spring = GrokBallSpin.Spring()
        var maxAngle = 0.0
        for _ in 0..<240 {
            spring = GrokBallSpin.step(spring, elapsed: 1.0 / 120.0)
            maxAngle = max(maxAngle, spring.angle)
        }
        XCTAssertTrue(spring.settled)
        XCTAssertEqual(spring.angle, GrokBallSpin.turn, accuracy: 0.015)
        // Critical damping (zeta = 1.0) should not overshoot meaningfully.
        XCTAssertLessThanOrEqual(maxAngle, GrokBallSpin.turn + 0.02)
    }

    func testSphericalProjectionCullsLimbAndForeshortens() {
        let front = GrokBallSpin.project(centerX: 0.145, centerY: 0.0, yaw: 0.0)
        XCTAssertTrue(front.visible)
        XCTAssertEqual(front.scaleX, 1.0, accuracy: 0.01)

        let side = GrokBallSpin.project(centerX: 0.145, centerY: 0.0, yaw: 0.9)
        XCTAssertTrue(side.visible)
        XCTAssertLessThan(side.scaleX, 1.0)

        let back = GrokBallSpin.project(centerX: 0.145, centerY: 0.0, yaw: Double.pi)
        XCTAssertFalse(back.visible)
    }

    func testRibbonAlphaAndSmoothFilter() {
        XCTAssertGreaterThan(GrokBallSpin.ribbonAlpha(seconds: 0.2, velocity: 4.0), 0.3)
        XCTAssertEqual(GrokBallSpin.ribbonAlpha(seconds: 0.2, velocity: 0.2), 0.0)
        XCTAssertEqual(GrokBallSpin.ribbonAlpha(seconds: 1.8, velocity: 5.0), 0.0)

        let next = GrokBallSpin.smooth(current: 0.0, target: 1.0, dt: 0.016)
        XCTAssertGreaterThan(next, 0.05)
        XCTAssertLessThan(next, 0.5)
    }

    func testHomeHeroParallaxIsAsymmetricAndClamped() {
        let p = HomeHeroParallax.from(offsetX: 12.0, offsetY: 12.0, contact: true)
        XCTAssertEqual(p.dateX, -0.96, accuracy: 1e-6)
        XCTAssertEqual(p.cardX, 0.96, accuracy: 1e-6)
        XCTAssertEqual(p.contactLiftY, -1.5, accuracy: 1e-6)

        let clamped = HomeHeroParallax.from(offsetX: 100.0, offsetY: -100.0, contact: false)
        XCTAssertEqual(clamped.dateX, -1.0)
        XCTAssertEqual(clamped.cardX, 1.0)
        XCTAssertEqual(clamped.contactLiftY, 0.0)
    }
}
