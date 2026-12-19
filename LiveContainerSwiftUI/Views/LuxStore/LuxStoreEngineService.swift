//
//  LuxStoreEngineService.swift
//  LiveContainerSwiftUI
//
//  LuxStore: habla con el motor (la SideStore integrada, oculta) a través de LuxStoreEngineClient,
//  que vive en SideStoreSupport. Ese módulo solo existe en la versión con SideStore, así que se
//  busca por nombre en tiempo de ejecución.
//  Necesita pruebas en el iPhone.
//

import Foundation
import SwiftUI
import UIKit

/// Mismos selectores que LuxStoreEngineClient (SideStoreSupport/SideStore.swift).
@objc protocol LuxStoreEngineClientBridge {
    var promptHandler: ((String, @escaping (String) -> Void) -> Void)? { get set }
    func send(_ requestJSON: String, completion: @escaping (String) -> Void)
    func refreshAll(completion: @escaping (String?) -> Void)
}

/// Una pregunta del motor a la espera de respuesta.
struct LuxStorePrompt: Identifiable {
    let id = UUID()
    let payload: [String: Any]
    let reply: (String) -> Void

    var kind: String { payload["kind"] as? String ?? "" }
    func string(_ key: String) -> String { payload[key] as? String ?? "" }
}

struct LuxStoreAccount {
    var signedIn = false
    var appleID = ""
    var teamName = ""
    var teamID = ""
    var teamType = ""

    var teamTypeText: String {
        switch teamType {
        case "free": return "Cuenta gratuita"
        case "individual": return "Desarrollador (de pago)"
        case "organization": return "Organización (de pago)"
        default: return "Tipo desconocido"
        }
    }
}

final class LuxStoreEngineService: ObservableObject {
    static let shared = LuxStoreEngineService()

    @Published var account = LuxStoreAccount()
    @Published var isBusy = false
    @Published var busyText = ""
    @Published var lastError: String? = nil
    @Published var currentPrompt: LuxStorePrompt? = nil
    /// Progreso de la operación en curso (instalar o renovar), de 0 a 1. nil = no hay.
    @Published var progress: Double? = nil
    @Published var progressTitle = ""
    /// Side by Side: código para escribir en el otro iPhone y si ya está esperando.
    @Published var sbsPin: String? = nil
    @Published var sbsWaiting = false

    private init() {}

    var isAvailable: Bool { client != nil }

    private var client: LuxStoreEngineClientBridge? {
        guard let cls = NSClassFromString("LuxStoreEngineClient") else { return nil }
        let classObject: AnyObject = cls
        let selector = NSSelectorFromString("shared")
        guard classObject.responds(to: selector),
              let object = classObject.perform(selector)?.takeUnretainedValue() as? NSObject,
              object.responds(to: #selector(LuxStoreEngineClientBridge.send(_:completion:))) else {
            return nil
        }
        return unsafeBitCast(object, to: LuxStoreEngineClientBridge.self)
    }

    private func connectPrompts() {
        guard var client else { return }
        client.promptHandler = { [weak self] json, reply in
            DispatchQueue.main.async {
                guard let self else { reply("{\"action\":\"cancel\"}"); return }
                let payload = LuxStoreEngineService.decode(json)
                // El progreso no es una pregunta: se muestra en la barra y se responde al momento.
                if let kind = payload["kind"] as? String, kind.hasPrefix("sbs") {
                    reply("{}")
                    if kind == "sbsPin" { self.sbsPin = payload["pin"] as? String }
                    if kind == "sbsWaiting" { self.sbsWaiting = true }
                    return
                }
                if payload["kind"] as? String == "progress" {
                    reply("{}")
                    self.progressTitle = payload["title"] as? String ?? ""
                    if payload["done"] as? Bool == true {
                        self.progress = nil
                    } else {
                        self.progress = payload["fraction"] as? Double ?? 0
                    }
                    return
                }
                // si quedaba una pregunta sin responder, se cancela antes de mostrar la nueva
                self.currentPrompt?.reply("{\"action\":\"cancel\"}")
                let prompt = LuxStorePrompt(payload: LuxStoreEngineService.decode(json), reply: reply)
                self.currentPrompt = prompt
                self.presentPrompt(prompt)
            }
        }
    }

