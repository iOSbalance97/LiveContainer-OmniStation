//
//  LuxStoreSourcesExporter.swift
//  SideStore (LuxStore)
//
//  LuxStore: guarda las fuentes de SideStore en luxstore_sources.json, junto a widget_data.json
//  (carpeta compartida del grupo de apps), para que la pestaña Fuentes de LiveContainer las muestre.
//

import Foundation
import CoreData

enum LuxStoreSourcesExporter {
    struct ExportedSource: Codable {
        var name: String
        var identifier: String
        var sourceURL: String
        var subtitle: String?
        var appCount: Int
    }

    struct Snapshot: Codable {
        var sources: [ExportedSource]
        var lastUpdated: Date
    }

    static let fileName = "luxstore_sources.json"

    static func export(in context: NSManagedObjectContext) async {
        let sources: [ExportedSource] = await context.performAsync {
            let request = Source.fetchRequest() as NSFetchRequest<Source>
            request.returnsObjectsAsFaults = false
            let fetched = (try? context.fetch(request)) ?? []
            return fetched
                .map { source in
                    ExportedSource(name: source.name,
                                   identifier: source.identifier,
                                   sourceURL: source.sourceURL.absoluteString,
                                   subtitle: source.subtitle,
                                   appCount: source._apps.count)
                }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }

        guard let directory = FileManager.default.altstoreSharedDirectory else {
            print("[LuxStore] No shared directory, sources not exported")
            return
        }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted
            let data = try encoder.encode(Snapshot(sources: sources, lastUpdated: Date()))
            try data.write(to: directory.appendingPathComponent(fileName), options: .atomic)
        } catch {
            print("[LuxStore] Failed to export sources: \(error)")
        }
    }
}
