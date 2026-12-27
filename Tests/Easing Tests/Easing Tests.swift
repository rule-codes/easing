import Easing
import Foundation
import Testing

enum `Easing Tests` {}

extension `Easing Tests` {
    fileprivate static func mix(_ from: Double, _ to: Double, _ progress: Double) -> Double {
        from + (to - from) * progress
    }

    fileprivate static func timing(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Bezier<Point<2, Double>> {
        Bezier(start: Point(x: 0, y: 0), control1: Point(x: x1, y: y1), control2: Point(x: x2, y: y2), end: Point(x: 1, y: 1))
    }
}

extension `Easing Tests` {
    @Suite
    struct Curves {
        @Test
        func `An easing turns elapsed time and segment duration into progress`() {
            let late = Easing<Double> { elapsed, duration in elapsed - duration }
            #expect(late.progress(3, 5) == -2)
            #expect(Easing<Double>.linear.progress(1, 4) == 0.25)
            #expect(Easing<Double>.hold.progress(3.9, 4) == 0)
            let square = Easing<Double>(fraction: { $0 * $0 })
            #expect(square.progress(1, 4) == 0.0625)
            #expect(square.progress(2, 8) == 0.0625)
        }

        @Test
        func `A Bezier easing maps the curve's x to its y`() throws {
            let curves = [(0.25, 0.1, 0.25, 1.0), (0.42, 0.0, 0.58, 1.0), (0.0, 0.0, 1.0, 1.0), (0.9, -0.4, 0.1, 1.6), (1.0, 0.2, 0.3, 1.0)]
            for (x1, y1, x2, y2) in curves {
                let curve = `Easing Tests`.timing(x1, y1, x2, y2)
                let easing = try Easing<Double>.bezier(curve)
                let points = (1..<64).map { step in
                    curve.value(at: Double(step) / 64) { from, to, parameter in
                        Point(x: `Easing Tests`.mix(from.x, to.x, parameter), y: `Easing Tests`.mix(from.y, to.y, parameter))
                    }
                }
                #expect(points.allSatisfy { abs(easing.progress($0.x, 1) - $0.y) < 1e-9 })
            }
        }

        @Test
        func `A Bezier easing starts at zero, ends at one and holds both beyond its ends`() throws {
            let ease = try Easing<Double>.bezier(`Easing Tests`.timing(0.25, 0.1, 0.25, 1))
            #expect(ease.progress(0, 2) == 0)
            #expect(ease.progress(2, 2) == 1)
            #expect(ease.progress(-1, 2) == 0)
            #expect(ease.progress(3, 2) == 1)
            #expect(abs(ease.progress(1, 2) - 0.8024033877) < 1e-9)
            let diagonal = try Easing<Double>.bezier(`Easing Tests`.timing(1.0 / 3, 1.0 / 3, 2.0 / 3, 2.0 / 3))
            #expect((1..<32).allSatisfy { abs(diagonal.progress(Double($0), 32) - Double($0) / 32) < 1e-15 })
            let symmetric = try Easing<Double>.bezier(`Easing Tests`.timing(0.42, 0, 0.58, 1))
            #expect((1..<32).allSatisfy { abs(symmetric.progress(Double($0), 32) + symmetric.progress(Double(32 - $0), 32) - 1) < 1e-12 })
            #expect(abs(symmetric.progress(1, 2) - 0.5) < 1e-15)
        }

        @Test
        func `A Bezier easing is a cubic from the origin to one, one whose x never turns back`() {
            let point = Point<2, Double>(x: 0.5, y: 0.5)
            #expect(throws: Easing<Double>.Error.degree) {
                try Easing<Double>.bezier(Bezier(start: Point(x: 0, y: 0), control: point, end: Point(x: 1, y: 1)))
            }
            #expect(throws: Easing<Double>.Error.endpoints) {
                try Easing<Double>.bezier(Bezier(start: Point(x: 0, y: 0.1), control1: point, control2: point, end: Point(x: 1, y: 1)))
            }
            #expect(throws: Easing<Double>.Error.endpoints) {
                try Easing<Double>.bezier(Bezier(start: Point(x: 0, y: 0), control1: point, control2: point, end: Point(x: 2, y: 1)))
            }
            #expect(throws: Easing<Double>.Error.endpoints) {
                try Easing<Double>.bezier(`Easing Tests`.timing(0.5, .infinity, 0.5, 1))
            }
            #expect(throws: Easing<Double>.Error.monotone) {
                try Easing<Double>.bezier(`Easing Tests`.timing(1.2, 0, 0.5, 1))
            }
            #expect(throws: Easing<Double>.Error.monotone) {
                try Easing<Double>.bezier(`Easing Tests`.timing(0.5, 0, -0.1, 1))
            }
            #expect(throws: Easing<Double>.Error.monotone) {
                try Easing<Double>.bezier(`Easing Tests`.timing(.nan, 0, 0.5, 1))
            }
        }

        @Test
        func `A spring easing follows elapsed time alone, from zero toward one`() throws {
            let spring = try Spring(frequency: 12.0, ratio: 0.4)
            let easing = Easing<Double>.spring(spring)
            #expect(easing.progress(0, 1) == 0)
            #expect(easing.progress(0.3, 1) == easing.progress(0.3, 100))
            #expect(easing.progress(0.3, 1) == 1 - spring.displacement(at: 0.3))
            #expect((1...60).contains { easing.progress(Double($0) / 60, 1) > 1 })
            #expect(abs(easing.progress(5, 1) - 1) < 1e-9)
            let thrown = Easing<Double>.spring(spring, velocity: 6)
            let step = 1e-6
            #expect(abs(thrown.progress(step, 1) / step - 6) < 1e-3)
        }

        @Test
        func `A spring easing from frequency and ratio is the easing of that spring`() throws {
            let spring = try Spring(frequency: 12.0, ratio: 0.4)
            let short = try Easing<Double>.spring(frequency: 12, ratio: 0.4, velocity: 3)
            let long = Easing<Double>.spring(spring, velocity: 3)
            #expect([0, 0.05, 0.3, 2].allSatisfy { short.progress($0, 1) == long.progress($0, 1) })
        }
    }
}

