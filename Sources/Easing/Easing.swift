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

    @inlinable
    public static var linear: Self { Self { elapsed, duration in elapsed / duration } }

    @inlinable
    public static var hold: Self { Self { _, _ in 0 } }

    public static func bezier(_ curve: Bezier<Point<2, Scalar>>) throws(Error) -> Self {
        let points = curve.controlPoints
        guard points.count == 4 else { throw .degree }
        guard points[0].x == 0, points[0].y == 0, points[3].x == 1, points[3].y == 1 else { throw .endpoints }
        let across = (points[1].x, points[2].x)
        let up = (points[1].y, points[2].y)
        guard across.0 >= 0, across.0 <= 1, across.1 >= 0, across.1 <= 1 else { throw .monotone }
        guard up.0.isFinite, up.1.isFinite else { throw .endpoints }
        return timing(across: across, up: up)
    }

    private static func timing(across: (Scalar, Scalar), up: (Scalar, Scalar)) -> Self {
        Self { elapsed, duration in
            let fraction = elapsed / duration
            guard fraction > 0 else { return 0 }
            guard fraction < 1 else { return 1 }
            var low: Scalar = 0
            var high: Scalar = 1
            var bits = Scalar.significandBitCount
            while bits >= 0 {
                bits -= 1
                let middle = (low + high) / 2
                if Self.cubic(across.0, across.1, at: middle) < fraction { low = middle } else { high = middle }
            }
            return Self.cubic(up.0, up.1, at: (low + high) / 2)
        }
    }

    private static func cubic(_ first: Scalar, _ second: Scalar, at parameter: Scalar) -> Scalar {
        let rest = (1 as Scalar) - parameter
        let start = first * parameter
        let middle = first * rest + second * parameter
        let end = second * rest + parameter
        return (start * rest + middle * parameter) * rest + (middle * rest + end * parameter) * parameter
    }
}

extension Easing where Scalar: Exponential.`Protocol` & Trigonometry.Circular {
    public static func spring(_ spring: Spring<Scalar>, velocity: Scalar = 0) -> Self {
        let start = Spring<Scalar>.State(displacement: 1, velocity: -velocity)
        return Self { elapsed, _ in (1 as Scalar) - spring.displacement(at: elapsed, from: start) }
    }

    public static func spring(frequency: Scalar, ratio: Scalar, velocity: Scalar = 0) throws(Spring<Scalar>.Error) -> Self {
        spring(try Spring(frequency: frequency, ratio: ratio), velocity: velocity)
    }
}

extension Easing {
    public static func bezier(_ x1: Interval.Unit<Scalar>, _ y1: Scalar, _ x2: Interval.Unit<Scalar>, _ y2: Scalar) -> Self {
        timing(across: (x1.underlying, x2.underlying), up: (y1, y2))
    }

    @inlinable
    public static var smooth: Self {
        Self { elapsed, duration in
            let u = clamped(elapsed / duration)
            return u * u * ((3 as Scalar) - (u + u))
        }
    }

    public static var stroke: Self { timing(across: (0.35, 0.45), up: (0, 1)) }
    public static var glide: Self { timing(across: (0.42, 0.58), up: (0, 1)) }
    public static var settle: Self { timing(across: (0.16, 0.3), up: (1, 1)) }
    public static var depart: Self { timing(across: (0.5, 0.75), up: (0, 0.6)) }

    public static func smoothstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
        let u = clamped((value - start) / (end - start))
        return u * u * ((3 as Scalar) - (u + u))
    }

    @inlinable
    public static var smoother: Self {
        Self { elapsed, duration in quintic(clamped(elapsed / duration)) }
    }

    public static func smootherstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
        quintic(clamped((value - start) / (end - start)))
    }

    public func evaluated(at time: Scalar, from start: Scalar, over duration: Scalar) -> Scalar {
        guard time > start else { return 0 }
        guard time < start + duration else { return 1 }
        return progress(time - start, duration)
    }

    public static func clamped(_ value: Scalar, to range: ClosedRange<Scalar> = 0...1) -> Scalar {
        Swift.min(Swift.max(value, range.lowerBound), range.upperBound)
    }

    public static func power(_ exponent: Cardinal) -> Self {
        Self { elapsed, duration in raised(clamped(elapsed / duration), to: exponent) }
    }

    public static func power(real exponent: Scalar) throws(Error) -> Self where Scalar: Exponential.`Protocol` {
        guard exponent > 0, exponent.isFinite else { throw .exponent }
        return Self { elapsed, duration in
            let u = clamped(elapsed / duration)
            guard u > 0 else { return 0 }
            return Scalar.exp(exponent * Scalar.log(u))
        }
    }

    public var reversed: Self {
        let progress = progress
        return Self { elapsed, duration in (1 as Scalar) - progress(duration - elapsed, duration) }
    }

    public var symmetric: Self {
        let progress = progress
        return Self { elapsed, duration in
            let doubled = elapsed + elapsed
            guard doubled >= duration else { return progress(doubled, duration) / 2 }
            let left = duration - elapsed
            return (1 as Scalar) - progress(left + left, duration) / 2
        }
    }

    @usableFromInline
    static func clamped(_ fraction: Scalar) -> Scalar {
        Swift.min(Swift.max(fraction, 0), 1)
    }

    @usableFromInline
    static func quintic(_ u: Scalar) -> Scalar {
        u * u * u * (u * (u * (6 as Scalar) - (15 as Scalar)) + (10 as Scalar))
    }

    private static func raised(_ value: Scalar, to power: Cardinal) -> Scalar {
        var rest = UInt(power)
        guard rest > 0 else { return 1 }
        var square = value
        while rest & 1 == 0 {
            square *= square
            rest >>= 1
        }
        var result = square
        rest >>= 1
        while rest > 0 {
            square *= square
            if rest & 1 == 1 { result *= square }
            rest >>= 1
        }
        return result
    }
}

extension Easing where Scalar: Exponential.`Protocol` {
    public static func gaussian(at time: Scalar, center: Scalar, width: Scalar) -> Scalar {
        let offset = (time - center) / width
        return Scalar.exp(-offset * offset)
    }
}

extension Easing where Scalar: Trigonometry.Circular {
    public static func pulse(at time: Scalar, period: Scalar, power: Cardinal) -> Scalar {
        let wave = Scalar.sin((Scalar.pi + Scalar.pi) * time / period)
        return raised(Swift.max(wave, 0), to: power)
    }
}
