//
//  LuxStoreEngine.swift
//  SideStore (LuxStore)
//
//  LuxStore: motor sin interfaz. La app LuxStore le pide cosas (estado de la cuenta, iniciar o cerrar
//  sesión) por el puente XPC de SideStoreSupport, y él usa el flujo interno de SideStore. Cuando
//  SideStore necesitaría mostrar una pantalla (contraseña, código, certificados...), el motor se lo
//  pregunta a LuxStore con un mensaje JSON y espera la respuesta.
//  Necesita pruebas en el iPhone.
//

import Foundation
import UIKit
import SideSign

typealias LuxStorePrompt = (String, @escaping (String) -> Void) -> Void

@objc(LuxStoreEngine)
final class LuxStoreEngine: NSObject {

    /// Punto de entrada desde SideStoreSupport (XPCClient.m): petición y respuesta en JSON.
    @objc static func handleRequest(_ requestJSON: String,
                                    prompt: @escaping (String, @escaping (String) -> Void) -> Void,
                                    completion: @escaping (String) -> Void) {
        Task {
            let request = LuxStoreJSON.decode(requestJSON)
            let action = request["action"] as? String ?? ""
            var response: [String: Any]
            do {
                try await DatabaseManager.shared.start()
                switch action {
                case "status":
                    response = await status()
                case "signIn":
                    response = try await signIn(request: request, prompt: prompt)
                case "signOut":
                    response = await signOut(request: request)
                case "apps":
                    response = await LuxStoreAppsEngine.listApps()
                case "refreshApp":
                    response = await LuxStoreAppsEngine.refreshApp(request["bundleID"] as? String ?? "", prompt: prompt)
                case "setActive":
                    response = await LuxStoreAppsEngine.setActive(request["bundleID"] as? String ?? "", active: request["active"] as? Bool ?? true)
                case "deleteApp":
                    response = await LuxStoreAppsEngine.deleteApp(request["bundleID"] as? String ?? "")
                case "installIPA":
                    response = await LuxStoreAppsEngine.installIPA(named: request["file"] as? String ?? "", prompt: prompt)
                case "sources":
                    response = await LuxStoreAppsEngine.listSources()
                case "addSource":
                    response = await LuxStoreAppsEngine.addSource(request["url"] as? String ?? "")
                case "removeSource":
                    response = await LuxStoreAppsEngine.removeSource(request["identifier"] as? String ?? "")
                case "certificates":
                    response = await LuxStoreCertificatesEngine.list()
                case "activateCertificate":
                    response = await LuxStoreCertificatesEngine.activate(request["serial"] as? String ?? "")
                case "deleteCertificate":
                    response = await LuxStoreCertificatesEngine.deleteLocal(request["serial"] as? String ?? "")
                case "revokeCertificate":
                    response = await LuxStoreCertificatesEngine.revoke(request["serial"] as? String ?? "", keepLocal: request["keepLocal"] as? Bool ?? true)
                case "exportCertificate":
                    response = await LuxStoreCertificatesEngine.export(request["serial"] as? String ?? "", password: request["password"] as? String)
                case "importCertificate":
                    response = await LuxStoreCertificatesEngine.importP12(named: request["file"] as? String ?? "", password: request["password"] as? String, makeActive: request["makeActive"] as? Bool ?? false)
                case "appIDs":
                    response = await LuxStoreCertificatesEngine.appIDs()
                case "deleteAppID":
                    response = await LuxStoreCertificatesEngine.deleteAppID(request["identifier"] as? String ?? "")
                case "anisette":
                    response = await LuxStoreSettingsEngine.anisette()
                case "setAnisette":
                    response = await LuxStoreSettingsEngine.setAnisette(request)
                case "syncAnisette":
                    response = await LuxStoreSettingsEngine.syncServers()
                case "sbsPair":
                    response = await LuxStoreSideBySideEngine.pair(prompt: prompt)
                case "sbsCancel":
                    response = LuxStoreSideBySideEngine.cancelPairing()
                case "sbsInstall":
                    response = await LuxStoreSideBySideEngine.install(
                        targetIP: request["ip"] as? String ?? "",
                        pairingFile: request["pairingFile"] as? String ?? "",
                        deviceName: request["deviceName"] as? String ?? "iPhone",
                        ipa: request["ipa"] as? String ?? "download",
                        prompt: prompt)
                case "repairSignIn":
                    await LuxStoreAnisetteRepair.repair()
                    response = await status()
                default:
                    response = ["ok": false, "error": "Acción desconocida: \(action)"]
                }
            } catch {
                response = ["ok": false, "error": error.localizedDescription]
            }
            completion(LuxStoreJSON.encode(response))
        }
    }

