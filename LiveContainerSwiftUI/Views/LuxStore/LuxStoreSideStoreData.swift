//
//  LuxStoreSideStoreData.swift
//  LiveContainerSwiftUI
//
//  LuxStore: lee lo que la SideStore integrada deja en la carpeta compartida del grupo de apps
//  (widget_data.json con sus apps e iconos, y luxstore_sources.json con sus fuentes)
//  para mostrarlo en las pestañas Apps y Fuentes de LiveContainer.
//  Necesita pruebas en el iPhone: la carpeta exacta depende del grupo de apps con que se firmó.
//

import Foundation
import SwiftUI

struct LuxStoreSideStoreApp: Codable, Identifiable {
    var name: String
    var bundleIdentifier: String
    var expirationDate: Date
    var refreshedDate: Date
    var tintColorHex: String?

    var id: String { bundleIdentifier }

    var secondsLeft: TimeInterval { max(0, expirationDate.timeIntervalSinceNow) }
}

struct LuxStoreSideStoreSource: Codable, Identifiable {
    var name: String
    var identifier: String
    var sourceURL: String
    var subtitle: String?
    var appCount: Int

    var id: String { identifier }
}

private struct LuxStoreWidgetSnapshot: Codable {
    var activeApps: [LuxStoreSideStoreApp]
    var allApps: [LuxStoreSideStoreApp]
    var lastUpdated: Date
}

private struct LuxStoreSourcesSnapshot: Codable {
    var sources: [LuxStoreSideStoreSource]
    var lastUpdated: Date
}

final class LuxStoreSideStoreData: ObservableObject {
    /// Identificador con que SideStore se registra a sí misma (en LuxStore es la propia app).
    static let selfBundleId = "com.SideStore.SideStore"

    @Published var activeApps: [LuxStoreSideStoreApp] = []
    @Published var inactiveApps: [LuxStoreSideStoreApp] = []
    @Published var sources: [LuxStoreSideStoreSource] = []
    @Published var lastUpdated: Date? = nil
    @Published var dataFolder: URL? = nil

    private var iconCache: [String: UIImage] = [:]

    func reload() {
        let folder = LuxStoreSideStoreData.findDataFolder()
        dataFolder = folder
        iconCache = [:]
        guard let folder else {
            activeApps = []
            inactiveApps = []
            sources = []
            lastUpdated = nil
            return
        }
        let decoder = JSONDecoder()
        if let data = try? Data(contentsOf: folder.appendingPathComponent("widget_data.json")),
           let snapshot = try? decoder.decode(LuxStoreWidgetSnapshot.self, from: data) {
            let activeIds = Set(snapshot.activeApps.map { $0.bundleIdentifier })
            activeApps = snapshot.activeApps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            inactiveApps = snapshot.allApps
                .filter { !activeIds.contains($0.bundleIdentifier) }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            lastUpdated = snapshot.lastUpdated
        } else {
            activeApps = []
            inactiveApps = []
            lastUpdated = nil
        }
        if let data = try? Data(contentsOf: folder.appendingPathComponent("luxstore_sources.json")),
           let snapshot = try? decoder.decode(LuxStoreSourcesSnapshot.self, from: data) {
            sources = snapshot.sources
        } else {
            sources = []
        }
    }

    func icon(for app: LuxStoreSideStoreApp) -> UIImage? {
        if let cached = iconCache[app.bundleIdentifier] {
            return cached
        }
        guard let folder = dataFolder else { return nil }
        let url = folder.appendingPathComponent("WidgetIcons").appendingPathComponent("\(app.bundleIdentifier).png")
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        iconCache[app.bundleIdentifier] = image
        return image
    }

    func displayName(for app: LuxStoreSideStoreApp) -> String {
        if app.bundleIdentifier == LuxStoreSideStoreData.selfBundleId {
            return "LuxStore"
        }
        return app.name
    }

    /// Busca widget_data.json en las carpetas compartidas posibles y se queda con la más reciente.
    static func findDataFolder() -> URL? {
        var candidates: [URL] = []
        if let group = LCSharedUtils.appGroupPath() {
            candidates.append(group)
        }
        if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.SideStore.SideStore") {
            candidates.append(group)
        }
        let fm = FileManager.default
        var best: (URL, Date)? = nil
        for folder in candidates {
            let file = folder.appendingPathComponent("widget_data.json")
            guard let attributes = try? fm.attributesOfItem(atPath: file.path),
                  let modified = attributes[.modificationDate] as? Date else {
                continue
            }
            if best == nil || modified > best!.1 {
                best = (folder, modified)
            }
        }
        return best?.0
    }
}
