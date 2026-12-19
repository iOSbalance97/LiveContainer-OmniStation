//
//  LuxStoreCertificatesEngine.swift
//  SideStore (LuxStore)
//
//  Certificados y App IDs gestionados desde LuxStore, al estilo de iloader.
//  Lo local (ver, usar, borrar, exportar e importar .p12) funciona aunque no haya sesión;
//  lo de Apple (ver en el servidor, revocar, App IDs) necesita la sesión iniciada.
//  Los .p12 entran y salen por la carpeta compartida del grupo (LuxStoreInbox / LuxStoreOutbox).
//  Necesita pruebas en el iPhone.
//

import Foundation
import SideSign

enum LuxStoreCertificatesEngine {
    static let outboxFolder = "LuxStoreOutbox"

    static func list() async -> [String: Any] {
        let manager = CertificateManager.shared
        let activeSerial = manager.activeCertificate?.certificate.serialNumber
        var local = manager.getAllLocalX509Certificates()
        if let active = manager.activeCertificate?.certificate.certificate,
           !local.contains(where: { $0.serialNumber == active.serialNumber }) {
            local.append(active)
        }

        var remote: [ALTX509Certificate] = []
        var remoteError: String? = nil
        let signedIn = AuthManager.shared.isAuthenticated
        if signedIn {
            do {
                remote = try await DeveloperPortalProxy.shared.fetchCertificates()
            } catch {
                remoteError = error.localizedDescription
            }
        }
        let remoteSerials = Set(remote.map(\.serialNumber))

        var all = local
        for cert in remote where !all.contains(where: { $0.serialNumber == cert.serialNumber }) {
            all.append(cert)
        }

        let items: [[String: Any]] = all.map { cert in
            [
                "serial": cert.serialNumber,
                "name": cert.machineName ?? cert.name,
                "machineName": cert.machineName ?? "",
                "hasPrivateKey": manager.getSignableCertificate(for: cert.serialNumber) != nil,
                "isActive": cert.serialNumber == activeSerial,
                "onApple": remoteSerials.contains(cert.serialNumber),
                "isLocal": local.contains(where: { $0.serialNumber == cert.serialNumber })
            ]
        }
        var response: [String: Any] = ["ok": true, "certificates": items, "signedIn": signedIn, "checkedApple": signedIn && remoteError == nil]
        if let remoteError { response["appleError"] = remoteError }
        return response
    }

    static func activate(_ serial: String) async -> [String: Any] {
        guard let signable = CertificateManager.shared.getSignableCertificate(for: serial) else {
            return error("No se puede usar: falta la clave privada de este certificado.")
        }
        do {
            try CertificateManager.shared.setActiveCertificate(signable)
        } catch {
            return self.error(error.localizedDescription)
        }
        return await list()
    }

    static func deleteLocal(_ serial: String) async -> [String: Any] {
        if CertificateManager.shared.activeCertificate?.certificate.serialNumber == serial {
            CertificateManager.shared.clearActiveCertificate()
        }
        CertificateManager.shared.deleteCertificate(serialNumber: serial)
        return await list()
    }

    /// Revoca en Apple. Por defecto conserva la copia local (con su clave).
    /// Ojo: en cuentas gratuitas, las apps firmadas con él dejan de abrir.
    static func revoke(_ serial: String, keepLocal: Bool) async -> [String: Any] {
        do {
            let remote = try await DeveloperPortalProxy.shared.fetchCertificates()
            guard let cert = remote.first(where: { $0.serialNumber == serial }) else {
                return error("Ese certificado ya no está en Apple (ya estaba revocado).")
            }
            _ = try await DeveloperPortalProxy.shared.revokeCertificate(cert)
            if !keepLocal {
                if CertificateManager.shared.activeCertificate?.certificate.serialNumber == serial {
                    CertificateManager.shared.clearActiveCertificate()
                }
                CertificateManager.shared.deleteCertificate(serialNumber: serial)
            }
            return await list()
        } catch {
            return self.error(error.localizedDescription)
        }
    }

    /// Exporta el .p12 (con contraseña si se da) a la carpeta compartida y devuelve el nombre del archivo.
    static func export(_ serial: String, password: String?) async -> [String: Any] {
        guard let signable = CertificateManager.shared.getSignableCertificate(for: serial) else {
            return error("No se puede exportar: falta la clave privada de este certificado.")
        }
        guard let shared = FileManager.default.altstoreSharedDirectory else {
            return error("No se encuentra la carpeta compartida.")
        }
        do {
            let pass = (password?.isEmpty ?? true) ? nil : password
            let data = try CertificateStore.export(signable, password: pass)
            let folder = shared.appendingPathComponent(outboxFolder, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let base = (signable.certificate.machineName ?? "Certificado")
                .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: " -_")).inverted).joined()
            let fileName = "\(base.isEmpty ? "Certificado" : base)-\(serial.suffix(6)).p12"
            try data.write(to: folder.appendingPathComponent(fileName), options: .atomic)
            return ["ok": true, "file": fileName]
        } catch {
            return self.error(error.localizedDescription)
        }
    }

    /// Importa un .p12 dejado en LuxStoreInbox. Si makeActive, pasa a ser el certificado con el que se firma.
    static func importP12(named fileName: String, password: String?, makeActive: Bool) async -> [String: Any] {
        guard let shared = FileManager.default.altstoreSharedDirectory else {
            return error("No se encuentra la carpeta compartida.")
        }
        let url = shared.appendingPathComponent(LuxStoreAppsEngine.inboxFolder)
            .appendingPathComponent((fileName as NSString).lastPathComponent)
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let data = try Data(contentsOf: url)
            let pass = (password?.isEmpty ?? true) ? nil : password
            let cert = try CertificateStore.load(data, password: pass)
            CertificateManager.shared.saveCertificate(cert)
            if makeActive {
                try CertificateManager.shared.setActiveCertificate(cert)
            }
            return await list()
        } catch {
            return self.error("No se pudo importar (¿contraseña correcta?): \(error.localizedDescription)")
        }
    }

    // MARK: - App IDs

    static func appIDs() async -> [String: Any] {
        guard AuthManager.shared.isAuthenticated else { return error("Inicia sesión para ver los App IDs.") }
        do {
            let ids = try await DeveloperPortalProxy.shared.fetchAppIDs()
            let items: [[String: Any]] = ids
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map { id in
                    var item: [String: Any] = ["identifier": id.identifier, "name": id.name, "bundleID": id.bundleIdentifier]
                    if let date = id.expirationDate { item["expiration"] = date.timeIntervalSince1970 }
                    return item
                }
            return ["ok": true, "appIDs": items]
        } catch {
            return self.error(error.localizedDescription)
        }
    }

    static func deleteAppID(_ identifier: String) async -> [String: Any] {
        do {
            let ids = try await DeveloperPortalProxy.shared.fetchAppIDs()
            guard let id = ids.first(where: { $0.identifier == identifier }) else { return await appIDs() }
            _ = try await DeveloperPortalProxy.shared.deleteAppID(id)
            return await appIDs()
        } catch {
            return self.error(error.localizedDescription)
        }
    }

    private static func error(_ message: String) -> [String: Any] {
        ["ok": false, "error": message]
    }
}
