import SwiftUI
import WebKit

/// Offline interactive preview for web-based projects.
/// This is a WebKit runtime, not Apple's native iOS Simulator.
struct LocalPhoneSimulatorView: View {
    @AppStorage("azawy.localSimulator.html") private var savedHTML = LocalPhoneSimulatorView.starterHTML
    @State private var source = LocalPhoneSimulatorView.starterHTML
    @State private var isEditing = false
    @State private var refreshID = UUID()
    @State private var showResetConfirmation = false
    @State private var showHTMLImporter = false
    @State private var importError: String?

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Label("يعمل محلياً", systemImage: "wifi.slash")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                Spacer()
                Button {
                    showHTMLImporter = true
                } label: {
                    Label("استيراد HTML", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
                Button {
                    source = savedHTML
                    refreshID = UUID()
                } label: {
                    Label("تحديث", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                Button {
                    isEditing.toggle()
                } label: {
                    Label(isEditing ? "عرض الهاتف" : "تعديل الكود", systemImage: isEditing ? "iphone" : "chevron.left.forwardslash.chevron.right")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal)

            if isEditing {
                VStack(alignment: .leading, spacing: 8) {
                    Text("HTML / CSS / JavaScript")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextEditor(text: $source)
                        .font(.system(size: 12, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(Color(uiColor: .secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    HStack {
                        Button("استعادة المثال", role: .destructive) {
                            showResetConfirmation = true
                        }
                        Spacer()
                        Button {
                            savedHTML = source
                            refreshID = UUID()
                            isEditing = false
                        } label: {
                            Label("حفظ وتشغيل", systemImage: "play.fill")
                                .fontWeight(.semibold)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.horizontal)
            } else {
                GeometryReader { proxy in
                    let phoneWidth = min(proxy.size.width - 28, 390)
                    let phoneHeight = min(proxy.size.height - 8, phoneWidth * 2.05)
                    VStack(spacing: 0) {
                        HStack {
                            Text("9:41").font(.system(size: 12, weight: .semibold))
                            Spacer()
                            Image(systemName: "cellularbars")
                            Image(systemName: "wifi")
                            Image(systemName: "battery.100")
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: 30)
                        .background(Color.black)

                        OfflineSimulatorWebView(html: source, reloadID: refreshID)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 3))

                        Capsule()
                            .fill(Color.white.opacity(0.85))
                            .frame(width: 104, height: 4)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                            .background(Color.black)
                    }
                    .frame(width: phoneWidth, height: phoneHeight)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 38, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 38, style: .continuous)
                            .stroke(Color.white.opacity(0.25), lineWidth: 2)
                    }
                    .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            Text("المعاينة تستخدم WebKit المدمج في iPhone ولا تحتاج إلى اتصال. تدعم صفحات HTML وCSS وJavaScript واللمس ولوحة المفاتيح. لا تشغّل ملفات IPA أو تطبيقات Swift الأصلية.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
        }
        .navigationTitle("المحاكي المحلي")
        .navigationBarTitleDisplayMode(.inline)
        .background(Color(uiColor: .systemBackground))
        .onAppear {
            if !savedHTML.isEmpty { source = savedHTML }
        }
        .fileImporter(isPresented: $showHTMLImporter, allowedContentTypes: [.html, .plainText], allowsMultipleSelection: false) { result in
            do {
                let urls = try result.get()
                guard let url = urls.first else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                guard let imported = String(data: data, encoding: .utf8) else {
                    throw NSError(domain: "LocalPhoneSimulator", code: 1, userInfo: [NSLocalizedDescriptionKey: "الملف ليس نص HTML صالحاً بترميز UTF-8."])
                }
                source = imported
                savedHTML = imported
                refreshID = UUID()
                isEditing = false
                importError = nil
            } catch {
                importError = error.localizedDescription
            }
        }
        .alert("تعذر استيراد الملف", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("حسناً", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "حدث خطأ غير معروف.")
        }
        .confirmationDialog("استعادة صفحة المثال؟", isPresented: $showResetConfirmation, titleVisibility: .visible) {
            Button("استعادة", role: .destructive) {
                source = Self.starterHTML
                savedHTML = source
                refreshID = UUID()
            }
            Button("إلغاء", role: .cancel) { }
        }
    }

    static let starterHTML = #"""
    <!doctype html>
    <html lang="ar" dir="rtl">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
      <title>تجربة التطبيق</title>
      <style>
        *{box-sizing:border-box} body{margin:0;font-family:-apple-system,BlinkMacSystemFont,sans-serif;background:#f3f6fb;color:#142033}
        header{padding:28px 20px 22px;background:linear-gradient(135deg,#142b52,#167caa);color:white;border-radius:0 0 24px 24px}
        header small{opacity:.8} h1{font-size:25px;margin:8px 0} main{padding:20px}
        .card{background:white;padding:18px;border-radius:18px;box-shadow:0 6px 20px #14203312;margin-bottom:14px}
        button{border:0;border-radius:12px;padding:13px 18px;background:#087eaa;color:white;font-size:16px;font-weight:700;width:100%}
        input{width:100%;padding:13px;border:1px solid #d8e0ea;border-radius:12px;font-size:16px;margin:8px 0 12px}
        #result{color:#087eaa;font-weight:700;margin-top:12px}
      </style>
    </head>
    <body>
      <header><small>AZAWY CODER · LOCAL PREVIEW</small><h1>مرحباً بك 👋</h1><div>هذا تطبيق تجريبي يعمل دون إنترنت</div></header>
      <main>
        <section class="card"><h2>اختبر التفاعل</h2><p>اضغط الزر أو اكتب اسمك لتجربة اللمس ولوحة المفاتيح.</p><input id="name" placeholder="اكتب اسمك هنا"><button onclick="greet()">جرّب التطبيق</button><div id="result"></div></section>
        <section class="card"><h3>حالة المحاكي</h3><p>✓ تشغيل محلي</p><p>✓ JavaScript مفعّل</p><p>✓ لا يحتاج إلى إنترنت</p></section>
      </main>
      <script>function greet(){const n=document.getElementById('name').value.trim();document.getElementById('result').textContent=n?'أهلاً '+n+'! الزر يعمل بنجاح 🎉':'أهلاً بك! المحاكي يستجيب للمس.'}</script>
    </body></html>
    """#
}

private struct OfflineSimulatorWebView: UIViewRepresentable {
    let html: String
    let reloadID: UUID

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .white
        webView.scrollView.backgroundColor = .white
        webView.scrollView.keyboardDismissMode = .interactive
        webView.allowsBackForwardNavigationGestures = false
        context.coordinator.load(html, into: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.lastReloadID != reloadID || context.coordinator.lastHTML != html {
            context.coordinator.load(html, into: webView, reloadID: reloadID)
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastHTML = ""
        var lastReloadID = UUID()

        func load(_ source: String, into webView: WKWebView, reloadID: UUID = UUID()) {
            lastHTML = source
            lastReloadID = reloadID
            let policy = "default-src 'self' data: blob:; connect-src 'none'; img-src 'self' data: blob:; media-src 'self' data: blob:; font-src 'self' data:; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline' 'unsafe-eval'; form-action 'none'; base-uri 'none'"
            let meta = "<meta http-equiv=\"Content-Security-Policy\" content=\"\(policy)\">"
            var html = source
            if let headRange = html.range(of: "<head[^>]*>", options: [.regularExpression, .caseInsensitive]) {
                html.insert(contentsOf: meta, at: headRange.upperBound)
            } else {
                html = "<!doctype html><html><head><meta charset=\"utf-8\">\(meta)</head><body>\(html)</body></html>"
            }
            webView.loadHTMLString(html, baseURL: nil)
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let scheme = (url.scheme ?? "").lowercased()
            if ["about", "data", "blob", "file"].contains(scheme) {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }
    }
}
