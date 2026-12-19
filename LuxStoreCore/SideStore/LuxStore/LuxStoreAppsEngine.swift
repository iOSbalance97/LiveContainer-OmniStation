//
//  LuxStoreAppsEngine.swift
//  SideStore (LuxStore)
//
//  Apps y fuentes de SideStore manejadas desde LuxStore, sin abrir la interfaz de SideStore:
//  listar, renovar una app, activar/desactivar, borrar, instalar un IPA y añadir/quitar fuentes.
//  El IPA llega por la carpeta compartida del grupo (LuxStoreInbox), donde lo deja LuxStore.
//  El progreso se envía a LuxStore como preguntas de tipo «progress» (no esperan respuesta útil).
//  Necesita pruebas en el iPhone.
//

import Foundation
import CoreData

enum LuxStoreAppsEngine {
    static let inboxFolder = "LuxStoreInbox"

    // MARK: - Apps

    static func listApps() async -> [String: Any] {
        let context = DatabaseManager.shared.viewContext
        let apps: [[String: Any]] = await context.performAsync {
            let request = InstalledApp.fetchRequest()
            request.returnsObjectsAsFaults = false
            let fetched = (try? context.fetch(request)) ?? []
            return fetched
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map { app in
                    [
                        "name": app.name,
                        "bundleID": app.bundleIdentifier,
                        "version": app.version,
                        "isActive": app.isActive,
                        "isSideStore": app.bundleIdentifier == StoreApp.altstoreAppID,
                        "expiration": app.expirationDate.timeIntervalSince1970,
                        "refreshed": app.refreshedDate.timeIntervalSince1970
                    ] as [String: Any]
                }
        }
        return ["ok": true, "apps": apps]
    }