    /// Responde a la pregunta actual y la cierra.
    func answer(_ response: [String: Any]) {
        guard let prompt = currentPrompt else { return }
        currentPrompt = nil
        prompt.reply(LuxStoreEngineService.encode(response))
        promptController?.dismiss(animated: true)
        promptController = nil
    }

    // La ventana de preguntas se muestra encima de lo que haya en pantalla (pestaña, hoja o ajustes).
    private weak var promptController: UIViewController?

    private func presentPrompt(_ prompt: LuxStorePrompt) {
        let show = { [weak self] in
            guard let self else { return }
            let host = UIHostingController(rootView: LuxStorePromptSheet(prompt: prompt) { response in
                LuxStoreEngineService.shared.answer(response)
            })
            host.isModalInPresentation = true
            host.overrideUserInterfaceStyle = .dark
            LuxStoreEngineService.topViewController()?.present(host, animated: true)
            self.promptController = host
        }
        if let existing = promptController {
            promptController = nil
            existing.dismiss(animated: false, completion: show)
        } else {
            show()
        }
    }

    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap { $0.windows }
        let window = windows.first { $0.isKeyWindow } ?? windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }

    // MARK: - Peticiones

    func send(_ request: [String: Any], busy: String, completion: (([String: Any]) -> Void)? = nil) {
        guard let client else {
            lastError = "El motor de LuxStore no está disponible en esta instalación."
            return
        }
        connectPrompts()
        isBusy = true
        busyText = busy
        lastError = nil
        client.send(LuxStoreEngineService.encode(request)) { [weak self] json in
            guard let self else { return }
            let response = LuxStoreEngineService.decode(json)
            self.isBusy = false
            self.apply(response)
            if response["ok"] as? Bool == false, let error = response["error"] as? String, !error.isEmpty {
                self.lastError = error
            }
            completion?(response)
        }
    }

    private func apply(_ response: [String: Any]) {
        guard response["signedIn"] != nil else { return }
        var account = LuxStoreAccount()
        account.signedIn = response["signedIn"] as? Bool ?? false
        account.appleID = response["appleID"] as? String ?? ""
        account.teamName = response["teamName"] as? String ?? ""
        account.teamID = response["teamID"] as? String ?? ""
        account.teamType = response["teamType"] as? String ?? ""
        self.account = account
    }

    func refreshStatus() {
        send(["action": "status"], busy: "Comprobando la cuenta…")
    }

    func signIn(appleID: String, password: String) {
        send(["action": "signIn", "appleID": appleID, "password": password], busy: "Iniciando sesión…")
    }

    // MARK: - Apps y fuentes de SideStore

    private func sendAndReload(_ request: [String: Any], busy: String, completion: ((Bool) -> Void)? = nil) {
        send(request, busy: busy) { [weak self] response in
            self?.progress = nil
            NotificationCenter.default.post(name: .luxStoreDataChanged, object: nil)
            completion?(response["ok"] as? Bool != false)
        }
    }

    func refreshApp(_ bundleID: String) {
        sendAndReload(["action": "refreshApp", "bundleID": bundleID], busy: "Renovando…")
    }

    func setActive(_ bundleID: String, active: Bool) {
        sendAndReload(["action": "setActive", "bundleID": bundleID, "active": active],
                      busy: active ? "Activando…" : "Desactivando…")
    }

    func deleteApp(_ bundleID: String) {
        sendAndReload(["action": "deleteApp", "bundleID": bundleID], busy: "Borrando…")
    }

    /// Copia el IPA a la carpeta compartida (donde lo recoge el motor) y lo instala firmándolo.
    func installIPA(from url: URL) {
        let folder = (LuxStoreSideStoreData.findDataFolder() ?? LCSharedUtils.appGroupPath())?
            .appendingPathComponent("LuxStoreInbox", isDirectory: true)
        guard let folder else {
            lastError = "No se encuentra la carpeta compartida con el motor."
            return
        }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        let name = String(UUID().uuidString.prefix(8)) + "-" + url.lastPathComponent
        let destination = folder.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: destination)
        } catch {
            lastError = "No se pudo preparar el archivo: \(error.localizedDescription)"
            return
        }
        progress = 0
        progressTitle = "Instalando \(url.lastPathComponent)"
        sendAndReload(["action": "installIPA", "file": name], busy: "Instalando \(url.lastPathComponent)…") { _ in
            try? FileManager.default.removeItem(at: destination)
        }
    }

    func addSource(_ url: String, completion: ((Bool) -> Void)? = nil) {
        sendAndReload(["action": "addSource", "url": url], busy: "Añadiendo la fuente…", completion: completion)
    }

    func removeSource(_ identifier: String) {
        sendAndReload(["action": "removeSource", "identifier": identifier], busy: "Quitando la fuente…")
    }

    // MARK: - Archivos que entran y salen del motor

    /// Carpeta compartida con el motor (donde SideStore deja widget_data.json).
    static var sharedFolder: URL? {
        LuxStoreSideStoreData.findDataFolder() ?? LCSharedUtils.appGroupPath()
    }

    /// Copia un archivo elegido por el usuario a LuxStoreInbox y devuelve el nombre con que quedó.
    func stageForEngine(_ url: URL) -> String? {
        guard let folder = LuxStoreEngineService.sharedFolder?.appendingPathComponent("LuxStoreInbox", isDirectory: true) else {
            lastError = "No se encuentra la carpeta compartida con el motor."
            return nil
        }
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        let name = String(UUID().uuidString.prefix(8)) + "-" + url.lastPathComponent
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: folder.appendingPathComponent(name))
            return name
        } catch {
            lastError = "No se pudo preparar el archivo: \(error.localizedDescription)"
            return nil
        }
    }

    /// Comparte un archivo que el motor dejó en LuxStoreOutbox (y lo borra de ahí).
    func shareFromEngine(_ fileName: String) {
        guard let source = LuxStoreEngineService.sharedFolder?
            .appendingPathComponent("LuxStoreOutbox").appendingPathComponent(fileName) else { return }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: temp)
        do {
            try FileManager.default.moveItem(at: source, to: temp)
        } catch {
            lastError = "No se encuentra el archivo exportado: \(error.localizedDescription)"
            return
        }
        let activity = UIActivityViewController(activityItems: [temp], applicationActivities: nil)
        if let top = LuxStoreEngineService.topViewController() {
            activity.popoverPresentationController?.sourceView = top.view
            top.present(activity, animated: true)
        }
    }

    /// Reparación del inicio de sesión (servidor fijo, configuración del servidor y adi.pb nuevo).
    /// Cierra la sesión de Apple pero conserva el certificado.
    func repairSignIn() {
        send(["action": "repairSignIn"], busy: "Reparando el inicio de sesión…")
    }

    func signOut() {
        send(["action": "signOut", "keepCertificate": true], busy: "Cerrando sesión…")
    }

    func refreshAll(completion: ((String?) -> Void)? = nil) {
        guard let client else {
            lastError = "El motor de LuxStore no está disponible en esta instalación."
            completion?(lastError)
            return
        }
        connectPrompts()
        isBusy = true
        busyText = "Renovando apps…"
        lastError = nil
        client.refreshAll { [weak self] error in
            self?.isBusy = false
            self?.lastError = error
            completion?(error)
        }
    }

    // MARK: - JSON

    static func decode(_ string: String) -> [String: Any] {
        guard let data = string.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return object
    }

    static func encode(_ object: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }
}


extension Notification.Name {
    /// Algo cambió en las apps o fuentes de SideStore: las listas de LuxStore se vuelven a leer.
    static let luxStoreDataChanged = Notification.Name("LuxStoreDataChanged")
}
