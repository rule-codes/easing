extension Easing {
    /// How fast the steps of an easing rise, per unit of the value they are taken at.
    public enum Slope {
        /// How fast ``Easing/smootherstep(from:to:at:)`` rises at `value`, per unit of `value`: 30u²(1 − u)² over
        /// `end − start` inside the span, and zero outside it.
        public static func smootherstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
            let u = (value - start) / (end - start)
            guard u > 0, u < 1 else { return 0 }
            let rest = 1 - u
            return 30 * u * u * rest * rest / (end - start)
        }
    }
}
