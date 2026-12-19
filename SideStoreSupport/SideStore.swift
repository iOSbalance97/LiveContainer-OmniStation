//
//  SideStore.swift
//  SideStoreSupport
//
//  Created by s s on 2025/7/20.
//

import Foundation
import AppIntents
import UserNotifications

@available(iOS 17.0, *)
func performIntentRefresh(identifier: String, mangledTypeName: String, intentProgress: Progress) async throws {
    intentProgress.totalUnitCount = 100
    if UserDefaults.isSideStore() {
        try await SideStoreIntentCaller.shared.callRefreshIntent(mangledTypeName: mangledTypeName)
    } else {
        RefreshHandler.shared.progress = intentProgress
        try await RefreshHandler.shared.startRefreshWaitingForConnection(identifier: identifier, mangledName: mangledTypeName)
    }
}

@available(iOS 17.0, *)
public struct RefreshAllAppsWidgetIntent: AppIntent, ProgressReportingIntent
{
    public static var title: LocalizedStringResource { "Refresh Apps via Widget" }
    public static var isDiscoverable: Bool { false } // Don't show in Shortcuts or Spotlight.
    
    public init() {}
    
    public func perform() async throws -> some IntentResult
    {
        try await performIntentRefresh(identifier: "RefreshAllAppsWidgetIntent", mangledTypeName: "9SideStore26RefreshAllAppsWidgetIntentV", intentProgress: progress)
        return .result()
    }
}

@available(iOS 17.0, *)
public struct RefreshAllAppsIntent: AppIntent, CustomIntentMigratedAppIntent, PredictableIntent, ProgressReportingIntent, ForegroundContinuableIntent
{
    public static let intentClassName = "RefreshAllIntent"
    
    public static var title: LocalizedStringResource = "Refresh All Apps"
    public static var description = IntentDescription("Refreshes your sideloaded apps to prevent them from expiring.")
    
    public init() {}
    
    public static var parameterSummary: some ParameterSummary {
        Summary("Refresh All Apps")
    }
    
    public static var predictionConfiguration: some IntentPredictionConfiguration {
        IntentPrediction {
            DisplayRepresentation(
                title: "Refresh All Apps",
                subtitle: ""
            )
        }
    }
    
    public func perform() async throws -> some IntentResult & ProvidesDialog
    {
        try await performIntentRefresh(identifier: "RefreshAllIntent", mangledTypeName: "9SideStore20RefreshAllAppsIntentV", intentProgress: progress)
        return .result(dialog: "All apps have been refreshed.")
    }
    
}


class RefreshHandler: NSObject, RefreshServer {
    var c: UnsafeContinuation<(), any Error>? = nil
    var launchContinuation: UnsafeContinuation<(), any Error>? = nil
    var progress: Progress? = nil
    var listener: NSXPCListener? = nil
    var sideStorePid: Int32 = 0
    var client: RefreshClient? = nil
    var ext: NSExtension? = nil
    
    static var shared = RefreshHandler()
    
