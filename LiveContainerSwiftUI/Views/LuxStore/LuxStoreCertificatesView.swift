//
//  LuxStoreCertificatesView.swift
//  LiveContainerSwiftUI
//
//  LuxStore: certificados y App IDs, al estilo de iloader. Lo guardado en el iPhone se ve y se
//  maneja aunque no haya sesión; lo de Apple (revocar, App IDs) pide la sesión iniciada.
//  Necesita pruebas en el iPhone.
//

import SwiftUI
import UniformTypeIdentifiers

private struct LuxCertificate: Identifiable {
    var serial: String
    var name: String
    var hasPrivateKey: Bool
    var isActive: Bool
    var onApple: Bool
    var isLocal: Bool
    var id: String { serial }

    init(_ d: [String: Any]) {
        serial = d["serial"] as? String ?? ""
        name = d["name"] as? String ?? "Certificado"
        hasPrivateKey = d["hasPrivateKey"] as? Bool ?? false
        isActive = d["isActive"] as? Bool ?? false
        onApple = d["onApple"] as? Bool ?? false
        isLocal = d["isLocal"] as? Bool ?? false
    }
}

private struct LuxAppID: Identifiable {
    var identifier: String
    var name: String
    var bundleID: String
    var expiration: Date?
    var id: String { identifier }

    init(_ d: [String: Any]) {
        identifier = d["identifier"] as? String ?? ""
        name = d["name"] as? String ?? ""
        bundleID = d["bundleID"] as? String ?? ""
        if let t = d["expiration"] as? Double { expiration = Date(timeIntervalSince1970: t) }
    }
}

struct LuxStoreCertificatesView: View {
    @ObservedObject private var engine = LuxStoreEngineService.shared
    @State private var certificates: [LuxCertificate] = []
    @State private var appIDs: [LuxAppID] = []
    @State private var signedIn = false
    @State private var checkedApple = false
    @State private var appleError: String? = nil
    @State private var loaded = false

