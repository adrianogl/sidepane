import Foundation
import Testing
@testable import SidePaneKit

struct PencilConversionTests {
    @Test func pressureScalesAndClamps() {
        #expect(PencilConversion.pressure(force: 2, maximumForce: 4, isTouching: true) == 32768)
        #expect(PencilConversion.pressure(force: 4, maximumForce: 4, isTouching: true) == 65535)
        #expect(PencilConversion.pressure(force: 9, maximumForce: 4, isTouching: true) == 65535)
        #expect(PencilConversion.pressure(force: 0.001, maximumForce: 4, isTouching: true) == 16)
    }

    @Test func pressureIsFullWithoutForceSensor() {
        #expect(PencilConversion.pressure(force: 0, maximumForce: 0, isTouching: true) == 65535)
        #expect(PencilConversion.pressure(force: 1, maximumForce: -1, isTouching: true) == 65535)
        #expect(PencilConversion.pressure(force: 0, maximumForce: 4, isTouching: true) == 65535)
    }

    @Test func pressureIsZeroWhenHovering() {
        #expect(PencilConversion.pressure(force: 3, maximumForce: 4, isTouching: false) == 0)
        #expect(PencilConversion.pressure(force: 0, maximumForce: 0, isTouching: false) == 0)
    }

    @Test func uprightPencilHasNoTilt() {
        let tilt = PencilConversion.tilt(altitude: .pi / 2, azimuth: 1.3)
        #expect(tilt.x == 0)
        #expect(tilt.y == 0)
    }

    @Test func flatPencilTowardsPositiveXTiltsRight() {
        let tilt = PencilConversion.tilt(altitude: 0, azimuth: 0)
        #expect(tilt.x == 32767)
        #expect(tilt.y == 0)
    }

    @Test func flatPencilTowardsPositiveYTiltsDown() {
        let tilt = PencilConversion.tilt(altitude: 0, azimuth: .pi / 2)
        #expect(tilt.x == 0)
        #expect(tilt.y == 32767)
    }

    @Test func flatPencilTowardsNegativeXTiltsLeft() {
        let tilt = PencilConversion.tilt(altitude: 0, azimuth: .pi)
        #expect(tilt.x == -32767)
        #expect(tilt.y == 0)
    }

    @Test func rotationWrapsIntoOneTurn() {
        #expect(PencilConversion.rotation(radians: 0) == 0)
        #expect(PencilConversion.rotation(radians: .pi) == 32768)
        #expect(PencilConversion.rotation(radians: 2 * .pi) == 0)
        #expect(PencilConversion.rotation(radians: -.pi / 2) == 49152)
        #expect(PencilConversion.rotation(radians: .nan) == 0)
    }

    @Test func decodesBackToDoubles() {
        #expect(PencilConversion.pressure(0) == 0)
        #expect(PencilConversion.pressure(65535) == 1)
        #expect(PencilConversion.tilt(32767) == 1)
        #expect(PencilConversion.tilt(-32767) == -1)
        #expect(PencilConversion.tilt(-32768) == -1)
        #expect(PencilConversion.rotationDegrees(32768) == 180)
        #expect(PencilConversion.rotationDegrees(0) == 0)
    }
}
