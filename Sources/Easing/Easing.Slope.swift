extension Easing {
    public enum Slope {}
}

extension Easing.Slope {
    public static func smootherstep(from start: Scalar, to end: Scalar, at value: Scalar) -> Scalar {
        let u = (value - start) / (end - start)
        guard u > 0, u < 1 else { return 0 }
        let rest = (1 as Scalar) - u
        return (30 as Scalar) * u * u * rest * rest / (end - start)
    }
}
