//
//  LuxStoreSideBySideEngine.swift
//  SideStore (LuxStore)
//
//  Side by Side: instalar LuxStore en otro iPhone desde este, por la Wi-Fi, como SideInstaller
//  (que se usa solo como referencia: SideInstaller by FrizzleM).
//
//  1. Emparejar: este iPhone se anuncia como «LuxStore»; en el otro: Ajustes › Privacidad y
//     seguridad › Modo desarrollador › «Emparejar con LuxStore», y se escribe el código que sale aquí.
//     Resultado: el archivo de emparejamiento del otro iPhone.
//  2. Instalar: el motor deja de hablar con este iPhone y se conecta al otro por su IP (modo servidor
//     remoto), registra su UDID en la cuenta, firma e instala LuxStore con progreso real y, pase lo que
//     pase, vuelve a dejar todo como estaba para este iPhone (conexión, UDID y emparejamiento).
//  3. El archivo de emparejamiento se entrega para pasarlo al otro iPhone (AirDrop) y que se abra ya
//     configurado; el certificado se pasa con «Exportar .p12» si se usa el mismo Apple ID.
//
//  Necesita pruebas en dos iPhone.
//

import Foundation
import UIKit
import SideSign
import Minimuxer
import MinimuxerCommon

enum LuxStoreSideBySideEngine {
    static let hostName = "LuxStore"
    static let releaseIPA = "https://github.com/iOSbalance97/LiveContainer-OmniStation/releases/download/luxstore/LuxStore.ipa"