    @State private var toRevoke: LuxCertificate? = nil
    @State private var toDelete: LuxCertificate? = nil
    @State private var toDeleteAppID: LuxAppID? = nil
    @State private var exportFor: LuxCertificate? = nil
    @State private var showImporter = false
    @State private var importFile: String? = nil
    @State private var password = ""
    @State private var makeActive = true

    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    LuxStoreActivityBanner()
                    if loaded && !signedIn {
                        note("Sin sesión: se ven los certificados guardados en este iPhone. Para ver los de Apple, revocar o ver los App IDs, inicia sesión.")
                    } else if let appleError {
                        note("No se pudo consultar Apple: \(appleError)")
                    }
                    certificatesCard
                    importButton
                    if signedIn {
                        appIDsCard
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Certificados")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: reload)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result, let name = engine.stageForEngine(url) {
                password = ""
                makeActive = true
                importFile = name
            }
        }
        .sheet(item: Binding(get: { exportFor }, set: { exportFor = $0 })) { cert in
            passwordSheet(title: "Exportar .p12",
                          text: "Ponle una contraseña para protegerlo (recomendado). Con él se puede firmar en tu nombre: guárdalo en un sitio seguro.",
                          action: "Exportar") {
                let pass = password
                exportFor = nil
                engine.send(["action": "exportCertificate", "serial": cert.serial, "password": pass], busy: "Exportando…") { response in
                    if let file = response["file"] as? String { engine.shareFromEngine(file) }
                }
            } cancel: { exportFor = nil }
        }
        .sheet(isPresented: Binding(get: { importFile != nil }, set: { if !$0 { importFile = nil } })) {
            passwordSheet(title: "Importar .p12",
                          text: "Escribe la contraseña del archivo (déjala vacía si no tiene).",
                          action: "Importar", showMakeActive: true) {
                let file = importFile ?? ""
                let pass = password
                let active = makeActive
                importFile = nil
                engine.send(["action": "importCertificate", "file": file, "password": pass, "makeActive": active], busy: "Importando…") { apply($0) }
            } cancel: { importFile = nil }
        }
        .alert("¿Revocar «\(toRevoke?.name ?? "")» en Apple?", isPresented: Binding(get: { toRevoke != nil }, set: { if !$0 { toRevoke = nil } })) {
            Button("Revocar", role: .destructive) {
                if let cert = toRevoke {
                    engine.send(["action": "revokeCertificate", "serial": cert.serial, "keepLocal": true], busy: "Revocando…") { apply($0) }
                }
                toRevoke = nil
            }
            Button("Cancelar", role: .cancel) { toRevoke = nil }
        } message: {
            Text("En una cuenta gratuita, las apps firmadas con este certificado dejarán de abrir hasta que las vuelvas a firmar. La copia de este iPhone se conserva.")
        }
        .alert("¿Borrar la copia de «\(toDelete?.name ?? "")»?", isPresented: Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } })) {
            Button("Borrar", role: .destructive) {
                if let cert = toDelete {
                    engine.send(["action": "deleteCertificate", "serial": cert.serial], busy: "Borrando…") { apply($0) }
                }
                toDelete = nil
            }
            Button("Cancelar", role: .cancel) { toDelete = nil }
        } message: {
            Text("Solo se borra de este iPhone (con su clave privada). En Apple sigue igual. Si no tienes otra copia, no podrás volver a usarlo.")
        }
        .alert("¿Borrar el App ID «\(toDeleteAppID?.name ?? "")»?", isPresented: Binding(get: { toDeleteAppID != nil }, set: { if !$0 { toDeleteAppID = nil } })) {
            Button("Borrar", role: .destructive) {
                if let id = toDeleteAppID {
                    engine.send(["action": "deleteAppID", "identifier": id.identifier], busy: "Borrando App ID…") { applyAppIDs($0) }
                }
                toDeleteAppID = nil
            }
            Button("Cancelar", role: .cancel) { toDeleteAppID = nil }
        } message: {
            Text("En cuentas gratuitas Apple no devuelve el hueco hasta que caduca (7 días), pero deja de usarse.")
        }
    }

    // MARK: - Datos

    private func reload() {
        guard engine.isAvailable else { return }
        engine.send(["action": "certificates"], busy: "Leyendo certificados…") { response in
            apply(response)
            if signedIn {
                engine.send(["action": "appIDs"], busy: "Leyendo App IDs…") { applyAppIDs($0) }
            }
        }
    }

    private func apply(_ response: [String: Any]) {
        guard let list = response["certificates"] as? [[String: Any]] else { return }
        certificates = list.map(LuxCertificate.init).sorted { ($0.isActive ? 0 : 1, $0.name) < ($1.isActive ? 0 : 1, $1.name) }
        signedIn = response["signedIn"] as? Bool ?? false
        checkedApple = response["checkedApple"] as? Bool ?? false
        appleError = response["appleError"] as? String
        loaded = true
    }

    private func applyAppIDs(_ response: [String: Any]) {
        guard let list = response["appIDs"] as? [[String: Any]] else { return }
        appIDs = list.map(LuxAppID.init)
    }

    // MARK: - Vistas

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(LuxStoreTheme.silverDim)
            .fixedSize(horizontal: false, vertical: true)
            .luxCard(padding: 14)
    }

    private func title(_ text: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LuxStoreTheme.silverGradient)
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundColor(LuxStoreTheme.silverDim)
        }
    }

    private var certificatesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            title("Certificados", "Mantén pulsado uno para ver qué puedes hacer")
            if certificates.isEmpty {
                Text(loaded ? "No hay certificados." : "Cargando…")
                    .font(.system(size: 14))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            ForEach(certificates) { cert in
                certificateRow(cert)
            }
        }
        .luxCard(padding: 16)
    }

    private func badge(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.15)))
    }

    private func certificateRow(_ cert: LuxCertificate) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: cert.isActive ? "checkmark.seal.fill" : "seal")
                    .foregroundColor(cert.isActive ? LuxStoreTheme.blue : LuxStoreTheme.silverDim)
                Text(cert.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                if cert.isActive { badge("EN USO", LuxStoreTheme.blue) }
                if checkedApple {
                    cert.onApple ? badge("EN APPLE", LuxStoreTheme.silver) : badge("REVOCADO EN APPLE", LuxStoreTheme.red)
                }
                cert.hasPrivateKey ? badge("CON CLAVE", LuxStoreTheme.silver) : badge("SIN CLAVE", LuxStoreTheme.silverDim)
            }
            Text("Nº de serie: \(cert.serial)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(LuxStoreTheme.silverDim.opacity(0.8))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .contextMenu {
            if cert.hasPrivateKey && !cert.isActive {
                Button {
                    engine.send(["action": "activateCertificate", "serial": cert.serial], busy: "Cambiando de certificado…") { apply($0) }
                } label: {
                    Label("Usar para firmar", systemImage: "checkmark.seal")
                }
            }
            if cert.hasPrivateKey {
                Button {
                    password = ""
                    exportFor = cert
                } label: {
                    Label("Exportar .p12", systemImage: "square.and.arrow.up")
                }
            }
            Button {
                UIPasteboard.general.string = cert.serial
            } label: {
                Label("Copiar nº de serie", systemImage: "doc.on.doc")
            }
            if signedIn && cert.onApple {
                Button(role: .destructive) {
                    toRevoke = cert
                } label: {
                    Label("Revocar en Apple", systemImage: "xmark.seal")
                }
            }
            if cert.isLocal {
                Button(role: .destructive) {
                    toDelete = cert
                } label: {
                    Label("Borrar copia de este iPhone", systemImage: "trash")
                }
            }
        }
    }

    private var importButton: some View {
        Button {
            showImporter = true
        } label: {
            Label("Importar certificado (.p12)", systemImage: "square.and.arrow.down")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.cardBorder, lineWidth: 1))
        }
        .disabled(engine.isBusy || !engine.isAvailable)
    }

    private var appIDsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            title("App IDs", "Cuenta gratuita: máximo 10 nuevos por semana")
            if appIDs.isEmpty {
                Text("No hay App IDs.")
                    .font(.system(size: 14))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            ForEach(appIDs) { id in
                VStack(alignment: .leading, spacing: 3) {
                    Text(id.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    if let expiration = id.expiration {
                        Text("Caduca: \(expiration.formatted(date: .abbreviated, time: .shortened))")
                            .font(.system(size: 12))
                            .foregroundColor(LuxStoreTheme.silverDim)
                    }
                    Text(id.bundleID)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(LuxStoreTheme.silverDim.opacity(0.8))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = id.bundleID
                    } label: {
                        Label("Copiar identificador", systemImage: "doc.on.doc")
                    }
                    Button(role: .destructive) {
                        toDeleteAppID = id
                    } label: {
                        Label("Borrar App ID", systemImage: "trash")
                    }
                }
            }
        }
        .luxCard(padding: 16)
    }

    private func passwordSheet(title: String, text: String, action: String, showMakeActive: Bool = false,
                               confirm: @escaping () -> Void, cancel: @escaping () -> Void) -> some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 14) {
                Text(text)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                SecureField("Contraseña", text: $password)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                if showMakeActive {
                    Toggle("Usarlo para firmar", isOn: $makeActive)
                }
                Spacer()
            }
            .padding()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar", action: cancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action, action: confirm)
                }
            }
        }
    }
}
