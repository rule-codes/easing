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
            for _ in 0...Scalar.significandBitCount {
                let middle = (low + high) / 2
                if Self.cubic(across.0, across.1, at: middle) < fraction { low = middle } else { high = middle }
            }
            return Self.cubic(up.0, up.1, at: (low + high) / 2)
        }
    }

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

    public static func spring(frequency: Scalar, ratio: Scalar, velocity: Scalar = 0) -> Self {
        do throws(Spring<Scalar>.Error) {
            return spring(try Spring(frequency: frequency, ratio: ratio), velocity: velocity)
        } catch {
            preconditionFailure("A spring's frequency is positive and finite and its damping ratio finite and not negative")
        }
    }
}

extension Easing {
    public static func bezier(_ x1: Scalar, _ y1: Scalar, _ x2: Scalar, _ y2: Scalar) -> Self {
        precondition(
            x1 >= 0 && x1 <= 1 && x2 >= 0 && x2 <= 1 && y1.isFinite && y2.isFinite,
            "A timing curve's inner x lies in 0...1 and its inner y is finite"
        )
        return timing(across: (x1, x2), up: (y1, y2))
    }

    @inlinable
    public static var smooth: Self {
        Self { elapsed, duration in
            let u = clamped(elapsed / duration)
            return u * u * (3 - 2 * u)
        }
    }

    public static var stroke: Self { .bezier(0.35, 0, 0.45, 1) }
    public static var glide: Self { .bezier(0.42, 0, 0.58, 1) }
    public static var settle: Self { .bezier(0.16, 1, 0.3, 1) }
    public static var depart: Self { .bezier(0.5, 0, 0.75, 0.6) }

    public static func smoothstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
        let u = clamped((value - start) / (end - start))
        return u * u * (3 - 2 * u)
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
        precondition(exponent >= 1, "An easing's power is at least one")
        return Self { elapsed, duration in raised(clamped(elapsed / duration), to: exponent) }
    }

    public static func power(real exponent: Scalar) -> Self where Scalar: Exponential.`Protocol` {
        precondition(exponent > 0 && exponent.isFinite, "An easing's power is positive and finite")
        return Self { elapsed, duration in
            let u = clamped(elapsed / duration)
            guard u > 0 else { return 0 }
            guard u < 1 else { return 1 }
            return Scalar.exp(exponent * Scalar.log(u))
        }
    }

    public var reversed: Self {
        let progress = progress
        return Self { elapsed, duration in 1 - progress(duration - elapsed, duration) }
    }

    public var symmetric: Self {
        let progress = progress
        return Self { elapsed, duration in
            guard 2 * elapsed >= duration else { return progress(2 * elapsed, duration) / 2 }
            return 1 - progress(2 * (duration - elapsed), duration) / 2
        }
    }

    @usableFromInline
    static func clamped(_ fraction: Scalar) -> Scalar {
        Swift.min(Swift.max(fraction, 0), 1)
    }

    @usableFromInline
    static func quintic(_ u: Scalar) -> Scalar {
        u * u * u * (u * (u * 6 - 15) + 10)
    }

    private static func raised(_ value: Scalar, to power: Cardinal) -> Scalar {
        var result: Scalar = 1
        for _ in 0..<Int(bitPattern: power) { result *= value }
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
        precondition(period > 0 && period.isFinite, "A pulse's period is positive and finite")
        precondition(power >= 1, "A pulse's power is at least one")
        let wave = Scalar.sin(2 * Scalar.pi * time / period)
        return raised(Swift.max(wave, 0), to: power)
    }
}
