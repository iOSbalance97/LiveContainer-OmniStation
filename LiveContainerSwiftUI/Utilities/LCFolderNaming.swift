//
//  LCFolderNaming.swift
//  LiveContainerSwiftUI
//
//  LuxStore: las carpetas de datos de las apps se llaman como la app
//  (por ejemplo "Dolphin" o "MeloNX-2") en lugar de un UUID de letras y números.
//

import Foundation

enum LCFolderNaming {
    /// Nombre de carpeta legible y único a partir del nombre de la app.
    /// Solo usa letras y números ASCII y guiones, para que sea seguro en rutas y enlaces livecontainer://.
    static func folderName(forAppName appName: String?, isShared: Bool) -> String {
        let cleaned = sanitize(appName ?? "")
        let base = cleaned.isEmpty ? "App" : cleaned
        let fm = FileManager.default
        var candidate = base
        var counter = 2
        while isTaken(candidate, fileManager: fm) {
            candidate = "\(base)-\(counter)"
            counter += 1
            if counter > 999 {
                return NSUUID().uuidString
            }
        }
        return candidate
    }

    private static func isTaken(_ name: String, fileManager fm: FileManager) -> Bool {
        if name == BuiltInOmniStationAppInfo.containerFolderName {
            return true
        }
        if fm.fileExists(atPath: LCPath.dataPath.appendingPathComponent(name).path) {
            return true
        }
        if fm.fileExists(atPath: LCPath.lcGroupDataPath.appendingPathComponent(name).path) {
            return true
        }
        return DataManager.shared.model.appDataFolderNames.contains(name)
    }

    /// "Pokémon Go!" -> "Pokemon-Go"
    static func sanitize(_ name: String) -> String {
        let folded = name.folding(options: [.diacriticInsensitive], locale: Locale(identifier: "es_ES"))
        var result = ""
        var lastWasDash = false
        for scalar in folded.unicodeScalars {
            if scalar.isASCII && CharacterSet.alphanumerics.contains(scalar) {
                result.unicodeScalars.append(scalar)
                lastWasDash = false
            } else if !lastWasDash && !result.isEmpty {
                result.append("-")
                lastWasDash = true
            }
        }
        if result.count > 40 {
            result = String(result.prefix(40))
        }
        while result.hasSuffix("-") {
            result.removeLast()
        }
        return result
    }
}