    // MARK: - Acciones

    private static func status() async -> [String: Any] {
        var result: [String: Any] = ["ok": true]
        result["signedIn"] = AuthManager.shared.isAuthenticated
        result["appleID"] = AuthManager.shared.currentAppleID ?? ""
        if AuthManager.shared.isAuthenticated, let team = try? await AuthManager.shared.getAuthenticatedTeam() {
            result["teamName"] = team.name
            result["teamID"] = team.identifier
            result["teamType"] = teamTypeName(team.type)
        }
        return result
    }

    private static func signIn(request: [String: Any], prompt: @escaping LuxStorePrompt) async throws -> [String: Any] {
        let appleID = request["appleID"] as? String ?? ""
        let password = request["password"] as? String ?? ""
        await LuxStoreAnisetteRepair.prepare()
        let handler = LuxStoreSignInHandler(appleID: appleID, password: password, prompt: prompt)
        let context = StandaloneOperationContext(
            steps: .signIn,
            dbBackgroundContext: DatabaseManager.shared.persistentContainer.newBackgroundContext()
        )
        let operation = try SignInOperation(
            context: context,
            signInHandler: handler,
            anisetteServerHandler: handler,
            skipHowTos: true
        )
        do {
            let result = try await operation.execute()
            var response = await status()
            response["teamName"] = result.team.name
            return response
        } catch {
            return ["ok": false, "error": error.localizedDescription, "signedIn": AuthManager.shared.isAuthenticated]
        }
    }

    private static func signOut(request: [String: Any]) async -> [String: Any] {
        // Por defecto se conserva el certificado: así volver a entrar no obliga a crear otro
        // (en cuentas gratuitas, crear otro anula el que usan las apps ya instaladas).
        let keepCertificate = request["keepCertificate"] as? Bool ?? true
        await AuthManager.shared.signOut(keepCertificate: keepCertificate)
        return await status()
    }

    static func teamTypeName(_ type: ALTTeamType) -> String {
        switch type {
        case .free: return "free"
        case .individual: return "individual"
        case .organization: return "organization"
        default: return "unknown"
        }
    }
}

// MARK: - JSON

enum LuxStoreJSON {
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
            return "{\"ok\":false,\"error\":\"JSON no válido\"}"
        }
        return string
    }
}

// MARK: - Preguntas a la interfaz de LuxStore

/// Sustituye a SignInFlowHandler: en vez de abrir pantallas de SideStore, pregunta a LuxStore.
final class LuxStoreSignInHandler: SignInHandler, AnisetteServerHandler, @unchecked Sendable {
    private let prompt: LuxStorePrompt
    private var pendingCredentials: (String, String)?

    init(appleID: String, password: String, prompt: @escaping LuxStorePrompt) {
        self.prompt = prompt
        if !appleID.isEmpty && !password.isEmpty {
            self.pendingCredentials = (appleID, password)
        }
    }

