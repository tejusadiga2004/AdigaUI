// Umbrella module: `import Adiga` gives an app the public modules of the framework, so it does not need one import per
// module. The platform host is imported only on the platform it runs on: AdigaMacOS on macOS, AdigaWin32 on Windows.
@_exported import AdigaFoundation
@_exported import AdigaGraphics
@_exported import AdigaFramework
@_exported import AdigaPlatform
@_exported import AdigaSkia
#if os(macOS)
@_exported import AdigaMacOS
#elseif os(Windows)
@_exported import AdigaWin32
#endif
