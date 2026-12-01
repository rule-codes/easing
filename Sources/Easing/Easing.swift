public struct Easing<Scalar: BinaryFloatingPoint & Sendable>: Sendable {
    public let progress: @Sendable (_ elapsed: Scalar, _ duration: Scalar) -> Scalar

    public init(_ progress: @escaping @Sendable (_ elapsed: Scalar, _ duration: Scalar) -> Scalar) {
        self.progress = progress
    }
}

extension Easing {
    public init(fraction curve: @escaping @Sendable (Scalar) -> Scalar) {
        self.progress = { elapsed, duration in curve(elapsed / duration) }
    }

    public static var linear: Self { Self(fraction: { $0 }) }

    public static var hold: Self { Self { _, _ in 0 } }

    public static func bezier(_ curve: Bezier<Point<2, Scalar>>) throws(Error) -> Self {
        let points = curve.controlPoints
        guard points.count == 4 else { throw .degree }
        guard points[0].x == 0, points[0].y == 0, points[3].x == 1, points[3].y == 1 else { throw .endpoints }
        let across = (points[1].x, points[2].x)
        let up = (points[1].y, points[2].y)
        guard across.0 >= 0, across.0 <= 1, across.1 >= 0, across.1 <= 1 else { throw .monotone }
        guard up.0.isFinite, up.1.isFinite else { throw .endpoints }
        return Self(fraction: { fraction in
            guard fraction > 0 else { return 0 }
            guard fraction < 1 else { return 1 }
            var low: Scalar = 0
            var high: Scalar = 1
            (0...Scalar.significandBitCount).forEach { _ in
                let middle = (low + high) / 2
                if Self.cubic(across.0, across.1, at: middle) < fraction { low = middle } else { high = middle }
            }
            return Self.cubic(up.0, up.1, at: (low + high) / 2)
        })
    }

    /// The cubic Bézier coordinate with end values 0 and 1 and the two control values given, by de Casteljau.
    private static func cubic(_ first: Scalar, _ second: Scalar, at parameter: Scalar) -> Scalar {
        let rest = 1 - parameter
        let start = first * parameter
        let middle = first * rest + second * parameter
        let end = second * rest + parameter
        return (start * rest + middle * parameter) * rest + (middle * rest + end * parameter) * parameter
    }
}

extension Easing where Scalar: Exponential.`Protocol` & Trigonometry.Circular {
    public static func spring(_ spring: Spring<Scalar>, velocity: Scalar = 0) -> Self {
        let start = Spring<Scalar>.State(displacement: 1, velocity: -velocity)
        return Self { elapsed, _ in 1 - spring.displacement(at: elapsed, from: start) }
    }

    /// The spring easing of a spring with a natural frequency and a damping ratio, as `Spring(frequency:ratio:)`.
    ///
    /// For numbers written in source: a frequency that is not positive and finite, or a ratio that is negative
    /// or not finite, traps. A spring built at run time goes through `Spring(frequency:ratio:)`, which throws,
    /// and ``spring(_:velocity:)``.
    public static func spring(frequency: Scalar, ratio: Scalar, velocity: Scalar = 0) -> Self {
        do throws(Spring<Scalar>.Error) {
            return spring(try Spring(frequency: frequency, ratio: ratio), velocity: velocity)
        } catch {
            preconditionFailure("A spring's frequency is positive and finite and its damping ratio finite and not negative")
        }
    }
}

extension Easing {
    /// The timing curve through (0, 0), (`x1`, `y1`), (`x2`, `y2`) and (1, 1), the four numbers a cubic
    /// Bézier timing function is written with.
    ///
    /// For numbers written in source: an inner x outside 0…1 or an inner y that is not finite traps. A curve
    /// built at run time goes through ``bezier(_:)``, which throws.
    public static func bezier(_ x1: Scalar, _ y1: Scalar, _ x2: Scalar, _ y2: Scalar) -> Self {
        let curve = Bezier(start: Point(x: 0, y: 0), control1: Point(x: x1, y: y1), control2: Point(x: x2, y: y2), end: Point(x: 1, y: 1))
        do throws(Error) {
            return try bezier(curve)
        } catch {
            preconditionFailure("A timing curve's inner x lies in 0...1 and its inner y is finite")
        }
    }

    /// Level at both ends: 3u² − 2u³ of the fraction u.
    public static var smooth: Self {
        Self(fraction: { fraction in
            let u = clamped(fraction)
            return u * u * (3 - 2 * u)
        })
    }

    /// Named cubic-Bézier timing curves.
    public static var stroke: Self { .bezier(0.35, 0, 0.45, 1) }
    public static var glide: Self { .bezier(0.42, 0, 0.58, 1) }
    public static var settle: Self { .bezier(0.16, 1, 0.3, 1) }
    public static var depart: Self { .bezier(0.5, 0, 0.75, 0.6) }

