//
//  LuxStoreStatus.swift
//  LiveContainerSwiftUI
//
//  LuxStore, fase 1: comprueba sola cada pieza (firma, VPN, emparejamiento, EMProxy)
//  y arregla lo que puede sin que el usuario entre en los ajustes avanzados de SideStore.
//

import Foundation
import SwiftUI

enum LuxStoreCheckState {
    case ok
    case attention
    case problem
}

enum LuxStoreVPNKind: String {
    case wireGuard = "wireguard"
    case localDevVPN = "localdevvpn"

    var name: String { self == .wireGuard ? "WireGuard" : "LocalDevVPN" }
}

/// Automático (por defecto): LuxStore mira la dirección del túnel conectado.
/// WireGuard exportado por SideStore usa 10.7.0.10; LocalDevVPN usa 10.7.1.1.
enum LuxStoreVPNMode: String {
    case automatic = "auto"
    case wireGuard = "wireguard"
    case localDevVPN = "localdevvpn"
}

struct LuxStoreCheck: Identifiable {
    let id: String
    let icon: String
    let title: String
    let detail: String
    /// Nombre técnico de lo que se comprueba, en pequeño, para quien sepa qué está tocando.
    let technical: String
    let state: LuxStoreCheckState
}

final class LuxStoreStatus: ObservableObject {
    /// Variante de prueba instalada al lado del LiveContainer bueno (LuxStore-Prueba.ipa).
    static var isTestVariant: Bool {
        return (Bundle.main.object(forInfoDictionaryKey: "LuxStoreVariant") as? Bool) ?? false
    }
    static let testVariantWarning = "Versión de prueba: inicia sesión solo con un Apple ID distinto al de tu instalación buena. Con el mismo Apple ID crearía otro certificado y dejarían de funcionar sus apps."

    static let sideStoreBundleId = "com.SideStore.SideStore"
    static let emProxyKey = "enableEMPforWireguard"
    static let vpnKindKey = "LuxStoreVPNKind"
    static let detectedVPNKey = "LuxStoreDetectedVPN"

    @Published var expirationDate: Date? = nil
    @Published var hasVPNInterface = false
    @Published var hasPairingFile = false
    @Published var pairingFileName: String? = nil
    @Published var emProxyEnabled = false
    /// VPN efectiva: la elegida a mano o, en automático, la detectada (o la última detectada).
    @Published var vpnKind: LuxStoreVPNKind? = nil
    @Published var vpnMode: LuxStoreVPNMode = .automatic
    @Published var tunnelAddress: String? = nil
    @Published var lastCheck: Date? = nil

    // MARK: - Datos derivados

    var secondsLeft: TimeInterval {
        guard let expirationDate else { return 0 }
        return max(0, expirationDate.timeIntervalSinceNow)
    }

    var daysLeft: Int {
        // Como SideStore: recién firmada cuenta 7 días, no 6 (se redondea hacia arriba).
        return Int((secondsLeft / 86400).rounded(.up))
    }

    /// Fracción del anillo: 7 días = anillo lleno.
    var ringFraction: Double {
        guard expirationDate != nil else { return 0 }
        return min(1, max(0, secondsLeft / (7 * 86400)))
    }

    var signatureState: LuxStoreCheckState {
        guard expirationDate != nil else { return .attention }
        if secondsLeft <= 0 { return .problem }
        if secondsLeft < 3 * 86400 { return .attention }
        return .ok
    }

    var connectionState: LuxStoreCheckState {
        if !hasVPNInterface { return .attention }
        if vpnKind == .wireGuard && !emProxyEnabled { return .problem }
        return .ok
    }

    var overallState: LuxStoreCheckState {
        let states = [signatureState, connectionState, hasPairingFile ? .ok : LuxStoreCheckState.problem]
        if states.contains(.problem) { return .problem }
        if states.contains(.attention) { return .attention }
        return .ok
    }

    var headline: String {
        if signatureState == .problem { return "La firma ha caducado" }
        if !hasPairingFile { return "Falta el archivo de emparejamiento" }
        if vpnKind == .wireGuard && !emProxyEnabled { return "Falta activar el servidor de WireGuard" }
        if signatureState == .attention && expirationDate != nil { return "Renueva pronto" }
        if !hasVPNInterface { return "Conecta la VPN para renovar" }
        if expirationDate == nil { return "No se pudo leer la caducidad" }
        return "Todo en orden"
    }

