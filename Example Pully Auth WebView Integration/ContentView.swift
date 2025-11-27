import SwiftUI
import WebKit
import Foundation

@main
struct Example_Pully_Auth_WebView_IntegrationApp: App {
    var body: some Scene {
        WindowGroup {
            HomeScreen()
        }
    }
}

struct HomeScreen: View {
    @State private var showSDKScreen = false
    
    var body: some View {
        ZStack {
            if showSDKScreen {
                SDKScreen(showSDKScreen: $showSDKScreen)
            } else {
                VStack {
                    Button(action: {
                        showSDKScreen = true
                    }) {
                        Text("Open Pully SDK")
                            .font(.body)
                            .foregroundColor(.blue)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

struct SDKScreen: View {
    @Binding var showSDKScreen: Bool
    
    var body: some View {
        ZStack {
            WebViewWrapper()
                .ignoresSafeArea()
            
            VStack {
                HStack {
                    Button(action: {
                        showSDKScreen = false
                    }) {
                    }
                    Spacer()
                }
                Spacer()
            }
        }
    }
}

struct WebViewWrapper: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        let vc = WebViewController()
        return vc
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

class WebViewController: UIViewController {
    var webView: WKWebView!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        print("🔧 WebViewController viewDidLoad called")
        
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        
        // Create webview with proper frame
        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.backgroundColor = .white
        webView.isOpaque = true
        webView.scrollView.backgroundColor = .white
        
        if #available(iOS 14.0, *) {
            webView.isInspectable = true
        }
        
        view.addSubview(webView)
        
        print("📐 WebView frame: \(webView.frame)")
        print("📐 View bounds: \(view.bounds)")
        
        // Clear cache
        if #available(iOS 9.0, *) {
            let websiteDataTypes = NSSet(array: [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache])
            let date = Date(timeIntervalSince1970: 0)
            WKWebsiteDataStore.default().removeData(ofTypes: websiteDataTypes as! Set<String>, modifiedSince: date, completionHandler: {})
        }
        
        // Setup message handlers
        webView.configuration.userContentController.add(self, name: "FlutterBridge")
        webView.configuration.userContentController.add(self, name: "console")
        
        // Load URL
        if let url = URL(string: "https://auth.pully.uz") {
            let request = URLRequest(url: url)
            webView.load(request)
            print("📡 Loading: https://auth.pully.uz")
        }
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if webView.frame != view.bounds {
            webView.frame = view.bounds
            print("📐 Updated WebView frame to match bounds: \(view.bounds)")
        }
    }
}

extension WebViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        print("📱 WebView: didStartProvisionalNavigation")
    }
    
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        print("📱 WebView: didCommit")
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        print("✅ WebView: didFinish - Page loaded successfully!")
        injectBridge()
    }
    
