import Darwin

/// Looks up a C function in a private system framework. Returns nil when the framework or symbol is gone,
/// so a macOS update degrades the feature instead of crashing.
nonisolated enum PrivateFrameworkSymbol {
    static func load<Function>(_ name: String, from frameworkPath: String, as _: Function.Type) -> Function? {
        // Keep returned function pointers valid while balancing each lookup's open count.
        guard let handle = dlopen(frameworkPath, RTLD_LAZY | RTLD_NODELETE) else { return nil }
        defer { dlclose(handle) }
        guard let symbol = dlsym(handle, name) else { return nil }
        return unsafeBitCast(symbol, to: Function.self)
    }
}
