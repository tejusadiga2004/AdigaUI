// Umbrella module: `import Adiga` gives an app the public modules of the framework, so it does not need one import per
// module. The macOS host and the Skia backend are imported only on macOS, where they are built.
@_exported import AdigaFoundation
@_exported import AdigaGraphics
@_exported import AdigaFramework
@_exported import AdigaPlatform
@_exported import AdigaSkia
#if os(macOS)
@_exported import AdigaMacOS
#endif