    var remainingText: String {
        guard expirationDate != nil else { return "—" }
        if secondsLeft <= 0 { return "0" }
        if secondsLeft >= 86400 { return "\(daysLeft)" }
        return "\(max(1, Int(secondsLeft / 3600)))"
    }

    var remainingUnit: String {
        guard expirationDate != nil, secondsLeft > 0 else { return "días" }
        if secondsLeft >= 86400 { return daysLeft == 1 ? "día" : "días" }
        let hours = max(1, Int(secondsLeft / 3600))
        return hours == 1 ? "hora" : "horas"
    }

    var checks: [LuxStoreCheck] {
        var list: [LuxStoreCheck] = []

        let signatureDetail: String
        if let expirationDate {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "es_ES")
            formatter.dateFormat = "EEEE d 'de' MMMM, HH:mm"
            signatureDetail = secondsLeft > 0 ? "Caduca el \(formatter.string(from: expirationDate))" : "Hay que renovar ya"
        } else {
            signatureDetail = "No se encontró el perfil de firma"
        }
        list.append(LuxStoreCheck(id: "firma", icon: "checkmark.seal.fill", title: "Firma", detail: signatureDetail,
                                  technical: "embedded.mobileprovision · ExpirationDate", state: signatureState))

        let vpnDetail: String
        if hasVPNInterface {
            vpnDetail = vpnKind == nil ? "Conectada" : "Conectada (\(vpnKind!.name)\(vpnMode == .automatic ? ", detectada sola" : ""))"
        } else {
            vpnDetail = "Desconectada: solo hace falta al renovar o instalar"
        }
        list.append(LuxStoreCheck(id: "vpn", icon: "lock.shield.fill", title: "VPN", detail: vpnDetail,
                                  technical: tunnelAddress.map { "utun \($0) · destino 10.7.0.1" } ?? "Interfaz utun con IPv4 · destino 10.7.0.1",
                                  state: hasVPNInterface ? .ok : .attention))

        if vpnKind == .wireGuard {
            list.append(LuxStoreCheck(id: "emproxy", icon: "bolt.horizontal.circle.fill", title: "Servidor para WireGuard",
                                      detail: emProxyEnabled ? "Activado" : "Apagado: sin él falla el registro del dispositivo",
                                      technical: "EMProxy · enableEMPforWireguard · 127.0.0.1:51820",
                                      state: emProxyEnabled ? .ok : .problem))
        }