extension `Easing Tests` {
    @Suite
    struct Shorthand {
        @Test
        func `Four numbers make the Bezier easing the curve through them would`() throws {
            let numbers = Easing<Double>.bezier(0.16, 1, 0.3, 1)
            let curve = try Easing<Double>.bezier(`Easing Tests`.timing(0.16, 1, 0.3, 1))
            #expect((0...40).allSatisfy { numbers.progress(Double($0), 40) == curve.progress(Double($0), 40) })
        }

        @Test
        func `Named easings run from zero to one, hold beyond their ends, and have their shapes`() {
            let easings: [Easing<Double>] = [.smooth, .power(1), .power(2), .power(2).reversed, .power(2).symmetric, .power(3), .power(4).reversed, .power(3).symmetric]
            for easing in easings {
                #expect(easing.progress(0, 1) == 0 && easing.progress(1, 1) == 1)
                #expect(easing.progress(-1, 1) == 0 && easing.progress(2, 1) == 1)
                #expect((0..<32).allSatisfy { easing.progress(Double($0), 32) <= easing.progress(Double($0 + 1), 32) })
            }
            #expect(Easing<Double>.smooth.progress(1, 4) == 0.15625)
            #expect(Easing<Double>.smooth.progress(1, 2) == 0.5)
            #expect(Easing<Double>.power(3).progress(1, 2) == 0.125)
            #expect(Easing<Double>.power(4).reversed.progress(1, 2) == 0.9375)
            #expect(Easing<Double>.power(2).symmetric.progress(1, 4) == 0.125)
            #expect(Easing<Double>.power(2).symmetric.progress(3, 4) == 0.875)
            #expect(Easing<Double>.power(3).symmetric.progress(1, 2) == 0.5)
            #expect((0...32).allSatisfy { Easing<Double>.power(1).progress(Double($0), 32) == Double($0) / 32 })
        }

        @Test
        func `An easing reversed is one minus its progress at the time left, and reversing twice is the easing up to rounding`() throws {
            let curve = try Easing<Double>.bezier(`Easing Tests`.timing(0.7, 0, 0.84, 0))
            for easing in [curve, .smooth, .power(3)] {
                for step in 0...16 {
                    let elapsed = Double(step) / 4
                    #expect(easing.reversed.progress(elapsed, 4) == 1 - easing.progress(4 - elapsed, 4))
                    #expect(abs(easing.reversed.reversed.progress(elapsed, 4) - easing.progress(elapsed, 4)) < 1e-15)
                }
            }
        }

        @Test
        func `A symmetric easing is the easing over the first half and its reverse over the second`() {
            let easing = Easing<Double>.power(3)
            let symmetric = easing.symmetric
            #expect(symmetric.progress(2, 4) == 0.5)
            for step in 0...8 {
                let elapsed = Double(step) / 4
                #expect(symmetric.progress(elapsed, 4) == easing.progress(2 * elapsed, 4) / 2)
                #expect(abs(symmetric.progress(4 - elapsed, 4) - (1 - symmetric.progress(elapsed, 4))) < 1e-15)
            }
        }
    }
}

extension `Easing Tests` {
    @Suite
    struct Additions {
        @Test
        func `A gaussian is one at its center, one over e a width away on either side, and fades beyond`() {
            #expect(Easing<Double>.gaussian(at: 3, center: 3, width: 2) == 1)
            #expect(abs(Easing<Double>.gaussian(at: 5, center: 3, width: 2) - Foundation.exp(-1)) < 1e-12)
            #expect(abs(Easing<Double>.gaussian(at: 1, center: 3, width: 2) - Foundation.exp(-1)) < 1e-12)
            #expect(Easing<Double>.gaussian(at: 9, center: 3, width: 2) < 1e-3)
        }