    /// Smooth Hermite interpolation over `start...end` at `value`, clamped to 0...1.
    public static func smoothstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
        let u = clamped((value - start) / (end - start))
        return u * u * (3 - 2 * u)
    }

    /// Level at both ends with no jolt: 6u⁵ − 15u⁴ + 10u³ of the fraction u, whose speed and acceleration are
    /// both zero at 0 and at 1.
    public static var smoother: Self {
        Self(fraction: { fraction in quintic(clamped(fraction)) })
    }

    /// ``smoother`` over `start...end` at `value`: 0 at or before `start`, 1 at or after `end`.
    public static func smootherstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
        quintic(clamped((value - start) / (end - start)))
    }


    /// Evaluates the easing at `time` over `[start, start + duration]`, returning 0 before and 1 after.
    public func evaluated(at time: Scalar, from start: Scalar, over duration: Scalar) -> Scalar {
        guard time > start else { return 0 }
        guard time < start + duration else { return 1 }
        return progress(time - start, duration)
    }

    /// Clamps `value` to `range`.
    public static func clamped(_ value: Scalar, to range: ClosedRange<Scalar> = 0...1) -> Scalar {
        Swift.min(Swift.max(value, range.lowerBound), range.upperBound)
    }

    /// The fraction to a whole power of at least one, by multiplication alone: slow to start for a power
    /// above one. ``reversed`` of it is quick to start and ``symmetric`` slow at both ends.
    public static func power(_ exponent: Cardinal) -> Self {
        precondition(exponent >= 1, "An easing's power is at least one")
        return Self(fraction: { fraction in raised(clamped(fraction), to: exponent) })
    }

    /// The fraction to a power above zero, whole or not: slow to start above one and quick to start below
    /// it. Unlike ``power(_:)`` it goes through the exponential and the logarithm, so its bits may differ
    /// between platforms. A power that is not positive and finite traps.
    public static func power(real exponent: Scalar) -> Self where Scalar: Exponential.`Protocol` {
        precondition(exponent > 0 && exponent.isFinite, "An easing's power is positive and finite")
        return Self(fraction: { fraction in
            let u = clamped(fraction)
            guard u > 0 else { return 0 }
            guard u < 1 else { return 1 }
            return Scalar.exp(exponent * Scalar.log(u))
        })
    }

    /// The easing played backwards: one minus its progress at the time left, the progress a segment
    /// needs to retrace this one's values from its end to its start.
    public var reversed: Self {
        let progress = progress
        return Self { elapsed, duration in 1 - progress(duration - elapsed, duration) }
    }

    /// This easing over the first half of the duration and its ``reversed`` over the second, each squeezed
    /// into its half: one half at the middle, and the same shape seen from either end.
    public var symmetric: Self {
        let progress = progress
        return Self { elapsed, duration in
            guard 2 * elapsed >= duration else { return progress(2 * elapsed, duration) / 2 }
            return 1 - progress(2 * (duration - elapsed), duration) / 2
        }
    }

    /// The fraction held to 0…1.
    private static func clamped(_ fraction: Scalar) -> Scalar {
        Swift.min(Swift.max(fraction, 0), 1)
    }

    /// 6u⁵ − 15u⁴ + 10u³, by multiplication alone.
    private static func quintic(_ u: Scalar) -> Scalar {
        u * u * u * (u * (u * 6 - 15) + 10)
    }

    /// A value to a whole power, by multiplication alone.
    private static func raised(_ value: Scalar, to power: Cardinal) -> Scalar {
        var result: Scalar = 1
        (0..<Int(bitPattern: power)).forEach { _ in result *= value }
        return result
    }
}

extension Easing where Scalar: Exponential.`Protocol` {
    /// Gaussian bell curve centered at `center` with scale `width`: exp(-((time - center) / width)²).
    public static func gaussian(at time: Scalar, center: Scalar, width: Scalar) -> Scalar {
        let offset = (time - center) / width
        return Scalar.exp(-offset * offset)
    }
}

extension Easing where Scalar: Trigonometry.Circular {
    /// A pulse once a period: the positive half of the sine of the time's share of the period, to a whole
    /// power of at least one. It is 0 for the second half of each period and, the higher the power, for more
    /// of the first, and 1 at a quarter period. A period that is not positive and finite, or a power below
    /// one, traps.
    public static func pulse(at time: Scalar, period: Scalar, power: Cardinal) -> Scalar {
        precondition(period > 0 && period.isFinite, "A pulse's period is positive and finite")
        precondition(power >= 1, "A pulse's power is at least one")
        let wave = Scalar.sin(2 * Scalar.pi * time / period)
        return raised(Swift.max(wave, 0), to: power)
    }
}
