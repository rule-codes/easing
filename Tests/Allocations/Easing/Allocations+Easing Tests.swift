#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Easing
    import Testing

    extension Allocations {
        static let easing = Easing<Double>.smooth

        @Test
        func `Easing init fraction keeps its curve by hand`() {
            Self.record("Easing.init(fraction:)", expected: 1) { Benchmark.consume(Easing<Double>(fraction: { $0 * $0 })) }
        }

        @Test
        func `Easing stroke keeps its control points by hand`() {
            Self.record("Easing.stroke", expected: 1) { Benchmark.consume(Easing<Double>.stroke) }
        }

        @Test
        func `Easing glide keeps its control points by hand`() {
            Self.record("Easing.glide", expected: 1) { Benchmark.consume(Easing<Double>.glide) }
        }

        @Test
        func `Easing settle keeps its control points by hand`() {
            Self.record("Easing.settle", expected: 1) { Benchmark.consume(Easing<Double>.settle) }
        }

        @Test
        func `Easing depart keeps its control points by hand`() {
            Self.record("Easing.depart", expected: 1) { Benchmark.consume(Easing<Double>.depart) }
        }

        @Test
        func `Easing power keeps its exponent by hand`() {
            Self.record("Easing.power(_:)", expected: 1) { Benchmark.consume(Easing<Double>.power(2)) }
        }

        @Test
        func `Easing power keeps its real exponent by hand`() {
            Self.record("Easing.power(real:)", expected: 1) {
                do throws(Easing<Double>.Error) {
                    Benchmark.consume(try Easing<Double>.power(real: 2.5))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Easing spring keeps its spring and start by hand`() {
            Self.record("Easing.spring(frequency:ratio:velocity:)", expected: 1) {
                do throws(Spring<Double>.Error) {
                    Benchmark.consume(try Easing<Double>.spring(frequency: 2, ratio: 0.5, velocity: 1))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Easing bezier keeps its inner points by hand`() {
            Self.record("Easing.bezier(_:_:_:_:)", expected: 1) {
                Benchmark.consume(Easing<Double>.bezier(0.25, 0.1, 0.25, 1))
            }
        }

        @Test
        func `Easing spring keeps a given spring and its start by hand`() throws {
            let spring = try Spring<Double>(frequency: 2, ratio: 0.5)
            Self.record("Easing.spring(_:velocity:)", expected: 1) {
                Benchmark.consume(Easing<Double>.spring(spring, velocity: 1))
            }
        }

        @Test
        func `Easing reversed keeps its curve by hand`() {
            Self.record("Easing.reversed", expected: 1) { Benchmark.consume(Self.easing.reversed) }
        }

        @Test
        func `Easing symmetric keeps its curve by hand`() {
            Self.record("Easing.symmetric", expected: 1) { Benchmark.consume(Self.easing.symmetric) }
        }
    }
#endif
