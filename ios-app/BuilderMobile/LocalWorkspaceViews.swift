import SwiftUI
import WebKit

struct LocalWorkspaceHomeView: View {
    @StateObject private var workspace = LocalWorkspace()
    @EnvironmentObject private var appModel: AppModel
    @State private var showingCreate = false
    @State private var showingGitHub = false
    @State private var exportedURL: URL?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("AZAWY CODER OS", systemImage: "chevron.left.forwardslash.chevron.right")
                            .font(.title2.bold()).foregroundStyle(.cyan)
                        Text("بيئة برمجة محلية — ملفاتك محفوظة على هذا الجهاز")
                            .font(.subheadline).foregroundStyle(.secondary)
                        HStack {
                            Label("\(workspace.projects.count) مشروع", systemImage: "folder")
                            Spacer()
                            Label("حفظ تلقائي", systemImage: "checkmark.icloud.fill").foregroundStyle(.green)
                        }.font(.caption)
                    }.padding(.vertical, 8)
                }

                Section("مشاريعي المحلية") {
                    if workspace.projects.isEmpty {
                        ContentUnavailableView("لا توجد مشاريع بعد", systemImage: "folder.badge.plus", description: Text("أنشئ مشروع iOS أو Android أو موقعاً وابدأ التعديل دون تسجيل دخول."))
                    } else {
                        ForEach(workspace.projects) { project in
                            NavigationLink {
                                LocalProjectView(project: project, workspace: workspace)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: icon(for: project.kind)).font(.title2).foregroundStyle(.cyan).frame(width: 38)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(project.name).font(.headline)
                                        Text(project.displayKind).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(project.modifiedAt, style: .relative).font(.caption2).foregroundStyle(.secondary)
                                }.padding(.vertical, 4)
                            }
                        }
                    }
                }

                Section("مجلدات الملفات") {
                    Label("AZAWY CODER / المشاريع", systemImage: "folder.fill")
                    Label("AZAWY CODER / التصدير / IPA", systemImage: "doc.zipper")
                    Label("AZAWY CODER / التصدير / APK", systemImage: "android.logo")
                    Text("تظهر هذه المجلدات في تطبيق «الملفات» ضمن «على iPhone الخاص بي» بعد تثبيت التطبيق.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Section("البناء الأصلي") {
                    Label("مصادر iOS وAndroid قابلة للتحرير والتصدير.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("إنشاء IPA أو APK أصلي يتطلب أدوات بناء وتوقيع غير متاحة للتشغيل داخل تطبيق iOS عادي. مجلدا IPA وAPK مخصصان لحفظ ملفات البناء الحقيقية عند توفرها؛ لن ينشئ التطبيق ملفات وهمية.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                if let error = workspace.lastError {
                    Section { Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                }
            }
            .navigationTitle("مساحة العمل")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingGitHub = true } label: { Image(systemName: "arrow.triangle.2.circlepath") }
                    .accessibilityLabel("اتصال GitHub")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingCreate = true } label: { Image(systemName: "plus.circle.fill") }
                    .accessibilityLabel("مشروع جديد")
                }
            }
            .sheet(isPresented: $showingCreate) {
                CreateLocalProjectView(workspace: workspace)
            }
            .sheet(isPresented: $showingGitHub) {
                NavigationStack { ConnectView().environmentObject(appModel) }
            }
            .onAppear { workspace.reload() }
        }
    }

    private func icon(for kind: String) -> String {
        switch kind { case "ios": return "swift"; case "android": return "apps.iphone"; case "web": return "globe"; case "python": return "chevron.left.forwardslash.chevron.right"; default: return "folder" }
    }
}