    private static var pairingFolder: URL {
        let folder = FileManager.default.documentsDirectory.appendingPathComponent("LuxStoreSideBySide", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    // MARK: - 1. Emparejar

    static func pair(prompt: @escaping LuxStorePrompt) async -> [String: Any] {
        let folder = pairingFolder.path
        minimuxer.wirelessPair.onPinReceived = { pin in
            prompt(LuxStoreJSON.encode(["kind": "sbsPin", "pin": pin])) { _ in }
        }
        minimuxer.wirelessPair.onReadyToPair = { _, _ in
            prompt(LuxStoreJSON.encode(["kind": "sbsWaiting"])) { _ in }
        }
        let result: Result<(path: String, name: String, model: String), Error> = await withCheckedContinuation { continuation in
            minimuxer.wirelessPair.start(
                hostName: hostName,
                hostModel: MinimuxerConstants.defaultHostModel,
                outPath: folder,
                resolveFileName: { name, _ in
                    let safe = name.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined()
                    return "\(safe.isEmpty ? "iPhone" : safe)-\(Int(Date().timeIntervalSince1970)).plist"
                },
                completion: { outcome in
                    switch outcome {
                    case .success(let record):
                        continuation.resume(returning: .success((record.pairingFilePath, record.name, record.model)))
                    case .failure(let error):
                        continuation.resume(returning: .failure(error))
                    }
                }
            )
        }
        minimuxer.wirelessPair.onPinReceived = nil
        minimuxer.wirelessPair.onReadyToPair = nil
        switch result {
        case .success(let record):
            return ["ok": true,
                    "pairingFile": (record.path as NSString).lastPathComponent,
                    "deviceName": record.name,
                    "model": record.model]
        case .failure(let error):
            return ["ok": false, "error": "No se pudo emparejar: \(error.localizedDescription)"]
        }
    }

    static func cancelPairing() -> [String: Any] {
        minimuxer.wirelessPair.stop()
        return ["ok": true]
    }

    // MARK: - 2. Instalar

    /// ipa: «download» (la última LuxStore publicada) o el nombre de un archivo dejado en LuxStoreInbox.
    static func install(targetIP rawIP: String, pairingFile: String, deviceName: String, ipa: String,
                        prompt: @escaping LuxStorePrompt) async -> [String: Any] {
        let targetIP = rawIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !targetIP.isEmpty else { return ["ok": false, "error": "Falta la dirección IP del otro iPhone."] }
        let pairingURL = pairingFolder.appendingPathComponent((pairingFile as NSString).lastPathComponent)
        guard let targetPairing = try? String(contentsOf: pairingURL, encoding: .utf8) else {
            return ["ok": false, "error": "No se encuentra el archivo de emparejamiento del otro iPhone. Vuelve a emparejar."]
        }
        guard AuthManager.shared.isAuthenticated else {
            return ["ok": false, "error": "Inicia sesión en LuxStore antes de instalar en otro iPhone."]
        }

        // El IPA: copia local antes de tocar la conexión (la descarga necesita internet normal).
        func step(_ title: String, _ fraction: Double) {
            prompt(LuxStoreJSON.encode(["kind": "progress", "title": title, "fraction": fraction])) { _ in }
        }
        step("Preparando LuxStore", 0.02)
        let ipaURL: URL
        do {
            ipaURL = try await prepareIPA(ipa)
        } catch {
            return ["ok": false, "error": "No se pudo preparar LuxStore: \(error.localizedDescription)"]
        }
        defer { try? FileManager.default.removeItem(at: ipaURL) }

        // Lo que hay que dejar como estaba
        let savedUDID = Keychain.shared.deviceUDID
        let (savedUseLocalVPN, savedRemoteIP) = await MainActor.run {
            (ConnectionConfig.shared.useLocalVPN, ConnectionConfig.shared.remoteServerIp)
        }
        let savedAppLimitDisabled = UserDefaults.standard.isAppLimitDisabled
        let existingBundleIDs = await installedBundleIDs()

        var failure: String? = nil
        do {
            step("Conectando con \(deviceName)", 0.08)
            try? await minimuxerStop()
            await MainActor.run {
                ConnectionConfig.shared.useLocalVPN = false
                ConnectionConfig.shared.remoteServerIp = targetIP
            }
            Keychain.shared.deviceUDID = nil
            try await minimuxerStart(targetPairing)
            let udid = try await fetchUDID(forceLive: true)

            step("Registrando \(deviceName) en tu cuenta", 0.16)
            let team = try await AuthManager.shared.getAuthenticatedTeam()
            let devices = try await DeveloperPortalProxy.shared.fetchDevices(for: team, types: .all)
            if !devices.contains(where: { $0.identifier.caseInsensitiveCompare(udid) == .orderedSame }) {
                _ = try await DeveloperPortalProxy.shared.registerDevice(name: deviceName, identifier: udid,
                                                                       type: DeveloperPortalProxy.currentDeviceType, team: team)
            }

            // El límite de apps de este iPhone no aplica al otro: se quita mientras se instala.
            UserDefaults.standard.isAppLimitDisabled = true
            step("Firmando e instalando", 0.22)
            let result: Result<InstalledApp, Error> = await withCheckedContinuation { continuation in
                DispatchQueue.main.async {
                    let group = AppManager.shared.install(.url(ipaURL), presentingViewController: nil) { result in
                        continuation.resume(returning: result)
                    }
                    watch(group.progress, prompt: prompt)
                }
            }
            if case .failure(let error) = result {
                throw error
            }
        } catch {
            failure = error.localizedDescription
        }

        // Vuelta a este iPhone, haya ido bien o mal
        step("Volviendo a tu iPhone", 0.97)
        UserDefaults.standard.isAppLimitDisabled = savedAppLimitDisabled
        await forgetAppsInstalledElsewhere(keeping: existingBundleIDs)
        try? await minimuxerStop()
        await MainActor.run {
            ConnectionConfig.shared.useLocalVPN = savedUseLocalVPN
            ConnectionConfig.shared.remoteServerIp = savedRemoteIP
        }
        Keychain.shared.deviceUDID = savedUDID
        if let ownPairing = PairingFileManager.shared.fetchPairingFile() {
            try? await AppBootManager.shared.startMinimuxer(pairingFile: ownPairing)
        }
        await LuxStoreAppsEngine.publish()
        prompt(LuxStoreJSON.encode(["kind": "progress", "title": "", "fraction": 1.0, "done": true])) { _ in }

        if let failure {
            return ["ok": false, "error": failure]
        }
        // Archivo de emparejamiento listo para pasarlo al otro iPhone
        var response: [String: Any] = ["ok": true]
        if let shared = FileManager.default.altstoreSharedDirectory {
            let outbox = shared.appendingPathComponent(LuxStoreCertificatesEngine.outboxFolder, isDirectory: true)
            try? FileManager.default.createDirectory(at: outbox, withIntermediateDirectories: true)
            let safe = deviceName.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined()
            let name = "Emparejamiento-\(safe.isEmpty ? "iPhone" : safe).plist"
            let destination = outbox.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: destination)
            if (try? FileManager.default.copyItem(at: pairingURL, to: destination)) != nil {
                response["pairingShareFile"] = name
            }
        }
        return response
    }

    private static func prepareIPA(_ ipa: String) async throws -> URL {
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent("SideBySide-\(UUID().uuidString).ipa")
        if ipa == "download" {
            guard let url = URL(string: releaseIPA) else { throw OperationError.invalidParameters("URL no válida") }
            let (temp, response) = try await URLSession.shared.download(from: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw OperationError.invalidParameters("La descarga respondió \(http.statusCode)")
            }
            try FileManager.default.moveItem(at: temp, to: destination)
        } else {
            guard let shared = FileManager.default.altstoreSharedDirectory else {
                throw OperationError.invalidParameters("No se encuentra la carpeta compartida")
            }
            let source = shared.appendingPathComponent(LuxStoreAppsEngine.inboxFolder).appendingPathComponent((ipa as NSString).lastPathComponent)
            try FileManager.default.moveItem(at: source, to: destination)
        }
        return destination
    }

    private static func installedBundleIDs() async -> Set<String> {
        let context = DatabaseManager.shared.viewContext
        return await context.performAsync {
            let request = InstalledApp.fetchRequest()
            return Set(((try? context.fetch(request)) ?? []).map(\.bundleIdentifier))
        }
    }

    /// La app instalada en el otro iPhone no es de este: se quita de la lista para que este iPhone no
    /// intente renovarla. No se desinstala nada.
    private static func forgetAppsInstalledElsewhere(keeping existing: Set<String>) async {
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        try? await context.performAsync {
            let request = InstalledApp.fetchRequest()
            let all = (try? context.fetch(request)) ?? []
            for app in all where !existing.contains(app.bundleIdentifier) {
                context.delete(app)
            }
            try context.save()
        }
    }

    private static func watch(_ progress: Progress, prompt: @escaping LuxStorePrompt) {
        Task {
            var last = -1
            while !progress.isFinished && !progress.isCancelled {
                // la firma y la subida ocupan del 22 % al 95 % de la barra
                let fraction = 0.22 + progress.fractionCompleted * 0.73
                let percent = Int(fraction * 100)
                if percent != last {
                    last = percent
                    prompt(LuxStoreJSON.encode(["kind": "progress", "title": "Firmando e instalando", "fraction": fraction])) { _ in }
                }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        }
    }
}