        @Test
        func `The named curves start at zero and end at one, settle ahead of the clock, depart behind it and glide halfway at half time`() {
            for easing in [Easing<Double>.stroke, .glide, .settle, .depart] {
                #expect(easing.progress(0, 1) == 0 && easing.progress(1, 1) == 1)
                #expect((0..<32).allSatisfy { easing.progress(Double($0), 32) <= easing.progress(Double($0 + 1), 32) })
            }
            #expect((1..<32).allSatisfy { Easing<Double>.settle.progress(Double($0), 32) > Double($0) / 32 })
            #expect((1..<32).allSatisfy { Easing<Double>.depart.progress(Double($0), 32) < Double($0) / 32 })
            #expect(abs(Easing<Double>.glide.progress(1, 2) - 0.5) < 1e-12)
            #expect(Easing<Double>.stroke.progress(1, 4) < 0.25 && Easing<Double>.stroke.progress(3, 4) > 0.75)
        }

        @Test
        func `The smoothstep between two values is the cubic of the fraction, held at both ends`() {
            #expect(Easing<Double>.smoothstep(from: 2, to: 6, at: 3) == 0.15625)
            #expect(Easing<Double>.smoothstep(from: 2, to: 6, at: 4) == 0.5)
            #expect(Easing<Double>.smoothstep(from: 2, to: 6, at: 1) == 0)
            #expect(Easing<Double>.smoothstep(from: 2, to: 6, at: 7) == 1)
        }

        @Test
        func `An easing evaluated at a time is zero until its start, its progress within, and one from its end`() {
            let easing = Easing<Double>.linear
            #expect(easing.evaluated(at: 1, from: 2, over: 4) == 0)
            #expect(easing.evaluated(at: 2, from: 2, over: 4) == 0)
            #expect(easing.evaluated(at: 3, from: 2, over: 4) == 0.25)
            #expect(easing.evaluated(at: 6, from: 2, over: 4) == 1)
            #expect(easing.evaluated(at: 9, from: 2, over: 4) == 1)
        }

        @Test
        func `A value clamped to a range stays in it, and to none in particular stays from zero to one`() {
            #expect(Easing<Double>.clamped(-1) == 0)
            #expect(Easing<Double>.clamped(0.3) == 0.3)
            #expect(Easing<Double>.clamped(2) == 1)
            #expect(Easing<Double>.clamped(0, to: 0.05...0.95) == 0.05)
            #expect(Easing<Double>.clamped(1, to: 0.05...0.95) == 0.95)
        }

        @Test
        func `The smoother easing is the quintic, level at both ends, and its slope is its derivative`() {
            let smoother = Easing<Double>.smoother
            #expect(smoother.progress(0, 1) == 0 && smoother.progress(1, 1) == 1)
            #expect(smoother.progress(-1, 1) == 0 && smoother.progress(2, 1) == 1)
            #expect(smoother.progress(1, 4) == 0.103515625)
            #expect(smoother.progress(1, 2) == 0.5)
            #expect((0..<32).allSatisfy { smoother.progress(Double($0), 32) <= smoother.progress(Double($0 + 1), 32) })
            #expect(Easing<Double>.smootherstep(from: 2, to: 6, at: 3) == 0.103515625)
            #expect(Easing<Double>.smootherstep(from: 2, to: 6, at: 1) == 0)
            #expect(Easing<Double>.smootherstep(from: 2, to: 6, at: 7) == 1)
            #expect(Easing<Double>.Slope.smootherstep(from: 0, to: 1, at: 0.5) == 1.875)
            #expect(Easing<Double>.Slope.smootherstep(from: 0, to: 2, at: 1) == 0.9375)
            #expect(Easing<Double>.Slope.smootherstep(from: 0, to: 1, at: 0) == 0)
            #expect(Easing<Double>.Slope.smootherstep(from: 0, to: 1, at: 1) == 0)
            #expect(Easing<Double>.Slope.smootherstep(from: 0, to: 1, at: -3) == 0)
            let step = 1e-6
            for index in 1..<16 {
                let value = Double(index) / 16
                let rise = Easing<Double>.smootherstep(from: 0, to: 1, at: value + step) - Easing<Double>.smootherstep(from: 0, to: 1, at: value - step)
                #expect(abs(rise / (2 * step) - Easing<Double>.Slope.smootherstep(from: 0, to: 1, at: value)) < 1e-6)
            }
        }

