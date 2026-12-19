//
//  LuxStoreSettingsEngine.swift
//  SideStore (LuxStore)
//
//  Ajustes de anisette de SideStore desde LuxStore: lista de servidores, servidor elegido,
//  rotación y actualizar la lista. Necesita pruebas en el iPhone.
//

import Foundation
import SideSign

enum LuxStoreSettingsEngine {
    static func anisette() async -> [String: Any] {
        let servers = await AnisetteServersManager.shared.loadLocalServers()
        let items: [[String: Any]] = servers.filter { !$0.isHidden }.map { ["name": $0.name, "address": $0.address] }
        let defaults = UserDefaults.standard
        return [
            "ok": true,
            "servers": items,
            "selected": defaults.menuAnisetteURL,
            "rotation": !defaults.disableAnisetteRotation,
            "onDevice": defaults.useOnDeviceAnisette
        ]
    }

    static func setAnisette(_ request: [String: Any]) async -> [String: Any] {
        let defaults = UserDefaults.standard
        if let address = request["server"] as? String, !address.isEmpty {
            defaults.menuAnisetteURL = address
            AnisetteDataManager.shared.clearCache()
        }
        if let rotation = request["rotation"] as? Bool {
            defaults.disableAnisetteRotation = !rotation
        }
        return await anisette()
    }

    static func syncServers() async -> [String: Any] {
        do {
            _ = try await AnisetteServersManager.shared.syncWithRemote(forceRemote: true)
            return await anisette()
        } catch {
            var response = await anisette()
            response["ok"] = false
            response["error"] = "No se pudo descargar la lista (\(error.localizedDescription)). Se mantiene la que había."
            return response
        }
    }
}