    private static func installedApp(_ bundleID: String) async -> InstalledApp? {
        let context = DatabaseManager.shared.viewContext
        return await context.performAsync {
            let request = InstalledApp.fetchRequest()
            request.predicate = NSPredicate(format: "%K == %@", #keyPath(InstalledApp.bundleIdentifier), bundleID)
            request.fetchLimit = 1
            return (try? context.fetch(request))?.first
        }
    }

    private static func finished(_ error: Error?) async -> [String: Any] {
        await publish()
        var response = await listApps()
        if let error {
            response["ok"] = false
            response["error"] = error.localizedDescription
        }
        return response
    }

    /// Actualiza widget_data.json y luxstore_sources.json para que LiveContainer vea los cambios.
    static func publish() async {
        await WidgetDataManager.publishCurrentInstalledApps(in: DatabaseManager.shared.viewContext)
    }

    static func refreshApp(_ bundleID: String, prompt: @escaping LuxStorePrompt) async -> [String: Any] {
        guard let app = await installedApp(bundleID) else { return ["ok": false, "error": "No se encuentra la app."] }
        let error: Error? = await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                let group = AppManager.shared.refresh([app], presentingViewController: nil)
                watch(group.progress, title: "Renovando \(app.name)", prompt: prompt)
                group.completionHandler = { results in
                    if case .failure(let error)? = results[bundleID] {
                        continuation.resume(returning: error)
                    } else {
                        continuation.resume(returning: group.error)
                    }
                }
            }
        }
        return await finished(error)
    }

    static func setActive(_ bundleID: String, active: Bool) async -> [String: Any] {
        guard let app = await installedApp(bundleID) else { return ["ok": false, "error": "No se encuentra la app."] }
        let error: Error? = await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                let done: (Result<InstalledApp, Error>) -> Void = { result in
                    if case .failure(let error) = result { continuation.resume(returning: error) }
                    else { continuation.resume(returning: nil) }
                }
                if active {
                    AppManager.shared.activate(app, presentingViewController: nil, completionHandler: done)
                } else {
                    AppManager.shared.deactivate(app, presentingViewController: nil, completionHandler: done)
                }
            }
        }
        return await finished(error)
    }

    static func deleteApp(_ bundleID: String) async -> [String: Any] {
        guard bundleID != StoreApp.altstoreAppID else {
            return ["ok": false, "error": "El motor de LuxStore no se puede borrar."]
        }
        guard let app = await installedApp(bundleID) else { return ["ok": false, "error": "No se encuentra la app."] }
        let error: Error? = await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                AppManager.shared.deleteApp(app, presentingViewController: nil) { result in
                    if case .failure(let error) = result { continuation.resume(returning: error) }
                    else { continuation.resume(returning: nil) }
                }
            }
        }
        return await finished(error)
    }

    /// Instala (firmando) el IPA que LuxStore dejó en la carpeta compartida. Se borra al terminar.
    static func installIPA(named fileName: String, prompt: @escaping LuxStorePrompt) async -> [String: Any] {
        guard let shared = FileManager.default.altstoreSharedDirectory else {
            return ["ok": false, "error": "No se encuentra la carpeta compartida."]
        }
        let safeName = (fileName as NSString).lastPathComponent
        let source = shared.appendingPathComponent(inboxFolder).appendingPathComponent(safeName)
        guard FileManager.default.fileExists(atPath: source.path) else {
            return ["ok": false, "error": "No se encuentra el archivo \(safeName)."]
        }
        // Copia propia: la operación de instalar puede tardar y el archivo de la carpeta compartida se borra.
        let work = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-" + safeName)
        do {
            try FileManager.default.copyItem(at: source, to: work)
        } catch {
            return ["ok": false, "error": error.localizedDescription]
        }
        try? FileManager.default.removeItem(at: source)
        defer { try? FileManager.default.removeItem(at: work) }

        let error: Error? = await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                let group = AppManager.shared.install(.url(work), presentingViewController: nil) { result in
                    if case .failure(let error) = result { continuation.resume(returning: error) }
                    else { continuation.resume(returning: nil) }
                }
                watch(group.progress, title: "Instalando \(safeName)", prompt: prompt)
            }
        }
        return await finished(error)
    }

    /// Envía el progreso a LuxStore cada medio segundo hasta que termina.
    private static func watch(_ progress: Progress, title: String, prompt: @escaping LuxStorePrompt) {
        Task {
            var last = -1
            while !progress.isFinished && !progress.isCancelled {
                let percent = Int(progress.fractionCompleted * 100)
                if percent != last {
                    last = percent
                    let message = LuxStoreJSON.encode(["kind": "progress", "title": title, "fraction": progress.fractionCompleted])
                    prompt(message) { _ in }
                }
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            prompt(LuxStoreJSON.encode(["kind": "progress", "title": title, "fraction": 1.0, "done": true])) { _ in }
        }
    }

    // MARK: - Fuentes

    static func listSources() async -> [String: Any] {
        let context = DatabaseManager.shared.viewContext
        let sources: [[String: Any]] = await context.performAsync {
            let request = Source.fetchRequest() as NSFetchRequest<Source>
            request.returnsObjectsAsFaults = false
            let fetched = (try? context.fetch(request)) ?? []
            return fetched
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                .map { source in
                    [
                        "name": source.name,
                        "identifier": source.identifier,
                        "url": source.sourceURL.absoluteString,
                        "appCount": source._apps.count,
                        "isDefault": source.identifier == Source.altStoreIdentifier
                    ] as [String: Any]
                }
        }
        return ["ok": true, "sources": sources]
    }

    static func addSource(_ urlString: String) async -> [String: Any] {
        var text = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.lowercased().hasPrefix("http") { text = "https://" + text }
        guard let url = URL(string: text) else { return ["ok": false, "error": "La dirección no es válida."] }
        do {
            let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
            let source = try await AppManager.shared.fetchSource(sourceURL: url, managedObjectContext: context)
            if try await source.isAdded() {
                var response = await listSources()
                response["ok"] = false
                response["error"] = "Esa fuente ya está añadida."
                return response
            }
            try await context.performAsync { try context.save() }
            await MainActor.run {
                NotificationCenter.default.post(name: AppManager.didAddSourceNotification, object: source)
            }
            await publish()
            return await listSources()
        } catch {
            var response = await listSources()
            response["ok"] = false
            response["error"] = error.localizedDescription
            return response
        }
    }

    static func removeSource(_ identifier: String) async -> [String: Any] {
        guard identifier != Source.altStoreIdentifier else {
            return ["ok": false, "error": "La fuente principal de SideStore no se puede quitar."]
        }
        let context = DatabaseManager.shared.persistentContainer.newBackgroundContext()
        do {
            try await context.performAsync {
                let predicate = NSPredicate(format: "%K == %@", #keyPath(Source.identifier), identifier)
                guard let source = Source.first(satisfying: predicate, in: context) else { return }
                context.delete(source)
                try context.save()
            }
            await MainActor.run {
                NotificationCenter.default.post(name: AppManager.didRemoveSourceNotification, object: nil)
            }
            await publish()
            return await listSources()
        } catch {
            var response = await listSources()
            response["ok"] = false
            response["error"] = error.localizedDescription
            return response
        }
    }
}
