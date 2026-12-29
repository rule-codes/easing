# easing

Use this package when something must go from start to end over a span of time along a chosen curve rather than straight, such as one step of an animation.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/easing", branch: "main")`
- `.product(name: "Easing", package: "easing")`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Easing` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Easing

- `Easing` (struct)
- `Easing.Error` (enum)
- `Easing.Slope` (enum)
