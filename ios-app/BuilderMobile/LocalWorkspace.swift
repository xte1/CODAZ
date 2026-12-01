import Foundation
import Combine
import ZIPFoundation

struct LocalProject: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var kind: String
    var createdAt: Date
    var modifiedAt: Date
    var folderName: String

    var displayKind: String {
        switch kind {
        case "ios": return "تطبيق iOS"
        case "android": return "تطبيق Android"
        case "web": return "موقع ويب"
        case "python": return "مشروع Python"
        default: return "مشروع برمجي"
        }
    }
}

@MainActor
final class LocalWorkspace: ObservableObject {
    @Published private(set) var projects: [LocalProject] = []
    @Published var lastError: String?

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder = {
        let value = JSONEncoder()
        value.outputFormatting = [.prettyPrinted, .sortedKeys]
        value.dateEncodingStrategy = .iso8601
        return value
    }()
    private let decoder: JSONDecoder = {
        let value = JSONDecoder()
        value.dateDecodingStrategy = .iso8601
        return value
    }()

    var appFolder: URL { fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("AZAWY CODER", isDirectory: true) }
    var projectsFolder: URL { appFolder.appendingPathComponent("المشاريع", isDirectory: true) }
    var exportsFolder: URL { appFolder.appendingPathComponent("التصدير", isDirectory: true) }
    var ipaFolder: URL { exportsFolder.appendingPathComponent("IPA", isDirectory: true) }
    var apkFolder: URL { exportsFolder.appendingPathComponent("APK", isDirectory: true) }

    init() {
        do { try prepareFolders(); reload() }
        catch { lastError = error.localizedDescription }
    }

    func prepareFolders() throws {
        for url in [appFolder, projectsFolder, exportsFolder, ipaFolder, apkFolder] {
            try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        let readme = appFolder.appendingPathComponent("اقرأني.txt")
        if !fileManager.fileExists(atPath: readme.path) {
            try "AZAWY CODER\nالمشاريع: المشاريع\nملفات التصدير: التصدير/IPA و التصدير/APK\nيتم حفظ مشاريعك محلياً على هذا الجهاز.".write(to: readme, atomically: true, encoding: .utf8)
        }
    }

    func reload() {
        do {
            try prepareFolders()
            let urls = try fileManager.contentsOfDirectory(at: projectsFolder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles])
            projects = urls.compactMap { folder in
                let manifest = folder.appendingPathComponent(".azawy-project.json")
                guard let data = try? Data(contentsOf: manifest), var project = try? decoder.decode(LocalProject.self, from: data) else { return nil }
                return project
            }.sorted { $0.modifiedAt > $1.modifiedAt }
        } catch { lastError = error.localizedDescription }
    }