    private func injectBridge() {
        let script = """
        console.log("🎯 Bridge injection started");
        
        window.addEventListener('message', function(e) {
            console.log("📨 Message received from native:", e.data);
            window.webkit.messageHandlers.FlutterBridge.postMessage(JSON.stringify(e.data));
        });
        
        // Override console methods to capture logs
        (function() {
            const originalLog = console.log;
            const originalError = console.error;
            const originalWarn = console.warn;
            const originalInfo = console.info;
            
            console.log = function(...args) {
                window.webkit.messageHandlers.console.postMessage({
                    level: 'log',
                    message: args.map(arg => {
                        try {
                            return typeof arg === 'object' ? JSON.stringify(arg) : String(arg);
                        } catch(e) {
                            return String(arg);
                        }
                    }).join(' ')
                });
                originalLog.apply(console, args);
            };
            
            console.error = function(...args) {
                window.webkit.messageHandlers.console.postMessage({
                    level: 'error',
                    message: args.map(arg => {
                        try {
                            return typeof arg === 'object' ? JSON.stringify(arg) : String(arg);
                        } catch(e) {
                            return String(arg);
                        }
                    }).join(' ')
                });
                originalError.apply(console, args);
            };
            
            console.warn = function(...args) {
                window.webkit.messageHandlers.console.postMessage({
                    level: 'warn',
                    message: args.map(arg => {
                        try {
                            return typeof arg === 'object' ? JSON.stringify(arg) : String(arg);
                        } catch(e) {
                            return String(arg);
                        }
                    }).join(' ')
                });
                originalWarn.apply(console, args);
            };
            
            console.info = function(...args) {
                window.webkit.messageHandlers.console.postMessage({
                    level: 'info',
                    message: args.map(arg => {
                        try {
                            return typeof arg === 'object' ? JSON.stringify(arg) : String(arg);
                        } catch(e) {
                            return String(arg);
                        }
                    }).join(' ')
                });
                originalInfo.apply(console, args);
            };
        })();
        
        console.log("🎯 Bridge injection completed");
        """
        webView.evaluateJavaScript(script) { result, error in
            if let error = error {
                print("❌ Error injecting bridge: \(error)")
            } else {
                print("✅ Bridge injected successfully")
            }
        }
    }
    
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        print("❌ WebView: didFail - \(error.localizedDescription)")
    }
    
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        print("❌ WebView: didFailProvisionalNavigation - \(error.localizedDescription)")
    }
    
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        print("⚠️ WebView: Content process terminated")
        webView.reload()
    }
    
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }
    
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(.allow)
    }
}

extension WebViewController: WKUIDelegate {
    func webView(_ webView: WKWebView, permissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.grant)
    }
}

extension WebViewController: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "FlutterBridge", let body = message.body as? String {
            handleMessage(body)
        } else if message.name == "console" {
            handleConsoleLog(message.body)
        }
    }
    
    private func handleConsoleLog(_ message: Any) {
        if let logData = message as? [String: Any],
           let level = logData["level"] as? String,
           let logMessage = logData["message"] as? String {
            let emoji = level == "error" ? "❌" : level == "warn" ? "⚠️" : level == "info" ? "ℹ️" : "📋"
            print("[\(emoji) Console.\(level)] \(logMessage)")
        } else {
            print("[📋 Console] \(message)")
        }
    }
    
    private func handleMessage(_ messageJson: String) {
        do {
            print("📨 Received message: \(messageJson)")
            guard let data = messageJson.data(using: .utf8),
                  let msg = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return
            }
            
            if let type = msg["type"] as? String {
                switch type {
                case "SDK_READY":
                    print("🚀 SDK_READY received")
                    sendInitData()
                case "SDK_CLOSE":
                    print("❌ SDK_CLOSE received")
                case "SDK_RESULT":
                    if let payload = msg["payload"] {
                        print("✅ SDK Result: \(payload)")
                    }
                default:
                    print("❓ Unknown message type: \(type)")
                }
            }
        } catch {
            print("❌ Error parsing message: \(error)")
        }
    }
    
    private func sendInitData() {
        let deviceId = UIDevice.current.identifierForVendor?.uuidString ?? ""
        
        let payload: [String: Any] = [
            "paymentSystemId": "123",
            "isProd": false,
            "isResident": true,
            "isOpenbank": true,
            "pinfl": "31308977420022",
            "phoneNumber": "917940244",
            "locale": "ru",
            "deviceId": deviceId
        ]
        
        let data: [String: Any] = [
            "type": "SDK_INIT_DATA",
            "payload": payload
        ]
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: data)
            let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"
            
            let script = "window.postMessage(\(jsonString), 'https://auth.pully.uz');"
            webView.evaluateJavaScript(script) { _, error in
                if let error = error {
                    print("❌ Error sending init data: \(error)")
                } else {
                    print("✅ Init data sent successfully")
                }
            }
        } catch {
            print("❌ Error encoding init data: \(error)")
        }
    }
}

#Preview {
    HomeScreen()
}
