import Foundation
import Testing
import UniformTypeIdentifiers
@testable import Shimu

@Suite("壁纸拖拽数据类型")
@MainActor
struct WallpaperReorderPayloadTests {
    @Test("主应用声明专用拖拽类型并继承 public.data")
    func declaresExportedContentType() throws {
        let declarations = try #require(
            Bundle.main.object(forInfoDictionaryKey: "UTExportedTypeDeclarations")
                as? [[String: Any]]
        )
        let matchingDeclarations = declarations.filter { declaration in
            declaration["UTTypeIdentifier"] as? String
                == WallpaperReorderPayload.contentType.identifier
        }
        #expect(matchingDeclarations.count == 1)

        let declaration = try #require(matchingDeclarations.first)
        let conformances = try #require(declaration["UTTypeConformsTo"] as? [String])
        #expect(conformances.contains(UTType.data.identifier))
    }
}