struct CreateLocalProjectView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var workspace: LocalWorkspace
    @State private var name = ""
    @State private var kind = "ios"
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("معلومات المشروع") {
                    TextField("اسم المشروع", text: $name).textInputAutocapitalization(.words)
                    Picker("نوع المشروع", selection: $kind) {
                        Text("تطبيق iOS — SwiftUI").tag("ios")
                        Text("تطبيق Android — Kotlin").tag("android")
                        Text("موقع ويب — HTML/CSS/JS").tag("web")
                        Text("Python").tag("python")
                        Text("مشروع عام").tag("other")
                    }
                }
                Section {
                    Text("سيُنشأ مجلد مستقل داخل AZAWY CODER/المشاريع، مع ملفات بداية مناسبة لنوع المشروع.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("إنشاء مشروع محلي")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("إنشاء") {
                        do { _ = try workspace.createProject(name: name, kind: kind); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct LocalProjectView: View {
    let project: LocalProject
    @ObservedObject var workspace: LocalWorkspace
    @State private var files: [URL] = []
    @State private var showingNewFile = false
    @State private var exportedURL: URL?
    @State private var error: String?

    var body: some View {
        List {
            Section {
                LabeledContent("النوع", value: project.displayKind)
                LabeledContent("المسار", value: "AZAWY CODER/المشاريع/\(project.folderName)")
            }
            if project.kind == "web" {
                Section {
                    NavigationLink {
                        LocalWebPreviewView(project: project, workspace: workspace)
                    } label: {
                        Label("معاينة الموقع محلياً", systemImage: "eye.fill")
                    }
                }
            }
            Section("ملفات المشروع") {
                if files.isEmpty { Text("المجلد فارغ").foregroundStyle(.secondary) }
                ForEach(files, id: \.path) { file in
                    NavigationLink {
                        LocalCodeEditorView(project: project, fileURL: file, workspace: workspace)
                    } label: {
                        Label(file.lastPathComponent, systemImage: file.hasDirectoryPath ? "folder" : fileIcon(file.pathExtension))
                    }
                }
            }
            Section {
                Button { showingNewFile = true } label: { Label("إنشاء ملف جديد", systemImage: "doc.badge.plus") }
                Button {
                    do { exportedURL = try workspace.exportProject(project) }
                    catch { self.error = error.localizedDescription }
                } label: { Label("تصدير المشروع ZIP", systemImage: "archivebox") }
                if let exportedURL { ShareLink(item: exportedURL) { Label("مشاركة نسخة ZIP", systemImage: "square.and.arrow.up") } }
            }
            if let error { Section { Text(error).foregroundStyle(.red) } }
        }
        .navigationTitle(project.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingNewFile) { NewLocalFileView(project: project, workspace: workspace) { refresh() } }
        .onAppear(perform: refresh)
    }

    private func refresh() { files = (try? workspace.listFiles(in: project)) ?? [] }
    private func fileIcon(_ ext: String) -> String { ["swift":"swift", "kt":"curlybraces", "html":"globe", "css":"paintbrush", "js":"curlybraces", "py":"chevron.left.forwardslash.chevron.right", "json":"curlybraces", "md":"text.alignleft"][ext.lowercased()] ?? "doc.text" }
}

struct NewLocalFileView: View {
    @Environment(\.dismiss) private var dismiss
    let project: LocalProject
    @ObservedObject var workspace: LocalWorkspace
    var onCreated: () -> Void
    @State private var name = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("مثال: ContentView.swift", text: $name).textInputAutocapitalization(.never).autocorrectionDisabled()
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("ملف جديد")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("إنشاء") {
                        do { _ = try workspace.createFile(named: name, in: project); onCreated(); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }.disabled(name.isEmpty)
                }
            }
        }
    }
}

struct LocalCodeEditorView: View {
    let project: LocalProject
    let fileURL: URL
    @ObservedObject var workspace: LocalWorkspace
    @State private var code = ""
    @State private var loadError: String?
    @State private var saveState = "جارٍ التحميل…"
    @State private var saveTask: Task<Void, Never>?
    @FocusState private var editorFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label(fileURL.lastPathComponent, systemImage: "doc.text").font(.caption.bold()).lineLimit(1)
                Spacer()
                Text(saveState).font(.caption2).foregroundStyle(saveState == "تم الحفظ" ? .green : .secondary)
            }.padding(10)
            Divider()
            if let loadError {
                ContentUnavailableView("تعذر فتح الملف", systemImage: "exclamationmark.triangle", description: Text(loadError))
            } else {
                TextEditor(text: $code)
                    .font(.system(size: 14, design: .monospaced))
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($editorFocused)
                    .padding(6)
                    .onChange(of: code) { _, _ in scheduleSave() }
            }
        }
        .navigationTitle("محرر الأكواد")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { saveNow() } label: { Label("حفظ", systemImage: "checkmark.circle.fill") }
                    .disabled(loadError != nil)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("إخفاء لوحة المفاتيح") { editorFocused = false }
            }
        }
        .onAppear {
            do { code = try workspace.readFile(fileURL); saveState = "تم التحميل" }
            catch { loadError = error.localizedDescription }
        }
        .onDisappear { saveTask?.cancel(); persist() }
    }

    private func scheduleSave() {
        saveState = "تغييرات غير محفوظة…"
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled else { return }
            persist()
        }
    }

    private func saveNow() { saveTask?.cancel(); persist() }
    private func persist() {
        do { try workspace.saveFile(code, to: fileURL, project: project); saveState = "تم الحفظ" }
        catch { saveState = "فشل الحفظ"; loadError = error.localizedDescription }
    }
}


struct LocalWebPreviewView: View {
    let project: LocalProject
    @ObservedObject var workspace: LocalWorkspace

    var body: some View {
        Group {
            let index = workspace.projectURL(project).appendingPathComponent("index.html")
            if FileManager.default.fileExists(atPath: index.path) {
                LocalWebView(url: index)
            } else {
                ContentUnavailableView("لم يتم العثور على index.html", systemImage: "globe")
            }
        }
        .navigationTitle("معاينة الموقع")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct LocalWebView: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero)
        view.isInspectable = true
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {
        view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }
}