        @Test
        func `A real power is the fraction to that power, held at both ends`() throws {
            let root = try Easing<Double>.power(real: 1.5)
            #expect(root.progress(0, 1) == 0 && root.progress(1, 1) == 1)
            #expect(root.progress(-1, 1) == 0 && root.progress(2, 1) == 1)
            #expect(abs(root.progress(1, 4) - 0.125) < 1e-12)
            let cube = try Easing<Double>.power(real: 3)
            #expect((0...32).allSatisfy { abs(cube.progress(Double($0), 32) - Easing<Double>.power(3).progress(Double($0), 32)) < 1e-12 })
            #expect(try abs(Easing<Double>.power(real: 0.5).progress(1, 4) - 0.5) < 1e-12)
        }

        @Test
        func `A pulse is the positive half of a sine to a power, once a period`() {
            #expect(Easing<Double>.pulse(at: 0, period: 4, power: 8) == 0)
            #expect(Easing<Double>.pulse(at: 1, period: 4, power: 8) == 1)
            #expect(Easing<Double>.pulse(at: 3, period: 4, power: 8) == 0)
            #expect(Easing<Double>.pulse(at: 2.5, period: 4, power: 1) == 0)
            #expect(abs(Easing<Double>.pulse(at: 1, period: 12, power: 2) - 0.25) < 1e-12)
            #expect(abs(Easing<Double>.pulse(at: 5, period: 4, power: 3) - Easing<Double>.pulse(at: 1, period: 4, power: 3)) < 1e-12)
            #expect(Easing<Double>.pulse(at: 0.5, period: 4, power: 8) < Easing<Double>.pulse(at: 0.5, period: 4, power: 2))
        }
    }
}

extension `Easing Tests` {
    @Suite
    struct Edges {
        private static let exponents: [Double] = [0, -1, .nan, .infinity]

        @Test
        func `A real power that is not positive and finite is refused`() {
            for exponent in Self.exponents {
                #expect(throws: Easing<Double>.Error.exponent) { try Easing<Double>.power(real: exponent) }
            }
        }

        @Test
        func `A spring easing refuses the frequency and the ratio that a spring refuses`() {
            #expect(throws: Spring<Double>.Error.stiffness) { try Easing<Double>.spring(frequency: 0, ratio: 0.5) }
            #expect(throws: Spring<Double>.Error.damping) { try Easing<Double>.spring(frequency: 12, ratio: -1) }
        }

        @Test
        func `The zeroth power is one everywhere`() {
            #expect([-1, 0, 0.5, 1, 2].allSatisfy { Easing<Double>.power(0).progress($0, 1) == 1 })
            #expect(Easing<Double>.pulse(at: 3, period: 4, power: 0) == 1)
        }

        @Test
        func `The greatest power is one at the end and zero before it`() {
            let step = Easing<Double>.power(Cardinal(UInt.max))
            #expect(step.progress(1, 1) == 1)
            #expect(step.progress(0.999, 1) == 0)
        }

        @Test
        func `A power is the product of that many fractions`() {
            for exponent in 1...40 as ClosedRange<UInt> {
                let easing = Easing<Double>.power(Cardinal(exponent))
                for step in 0...16 {
                    let fraction = Double(step) / 16
                    let product = (0..<exponent).reduce(1.0) { result, _ in result * fraction }
                    #expect(abs(easing.progress(fraction, 1) - product) <= 1e-14 * product)
                }
            }
        }

        @Test
        func `A pulse of a negative period is the pulse of its mirrored time, and one without a period has no value`() {
            #expect(Easing<Double>.pulse(at: -1, period: -4, power: 2) == 1)
            #expect(Easing<Double>.pulse(at: 1, period: -4, power: 2) == 0)
            #expect(Easing<Double>.pulse(at: 1, period: .infinity, power: 2) == 0)
            #expect(Easing<Double>.pulse(at: 1, period: 0, power: 2).isNaN)
        }

        @Test
        func `An inner point may stand on the first or the last moment`() {
            let step = Easing<Double>.bezier(0, 1, 1, 0)
            #expect(step.progress(0, 1) == 0 && step.progress(1, 1) == 1)
            #expect(abs(step.progress(1, 2) - 0.5) < 1e-12)
        }

        @Test
        func `An evaluated easing leaves its own ends to zero and one`() {
            let half = Easing<Double> { _, _ in 0.5 }
            #expect(half.evaluated(at: 2, from: 2, over: 4) == 0)
            #expect(half.evaluated(at: 3, from: 2, over: 4) == 0.5)
            #expect(half.evaluated(at: 6, from: 2, over: 4) == 1)
        }

        @Test
        func `The second half of a symmetric easing starts at the middle`() {
            let half = Easing<Double> { _, _ in 0.5 }.symmetric
            #expect(half.progress(1.75, 4) == 0.25)
            #expect(half.progress(2, 4) == 0.75)
        }
    }
}