    func createProject(name rawName: String, kind: String) throws -> LocalProject {
        let clean = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { throw WorkspaceError.invalidName }
        let safe = clean.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let folderName = "\(safe)-\(UUID().uuidString.prefix(6))"
        let folder = projectsFolder.appendingPathComponent(folderName, isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let project = LocalProject(id: UUID(), name: clean, kind: kind, createdAt: Date(), modifiedAt: Date(), folderName: folderName)
        let starter = starterFiles(for: kind, name: clean)
        for (path, content) in starter {
            let target = folder.appendingPathComponent(path)
            try fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(content.utf8).write(to: target, options: .atomic)
        }
        try saveManifest(project, in: folder)
        reload()
        return project
    }

    func projectURL(_ project: LocalProject) -> URL { projectsFolder.appendingPathComponent(project.folderName, isDirectory: true) }

    func listFiles(in project: LocalProject) throws -> [URL] {
        let root = projectURL(project)
        guard let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) else { return [] }
        return enumerator.compactMap { $0 as? URL }.filter { url in
            guard url.lastPathComponent != ".azawy-project.json", let values = try? url.resourceValues(forKeys: [.isDirectoryKey]) else { return false }
            return values.isDirectory != true
        }.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    func readFile(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func saveFile(_ content: String, to url: URL, project: LocalProject) throws {
        let root = projectURL(project).standardizedFileURL
        let target = url.standardizedFileURL
        guard target.path.hasPrefix(root.path + "/") else { throw WorkspaceError.invalidPath }
        try Data(content.utf8).write(to: target, options: .atomic)
        var updated = project
        updated.modifiedAt = Date()
        try saveManifest(updated, in: root)
        reload()
    }

    func createFile(named rawName: String, in project: LocalProject) throws -> URL {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.contains("/"), !name.contains("..") else { throw WorkspaceError.invalidName }
        let url = projectURL(project).appendingPathComponent(name)
        guard !fileManager.fileExists(atPath: url.path) else { throw WorkspaceError.alreadyExists }
        try Data().write(to: url, options: .atomic)
        reload()
        return url
    }

    func exportProject(_ project: LocalProject) throws -> URL {
        let source = projectURL(project)
        let destination = exportsFolder.appendingPathComponent("\(project.name)-Sources-\(Int(Date().timeIntervalSince1970)).zip")
        #if canImport(ZIPFoundation)
        try fileManager.zipItem(at: source, to: destination, shouldKeepParent: true)
        return destination
        #else
        throw WorkspaceError.archiveUnavailable
        #endif
    }

    private func saveManifest(_ project: LocalProject, in folder: URL) throws {
        try encoder.encode(project).write(to: folder.appendingPathComponent(".azawy-project.json"), options: .atomic)
    }

    private func starterFiles(for kind: String, name: String) -> [String: String] {
        switch kind {
        case "ios":
            return ["README.md": "# \(name)\nمشروع Swift محلي تم إنشاؤه بواسطة AZAWY CODER.\n", "Sources/ContentView.swift": "import SwiftUI\n\nstruct ContentView: View {\n    var body: some View {\n        VStack(spacing: 16) {\n            Image(systemName: \"swift\").font(.largeTitle)\n            Text(\"\(name)\").font(.title)\n        }\n        .padding()\n    }\n}\n", "Sources/App.swift": "import SwiftUI\n\n@main\nstruct MyApp: App {\n    var body: some Scene {\n        WindowGroup { ContentView() }\n    }\n}\n"]
        case "android":
            return ["README.md": "# \(name)\nمشروع Kotlin محلي.\n", "app/src/main/java/MainActivity.kt": "package com.example.app\n\nimport android.os.Bundle\nimport androidx.activity.ComponentActivity\nimport androidx.activity.compose.setContent\nimport androidx.compose.material3.Text\n\nclass MainActivity : ComponentActivity() {\n    override fun onCreate(savedInstanceState: Bundle?) {\n        super.onCreate(savedInstanceState)\n        setContent { Text(\"\(name)\") }\n    }\n}\n"]
        case "web":
            return ["index.html": "<!doctype html>\n<html lang=\"ar\" dir=\"rtl\">\n<head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>\(name)</title><link rel=\"stylesheet\" href=\"style.css\"></head>\n<body><main><h1>\(name)</h1><p>مرحباً بك في مشروعك الجديد.</p></main><script src=\"app.js\"></script></body>\n</html>", "style.css": "body{font-family:system-ui;background:#101820;color:#fff;margin:0;padding:2rem}main{max-width:720px;margin:auto}", "app.js": "console.log('AZAWY CODER project ready');", "README.md": "# \(name)\n"]
        case "python":
            return ["main.py": "def main():\n    print(\"\(name)\")\n\nif __name__ == \"__main__\":\n    main()\n", "README.md": "# \(name)\n"]
        default:
            return ["README.md": "# \(name)\nمشروع برمجي محلي.\n", "main.js": "console.log('Hello from AZAWY CODER');\n"]
        }
    }
}

enum WorkspaceError: LocalizedError {
    case invalidName, invalidPath, alreadyExists, archiveUnavailable
    var errorDescription: String? {
        switch self {
        case .invalidName: return "اسم الملف أو المشروع غير صالح."
        case .invalidPath: return "المسار خارج مجلد المشروع."
        case .alreadyExists: return "يوجد ملف بهذا الاسم بالفعل."
        case .archiveUnavailable: return "ميزة ضغط ZIP غير متاحة في هذا الإصدار."
        }
    }
}