    func startRefresh(identifier: String, mangledName: String) async throws {
        if sideStorePid <= 0 || getpgid(sideStorePid) <= 0, let c {
            c.resume(throwing: NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Built-in SideStore quit unexpectedly"]))
            self.c = nil
        }
        
        if c != nil {
            throw NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Another refresh task is in progress."])
        }
        
        try await ensureSideStoreRunning()
        self.client?.refreshAllApps(withIdentifier: identifier, mangledTypeName: mangledName)
        
        try await withUnsafeThrowingContinuation { c in
            self.c = c
        }
        
    }
    
    /// LuxStore: con WireGuard y EMProxy la conexión con el iPhone tarda 10-15 s en estar lista
    /// al arrancar SideStore. Si la renovación falla por eso, se reintenta (2 veces, cada 10 s).
    func startRefreshWaitingForConnection(identifier: String, mangledName: String) async throws {
        var attempt = 0
        while true {
            do {
                try await startRefresh(identifier: identifier, mangledName: mangledName)
                return
            } catch {
                attempt += 1
                let text = error.localizedDescription.lowercased()
                let isConnectionNotReady = ["vpn", "endpoint", "minimuxer", "tunnel", "heartbeat", "not ready", "unreachable", "connection"].contains { text.contains($0) }
                if !isConnectionNotReady || attempt >= 3 {
                    throw error
                }
                NSLog("[LuxStore] Conexión aún no lista (\(error.localizedDescription)); reintento \(attempt) en 10 s")
                try await Task.sleep(nanoseconds: 10_000_000_000)
            }
        }
    }
    
    /// Arranca la SideStore integrada oculta (LiveProcess) si no está en marcha y espera a que conecte.
    /// LuxStore: separado de startRefresh para que el motor de LuxStore lo use también.
    func ensureSideStoreRunning() async throws {
        if listener == nil {
            guard let listener = startAnonymousListener(self) else {
                return
            }
            self.listener = listener
        }
        guard let listener = self.listener else {
            return
        }

        // launch SideStore if it's not running
        if (sideStorePid <= 0 || getpgid(sideStorePid) <= 0) && launchContinuation == nil {
            let lcHome = String(cString:getenv("LC_HOME_PATH"))
            let sideStoreHomeURL = URL(fileURLWithPath: lcHome).appendingPathComponent("Documents/SideStore")
            let bookmarkData = bookmarkForURL(sideStoreHomeURL)!

            // start LiveProcess
            let extensionItem = NSExtensionItem()
            extensionItem.userInfo = [
                "selected": "builtinSideStore",
                "bookmarks": [bookmarkData],
                "endpoint": listener.endpoint
            ]

            guard let liveProcessURL = UserDefaults.lcMainBundle().builtInPlugInsURL?.appendingPathComponent("LiveProcess.appex"),
                  let liveProcessBundle = Bundle(url: liveProcessURL)
            else {
                NSLog("Unable to locate LiveProcess bundle")
                throw NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to locate LiveProcess bundle. To use the Refresh All Apps shortcut, reinstall LiveContainer+SideStore with LiveProcess installed. If you use SideStore, choose \"Keep App Extensions (Use Main Profile)\". If you use PlumeImpactor, choose \"Only Register Main Bundle\". For other sideloaders, select keep all extensions, i.e. DO NOT Remove any extension."])
            }
            
            var ext : NSExtension?
            do {
                ext = try NSExtension(identifier: liveProcessBundle.bundleIdentifier)
            } catch {
                NSLog("Failed to start extension \(error)")
                throw NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to start extension \(error). To use the Refresh All Apps shortcut, reinstall LiveContainer+SideStore with LiveProcess installed. If you use SideStore, choose \"Keep App Extensions (Use Main Profile)\". If you use Impactor, choose \"Only Register Main Bundle\". For other sideloaders, select keep all extensions, i.e. DO NOT Remove any extension."])
            }
            guard let ext else {
                return
            }
            self.ext = ext
            
            ext.setRequestInterruptionBlock { uuid in
                self.c?.resume(throwing: NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Built-in SideStore quit unexpectedly"]))
                self.c = nil
                self.sideStorePid = 0
                self.launchContinuation = nil
            }
            
            let uuid = await ext.beginRequest(withInputItems: [extensionItem])
            sideStorePid = ext.pid(forRequestIdentifier: uuid)
            
            try await withUnsafeThrowingContinuation { c in
                self.launchContinuation = c
                DispatchQueue.main.asyncAfter(deadline: .now() + 300) {
                    if let c = self.launchContinuation {
                        c.resume(throwing: NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Built-in SideStore failed to start in reasonable time"]))
                        self.launchContinuation = nil
                        ext._kill(9)
                    }
                }
            }
        }
    }
    
    func updateProgress(_ value: Double) {
        progress?.completedUnitCount = Int64(value*100)
    }
    
    func finish(_ error: String?) {
        if let error {
            c?.resume(throwing: NSError(domain: "SideStore", code: 1, userInfo: [NSLocalizedDescriptionKey: error]))
            c = nil
        } else {
            c?.resume()
            c = nil
        }
    }
    
    func onConnection(_ connection: NSXPCConnection!) {
        connection.remoteObjectInterface = NSXPCInterface(with: RefreshClient.self)
        client = connection.remoteObjectProxy as? RefreshClient
    }
    
    func finishedLaunching() {
        launchContinuation?.resume()
        launchContinuation = nil
    }

    func add(_ request: UNNotificationRequest) {
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                NSLog("Failed to add SideStore notification: \(error)")
            }
        }
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    // LuxStore: el motor pregunta (contraseña, código, certificados...) y la interfaz responde
    func luxStorePrompt(_ requestJSON: String, reply: @escaping (String) -> Void) {
        guard let handler = LuxStoreEngineClient.shared.promptHandler else {
            reply("{\"action\":\"cancel\"}")
            return
        }
        DispatchQueue.main.async {
            handler(requestJSON, reply)
        }
    }
    
}


/// LuxStore: puerta de la interfaz hacia el motor (SideStore oculta en LiveProcess).
/// La interfaz (LiveContainerSwiftUI) la usa por nombre, porque este módulo solo existe con SideStore.
@objc(LuxStoreEngineClient)
public class LuxStoreEngineClient: NSObject {
    @objc public static let shared = LuxStoreEngineClient()

    /// La interfaz la asigna para responder a las preguntas del motor.
    @objc public var promptHandler: ((String, @escaping (String) -> Void) -> Void)?

    /// Renueva todas las apps con la SideStore oculta, como el atajo «Refresh All Apps».
    /// Devuelve nil si ha ido bien o el texto del error.
    @objc public func refreshAll(completion: @escaping (String?) -> Void) {
        Task {
            var failure: String? = nil
            do {
                try await RefreshHandler.shared.startRefreshWaitingForConnection(identifier: "RefreshAllIntent", mangledName: "9SideStore20RefreshAllAppsIntentV")
            } catch {
                failure = error.localizedDescription
            }
            let result = failure
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    /// Envía una petición JSON al motor y devuelve la respuesta JSON en el hilo principal.
    @objc public func send(_ requestJSON: String, completion: @escaping (String) -> Void) {
        Task {
            var response = "{\"ok\":false,\"error\":\"No se pudo arrancar el motor\"}"
            do {
                try await RefreshHandler.shared.ensureSideStoreRunning()
                if let client = RefreshHandler.shared.client {
                    response = await withCheckedContinuation { continuation in
                        client.luxStoreRequest(requestJSON) { reply in
                            continuation.resume(returning: reply)
                        }
                    }
                }
            } catch {
                let message = error.localizedDescription.replacingOccurrences(of: "\"", with: "'")
                response = "{\"ok\":false,\"error\":\"\(message)\"}"
            }
            let final = response
            DispatchQueue.main.async {
                completion(final)
            }
        }
    }
}