        list.append(LuxStoreCheck(id: "emparejamiento", icon: "link.circle.fill", title: "Emparejamiento",
                                  detail: hasPairingFile ? "Archivo de este iPhone guardado" : "Importa el archivo de emparejamiento (Ajustes avanzados del motor)",
                                  technical: pairingFileName ?? "ALTPairingFile.mobiledevicepairing",
                                  state: hasPairingFile ? .ok : .problem))
        return list
    }

    // MARK: - Comprobaciones

    func refresh() {
        expirationDate = LuxStoreStatus.readProvisionExpiration()
        tunnelAddress = LuxStoreStatus.vpnTunnelIPv4()
        hasVPNInterface = tunnelAddress != nil
        pairingFileName = LuxStoreStatus.pairingFile()
        hasPairingFile = pairingFileName != nil
        // el núcleo de LuxStore trae EMProxy encendido de fábrica: sin ajuste guardado, cuenta como encendido
        emProxyEnabled = (LuxStoreStatus.sideStoreDefaults()?.object(forKey: LuxStoreStatus.emProxyKey) as? Bool) ?? true
        let defaults = UserDefaults.standard
        vpnMode = LuxStoreVPNMode(rawValue: defaults.string(forKey: LuxStoreStatus.vpnKindKey) ?? "") ?? .automatic
        if let detected = LuxStoreStatus.detectVPN(fromAddress: tunnelAddress) {
            defaults.set(detected.rawValue, forKey: LuxStoreStatus.detectedVPNKey)
        }
        switch vpnMode {
        case .wireGuard:
            vpnKind = .wireGuard
        case .localDevVPN:
            vpnKind = .localDevVPN
        case .automatic:
            vpnKind = LuxStoreVPNKind(rawValue: defaults.string(forKey: LuxStoreStatus.detectedVPNKey) ?? "")
        }
        lastCheck = Date()
        autoFix()
    }

    /// Arreglos automáticos: con WireGuard, SideStore necesita EMProxy encendido (viene apagado de fábrica);
    /// con LocalDevVPN, se deja apagado.
    func autoFix() {
        guard let vpnKind else { return }
        let wanted = vpnKind == .wireGuard
        if emProxyEnabled != wanted {
            setEMProxy(wanted)
        }
    }

    func chooseVPNMode(_ mode: LuxStoreVPNMode) {
        UserDefaults.standard.set(mode.rawValue, forKey: LuxStoreStatus.vpnKindKey)
        refresh()
    }

    /// 10.7.0.x (salvo el .1, que es el destino) = WireGuard de SideStore; 10.7.1.x = LocalDevVPN.
    static func detectVPN(fromAddress address: String?) -> LuxStoreVPNKind? {
        guard let address else { return nil }
        if address.hasPrefix("10.7.1.") { return .localDevVPN }
        if address.hasPrefix("10.7.0.") && address != "10.7.0.1" { return .wireGuard }
        return nil
    }

    func setEMProxy(_ enabled: Bool) {
        guard let defaults = LuxStoreStatus.sideStoreDefaults() else { return }
        defaults.set(enabled, forKey: LuxStoreStatus.emProxyKey)
        defaults.synchronize()
        emProxyEnabled = defaults.bool(forKey: LuxStoreStatus.emProxyKey)
    }

    // MARK: - Lectura del sistema

    /// Ajustes de la SideStore integrada (su contenedor está en Documents/SideStore).
    static func sideStoreDefaults() -> UserDefaults? {
        let container = LCPath.docPath.appendingPathComponent("SideStore")
        let prefs = container.appendingPathComponent("Library/Preferences")
        if !FileManager.default.fileExists(atPath: prefs.path) {
            try? FileManager.default.createDirectory(at: prefs, withIntermediateDirectories: true)
        }
        let defaults: UserDefaults? = UserDefaults()._init(withSuiteName: sideStoreBundleId, container: container)
        return defaults
    }

    /// Fecha de caducidad del perfil con el que está firmado LuxStore (LiveContainer).
    static func readProvisionExpiration() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8)),
              start.lowerBound < end.upperBound else {
            return nil
        }
        let plistData = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        return plist["ExpirationDate"] as? Date
    }

    /// Dirección IPv4 de la VPN de usuario (interfaz utun). Prefiere las del rango 10.7.x de SideStore.
    static func vpnTunnelIPv4() -> String? {
        var found: [String] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>? = nil
        guard getifaddrs(&ifaddr) == 0 else { return nil }
        defer { freeifaddrs(ifaddr) }
        var pointer = ifaddr
        while let current = pointer {
            let name = String(cString: current.pointee.ifa_name)
            let flags = Int32(bitPattern: current.pointee.ifa_flags)
            if name.hasPrefix("utun"), (flags & IFF_UP) != 0,
               let address = current.pointee.ifa_addr,
               address.pointee.sa_family == UInt8(AF_INET) {
                var inAddr = address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee.sin_addr }
                var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                if inet_ntop(AF_INET, &inAddr, &buffer, socklen_t(INET_ADDRSTRLEN)) != nil {
                    found.append(String(cString: buffer))
                }
            }
            pointer = current.pointee.ifa_next
        }
        return found.first { $0.hasPrefix("10.7.") } ?? found.first
    }

    /// La SideStore integrada guarda el archivo de emparejamiento en su carpeta Documents.
    static func pairingFile() -> String? {
        let documents = LCPath.docPath.appendingPathComponent("SideStore/Documents")
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: documents.path) else {
            return nil
        }
        return items.first { item in
            let lower = item.lowercased()
            return lower.hasSuffix(".mobiledevicepairing") || (lower.contains("pairing") && lower.hasSuffix(".plist"))
        }
    }
}