    /// Envía una pregunta a la interfaz y espera su respuesta (también en JSON).
    private func ask(_ question: [String: Any]) async -> [String: Any] {
        let json = LuxStoreJSON.encode(question)
        return await withCheckedContinuation { continuation in
            var resumed = false
            let lock = NSLock()
            self.prompt(json) { reply in
                lock.lock()
                defer { lock.unlock() }
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: LuxStoreJSON.decode(reply))
            }
        }
    }

    // Credenciales: las primeras vienen con la petición; si fallan, se vuelven a pedir.
    func credentials() async throws -> (String, String) {
        if let credentials = pendingCredentials {
            pendingCredentials = nil
            return credentials
        }
        let reply = await ask(["kind": "credentials"])
        guard reply["action"] as? String == "submit",
              let appleID = reply["appleID"] as? String, !appleID.isEmpty,
              let password = reply["password"] as? String, !password.isEmpty else {
            throw OperationError.cancelled
        }
        return (appleID, password)
    }

    func handleSignInResult(_ result: Result<(ALTAccount, ALTAppleAPISession), Error>) async {
        if case .failure(let error) = result {
            _ = await ask(["kind": "info", "title": "No se pudo iniciar sesión", "message": error.localizedDescription])
        }
    }

    func verificationCode(for request: TwoFactorRequest) async throws -> TwoFactorResponse {
        var question: [String: Any] = ["kind": "code"]
        switch request {
        case .selectDeliveryMethod(let preferredMode, let phoneNumbers):
            question["mode"] = "select"
            question["preferred"] = preferredMode.rawValue
            question["phones"] = phoneNumbers.map { ["id": $0.id, "number": $0.number] }
        case .trustedDevice(let error):
            question["mode"] = "trustedDevice"
            question["error"] = error ?? ""
        case .sms(let phoneNumbers, let activeID, let error):
            question["mode"] = "sms"
            question["phones"] = phoneNumbers.map { ["id": $0.id, "number": $0.number] }
            question["activeID"] = activeID
            question["error"] = error ?? ""
        case .voice(let phoneNumbers, let activeID, let error):
            question["mode"] = "voice"
            question["phones"] = phoneNumbers.map { ["id": $0.id, "number": $0.number] }
            question["activeID"] = activeID
            question["error"] = error ?? ""
        }
        let reply = await ask(question)
        switch reply["action"] as? String {
        case "code":
            let code = (reply["code"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return code.isEmpty ? .cancel : .verificationCode(code)
        case "trustedDevice":
            return .requestTrustedDevice
        case "sms":
            return .requestSMS(phoneID: reply["phoneID"] as? String ?? "")
        case "voice":
            return .requestVoice(phoneID: reply["phoneID"] as? String ?? "")
        default:
            return .cancel
        }
    }

    func accountRepair(url: URL, message: String) async -> AccountRepairDecision {
        let reply = await ask(["kind": "repair", "message": message, "url": url.absoluteString])
        return reply["action"] as? String == "proceed" ? .proceed : .cancel
    }

    // Seguridad: por defecto NO se revoca nada; solo si el usuario elige certificados concretos.
    func resolveRevocation(certificates: [ALTX509Certificate], teamType: ALTTeamType) async throws -> RevokeDecision {
        let formatter = ISO8601DateFormatter()
        let list: [[String: Any]] = certificates.map { certificate in
            [
                "serial": certificate.serialNumber,
                "name": certificate.machineName ?? certificate.name,
                "expires": certificate.expiryDate != Date.distantPast ? formatter.string(from: certificate.expiryDate) : ""
            ]
        }
        let reply = await ask(["kind": "revoke", "teamType": LuxStoreEngine.teamTypeName(teamType), "certificates": list])
        guard reply["action"] as? String == "revoke",
              let serials = reply["serials"] as? [String], !serials.isEmpty else {
            return .keepExisting
        }
        let selected = certificates.filter { serials.contains($0.serialNumber) }
        return selected.isEmpty ? .keepExisting : .revokeSelected(selected)
    }

    func resolveTeam(_ teams: [ALTTeam]) async throws -> ALTTeam {
        if teams.count == 1, let team = teams.first {
            return team
        }
        let reply = await ask(["kind": "team", "teams": teams.map { ["id": $0.identifier, "name": $0.name, "type": LuxStoreEngine.teamTypeName($0.type)] }])
        if let id = reply["id"] as? String, let team = teams.first(where: { $0.identifier == id }) {
            return team
        }
        throw OperationError.cancelled
    }

    func resolveProvisioningError(_ error: Error) async -> ProvisioningErrorDecision {
        return await decision(title: "Error del portal de desarrollador", error: error)
    }

    func resolveDeviceRegistrationErrors(_ error: Error) async -> ProvisioningErrorDecision {
        return await decision(title: "No se pudo registrar el iPhone", error: error)
    }

    private func decision(title: String, error: Error) async -> ProvisioningErrorDecision {
        let reply = await ask(["kind": "error", "title": title, "message": error.localizedDescription])
        switch reply["action"] as? String {
        case "retry": return .retry
        case "skip": return .skip
        default: return .cancel
        }
    }

    func resolvePostAuth() async {}

    func showCertificateSkipAcknowledgment() async {
        _ = await ask(["kind": "info", "title": "Certificado pendiente",
                       "message": "No hay certificado de firma activo. Puedes configurarlo más tarde en Certificados."])
    }

    func showDeviceRegistrationSkipAcknowledgment() async {
        _ = await ask(["kind": "info", "title": "iPhone sin registrar",
                       "message": "Hasta registrar este iPhone no se pueden instalar ni renovar apps."])
    }

    func resolveResign(mismatchReason: CodeSignValidationReason, context: StandaloneOperationContext) async throws -> Bool {
        let reply = await ask(["kind": "resign", "reason": String(describing: mismatchReason)])
        return reply["action"] as? String == "yes"
    }

    func complete() async {}

    func warnOutdatedAnisetteServer() async throws -> Bool {
        let reply = await ask(["kind": "anisetteOutdated"])
        return reply["action"] as? String == "continue"
    }
}
