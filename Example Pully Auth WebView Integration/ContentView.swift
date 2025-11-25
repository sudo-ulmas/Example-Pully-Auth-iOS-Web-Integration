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
    @State private var webViewManager: WebViewManager?
    @State private var sdkClosed = false
    @Binding var showSDKScreen: Bool
    
    var body: some View {
        ZStack {
            if sdkClosed {
                VStack {
                    Text("SDK Closed")
                        .font(.headline)
                    Button("Go Back") {
                        showSDKScreen = false
                    }
                    .padding()
                }
            } else {
                WebViewContainer(manager: $webViewManager)
                    .onAppear {
                        if webViewManager == nil {
                            webViewManager = WebViewManager()
                            webViewManager?.onSDKClosed = {
                                sdkClosed = true
                            }
                        }
                    }
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

struct WebViewContainer: UIViewRepresentable {
    @Binding var manager: WebViewManager?
    
    func makeUIView(context: Context) -> WKWebView {
        let webView = manager?.webView ?? WKWebView()
        return webView
    }
    
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

class WebViewManager: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    let webView: WKWebView
    var onSDKClosed: (() -> Void)?
    
    override init() {
        let config = WKWebViewConfiguration()
        
        // Add JavaScript channel
        config.userContentController.add(
            FlutterBridgeHandler(),
            name: "FlutterBridge"
        )
        
        // Allow inline media playback
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        
        self.webView = WKWebView(frame: .zero, configuration: config)
        
        super.init()
        
        webView.navigationDelegate = self
        webView.uiDelegate = self
        
        // Clear cache
        if #available(iOS 9.0, *) {
            let websiteDataTypes = NSSet(array: [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache])
            let date = Date(timeIntervalSince1970: 0)
            WKWebsiteDataStore.default().removeData(ofTypes: websiteDataTypes as! Set<String>, modifiedSince: date, completionHandler: {})
        }
        
        webView.configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        
        // Setup message handler
        webView.configuration.userContentController.add(self, name: "FlutterBridge")
        
        if let url = URL(string: "https://auth.pully.uz") {
            let request = URLRequest(url: url)
            webView.load(request)
        }
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        print("Page finished loading")
        injectBridge()
    }
    
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }
    
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(.allow)
    }
    
    func webView(_ webView: WKWebView, permissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        print("Permission requested for \(type.rawValue)")
        decisionHandler(.grant)
    }
    
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "FlutterBridge", let body = message.body as? String {
            handleMessage(body)
        }
    }
    
    private func injectBridge() {
        let script = """
        window.addEventListener('message', function(e) {
            window.webkit.messageHandlers.FlutterBridge.postMessage(JSON.stringify(e.data));
        });
        """
        webView.evaluateJavaScript(script) { _, error in
            if let error = error {
                print("Error injecting bridge: \(error)")
            }
        }
    }
    
    private func handleMessage(_ messageJson: String) {
        do {
            guard let data = messageJson.data(using: .utf8),
                  let msg = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return
            }
            
            if let type = msg["type"] as? String {
                switch type {
                case "SDK_READY":
                    sendInitData()
                case "SDK_CLOSE":
                    closeWebview()
                case "SDK_RESULT":
                    if let payload = msg["payload"] {
                        handleResult(payload)
                    }
                default:
                    print("Unknown message type: \(type)")
                }
            }
        } catch {
            print("Error parsing message: \(error)")
        }
    }
    
    private func sendInitData() {
        let deviceId = UIDevice.current.identifierForVendor?.uuidString ?? ""
        
        let payload: [String: Any] = [
            "paymentSystemId": "6d56a2ca-151d-4fee-9176-914d1e81c9df",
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
                    print("Error sending init data: \(error)")
                }
            }
        } catch {
            print("Error encoding init data: \(error)")
        }
    }
    
    private func handleResult(_ result: Any) {
        print("SDK Result: \(result)")
    }
    
    private func closeWebview() {
        print("SDK Close requested")
        onSDKClosed?()
    }
}

class FlutterBridgeHandler: NSObject, WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        // This can be used for additional message handling if needed
    }
}

#Preview {
    HomeScreen()
}
