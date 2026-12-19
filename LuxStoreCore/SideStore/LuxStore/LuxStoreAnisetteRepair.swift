//
//  LuxStoreAnisetteRepair.swift
//  SideStore (LuxStore)
//
//  Lo que arregló el inicio de sesión a mano (r/SideStore), hecho solo:
//  anisette en el dispositivo apagado, un único servidor fijo («SideStore (New)», sin rotación),
//  la configuración de cliente que ese servidor indica (/v3/client_info) guardada como ajustes propios
//  y, en la reparación completa, adi.pb reiniciado.
//

import Foundation

enum LuxStoreAnisetteRepair {
    static let preferredServerName = "SideStore (New)"
    static let preferredServer = "https://new.ani.sidestore.io"

    /// Antes de cada inicio de sesión desde LuxStore. No cierra sesión ni toca adi.pb.
    static func prepare() async {
        let defaults = UserDefaults.standard
        defaults.useOnDeviceAnisette = false
        defaults.disableAnisetteRotation = true
        await AnisetteServersManager.shared.ensureServersAvailable()
        await AnisetteServersManager.shared.preferServer(name: preferredServerName, address: preferredServer)
        await saveServerClientConfig(from: preferredServer)
    }

    /// Reparación completa: lo anterior + reiniciar adi.pb. Cierra la sesión de Apple, pero conserva
    /// el certificado (las apps instaladas siguen firmadas).
    static func repair() async {
        await prepare()
        await AuthManager.shared.signOut(keepCertificate: true, keepAnisetteData: false, keepAnisetteHeaders: true)
        debugLog("[LuxStore] Reparación de inicio de sesión hecha: adi.pb reiniciado, certificado conservado")
    }

    /// Igual que «Remote Server Sync › Fetch» + «Save as Overrides» de los ajustes de SideStore.
    private static func saveServerClientConfig(from server: String) async {
        guard let url = URL(string: server)?.appendingPathComponent("v3").appendingPathComponent("client_info") else { return }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: String] else { return }
            await AnisetteConfigManager.shared.saveServerHeaders(json)
            func value(_ keys: [String]) -> String? {
                for key in keys { if let v = json[key], !v.isEmpty { return v } }
                return nil
            }
            var config = await AnisetteConfigManager.shared.loadConfig()
            if let v = value(["client_info", "clientInfo", "X-Mme-Client-Info"]) { config.clientInfo = v }
            if let v = value(["user_agent", "userAgent", "User-Agent"]) { config.userAgent = v }
            await AnisetteConfigManager.shared.saveConfig(config)
            debugLog("[LuxStore] Configuración de cliente anisette guardada desde \(server)")
        } catch {
            debugLog("[LuxStore] No se pudo leer client_info de \(server): \(error)")
        }
    }
}
