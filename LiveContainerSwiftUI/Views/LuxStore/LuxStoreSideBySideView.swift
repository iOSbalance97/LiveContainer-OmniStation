//
//  LuxStoreSideBySideView.swift
//  LiveContainerSwiftUI
//
//  LuxStore: Side by Side, instalar LuxStore en otro iPhone desde este (como SideInstaller, que se
//  usa solo como referencia: SideInstaller by FrizzleM). Asistente paso a paso con progreso real.
//  Necesita pruebas en dos iPhone.
//

import SwiftUI
import UniformTypeIdentifiers

struct LuxStoreSideBySideView: View {
    private enum Stage: Int { case intro, source, pair, address, install, done }

    @ObservedObject private var engine = LuxStoreEngineService.shared
    @State private var stage: Stage = .intro
    @State private var useDownload = true
    @State private var customIPAName: String? = nil
    @State private var customIPALabel = ""
    @State private var showImporter = false
    @State private var pairing = false
    @State private var pairingFile = ""
    @State private var deviceName = ""
    @State private var ip = ""
    @State private var installing = false
    @State private var error: String? = nil
    @State private var pairingShareFile: String? = nil

    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    stepper
                    switch stage {
                    case .intro: intro
                    case .source: source
                    case .pair: pair
                    case .address: address
                    case .install: install
                    case .done: done
                    }
                    if let error {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(LuxStoreTheme.red)
                            Text(error)
                                .font(.system(size: 13))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(LuxStoreTheme.red.opacity(0.14)))
                        .contextMenu {
                            Button { UIPasteboard.general.string = error } label: { Label("Copiar error", systemImage: "doc.on.doc") }
                        }
                    }
                }
                .padding(20)
                .animation(.easeInOut(duration: 0.25), value: stage)
            }
        }
        .navigationTitle("Side by Side")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            if pairing { engine.send(["action": "sbsCancel"], busy: "Cancelando…") }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result, let name = engine.stageForEngine(url) {
                customIPAName = name
                customIPALabel = url.lastPathComponent
                useDownload = false
            }
        }
    }

    // MARK: - Pasos

    private var stepper: some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { index in
                Capsule()
                    .fill(index <= max(1, min(stage.rawValue, 5)) ? LuxStoreTheme.blue : LuxStoreTheme.silver.opacity(0.15))
                    .frame(height: 4)
            }
        }
    }

    private func heading(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(LuxStoreTheme.silverGradient)
            Text(text)
                .font(.system(size: 15))
                .foregroundColor(LuxStoreTheme.silver)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func primaryButton(_ title: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.blue))
                .shadow(color: LuxStoreTheme.blue.opacity(0.45), radius: 12, y: 3)
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    private func bullet(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(LuxStoreTheme.blue)
                .frame(width: 24, height: 24)
                .background(Circle().fill(LuxStoreTheme.blue.opacity(0.15)))
            Text(text)
                .font(.system(size: 14))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Instalar en otro iPhone", "Deja LuxStore lista en otro iPhone desde este, sin ordenador.")
            VStack(alignment: .leading, spacing: 12) {
                bullet("1", "Los dos iPhone en la misma Wi-Fi (no de invitados ni compartida desde el otro iPhone).")
                bullet("2", "En el otro iPhone, el Modo desarrollador activado: Ajustes › Privacidad y seguridad › Modo desarrollador.")
                bullet("3", "Mantén el otro iPhone desbloqueado y con la pantalla encendida mientras dura todo.")
                bullet("4", "Se firma con la cuenta de Apple de este LuxStore y el otro iPhone se añade a esa cuenta.")
            }
            .luxCard(padding: 16)
            primaryButton("Empezar", enabled: engine.isAvailable && engine.account.signedIn) {
                error = nil
                stage = .source
            }
            if !engine.account.signedIn {
                Text("Primero inicia sesión en Ajustes de LuxStore › Cuenta de Apple.")
                    .font(.system(size: 13))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
        }
        .onAppear {
            if engine.isAvailable && !engine.isBusy { engine.refreshStatus() }
        }
    }

    private var source: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("¿Qué instalo?", "Lo normal es la última versión publicada de LuxStore.")
            VStack(spacing: 10) {
                choice(selected: useDownload, title: "Última LuxStore", subtitle: "Se descarga de su página de versiones") {
                    useDownload = true
                }
                choice(selected: !useDownload, title: customIPAName == nil ? "Elegir un IPA…" : customIPALabel,
                       subtitle: "Un archivo .ipa que tengas en Archivos") {
                    if customIPAName == nil { showImporter = true } else { useDownload = false }
                }
            }
            primaryButton("Siguiente") { stage = .pair }
        }
    }

    private func choice(selected: Bool, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundColor(selected ? LuxStoreTheme.blue : LuxStoreTheme.silverDim)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 16, weight: .semibold)).foregroundColor(.white).lineLimit(1)
                    Text(subtitle).font(.system(size: 12)).foregroundColor(LuxStoreTheme.silverDim)
                }
                Spacer(minLength: 0)
            }
            .luxCard(padding: 14)
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(selected ? LuxStoreTheme.blue : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }

    private var pair: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Emparejar", "Este iPhone se anuncia como «LuxStore» en la Wi-Fi.")
            VStack(alignment: .leading, spacing: 12) {
                bullet("1", "Pulsa «Emparejar» aquí abajo.")
                bullet("2", "En el otro iPhone: Ajustes › Privacidad y seguridad › Modo desarrollador › «Emparejar con LuxStore».")
                bullet("3", "Escribe allí el código que aparecerá aquí.")
            }
            .luxCard(padding: 16)
            if let pin = engine.sbsPin {
                VStack(spacing: 6) {
                    Text("Código")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(LuxStoreTheme.silverDim)
                    Text(pin)
                        .font(.system(size: 44, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                        .shadow(color: LuxStoreTheme.blue.opacity(0.6), radius: 10)
                }
                .frame(maxWidth: .infinity)
                .luxCard(padding: 20)
            } else if pairing {
                HStack(spacing: 12) {
                    ProgressView().tint(LuxStoreTheme.blue)
                    Text(engine.sbsWaiting ? "Esperando a que el otro iPhone pulse «Emparejar con LuxStore»…" : "Preparando…")
                        .font(.system(size: 14))
                        .foregroundColor(.white)
                }
                .luxCard(padding: 16)
            }
            if pairing {
                Button("Cancelar") {
                    engine.send(["action": "sbsCancel"], busy: "Cancelando…")
                    pairing = false
                }
                .foregroundColor(LuxStoreTheme.silver)
                .frame(maxWidth: .infinity)
            } else {
                primaryButton("Emparejar", action: startPairing)
            }
        }
    }

    private func startPairing() {
        error = nil
        pairing = true
        engine.sbsPin = nil
        engine.sbsWaiting = false
        UIApplication.shared.isIdleTimerDisabled = true
        engine.send(["action": "sbsPair"], busy: "Emparejando…") { response in
            pairing = false
            engine.sbsPin = nil
            if response["ok"] as? Bool == true, let file = response["pairingFile"] as? String {
                pairingFile = file
                deviceName = response["deviceName"] as? String ?? "iPhone"
                stage = .address
            } else {
                error = response["error"] as? String ?? "No se pudo emparejar."
            }
        }
    }

    private var address: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Emparejado con \(deviceName)", "Falta su dirección en la Wi-Fi.")
            VStack(alignment: .leading, spacing: 12) {
                bullet("1", "En el otro iPhone: Ajustes › Wi-Fi › toca la ⓘ junto a la red.")
                bullet("2", "Copia la «Dirección IP» (por ejemplo 192.168.1.34) y escríbela aquí.")
            }
            .luxCard(padding: 16)
            TextField("192.168.1.34", text: $ip)
                .keyboardType(.decimalPad)
                .font(.system(size: 22, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(LuxStoreTheme.card))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(LuxStoreTheme.cardBorder, lineWidth: 1))
            primaryButton("Instalar", enabled: isValidIP(ip)) {
                stage = .install
                startInstall()
            }
        }
    }

    private func isValidIP(_ text: String) -> Bool {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ".")
        return parts.count == 4 && parts.allSatisfy { Int($0).map { (0...255).contains($0) } ?? false }
    }

    private func startInstall() {
        error = nil
        installing = true
        UIApplication.shared.isIdleTimerDisabled = true
        let ipa = useDownload ? "download" : (customIPAName ?? "download")
        engine.send(["action": "sbsInstall", "ip": ip.trimmingCharacters(in: .whitespaces), "pairingFile": pairingFile,
                     "deviceName": deviceName, "ipa": ipa], busy: "Instalando en \(deviceName)…") { response in
            installing = false
            UIApplication.shared.isIdleTimerDisabled = false
            engine.progress = nil
            if response["ok"] as? Bool == true {
                pairingShareFile = response["pairingShareFile"] as? String
                stage = .done
            } else {
                error = response["error"] as? String ?? "No se pudo instalar."
            }
        }
    }

    private var install: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("Instalando en \(deviceName)", "No bloquees ninguno de los dos iPhone ni salgas de esta pantalla.")
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(engine.progressTitle.isEmpty ? (installing ? "Trabajando…" : "Detenido") : engine.progressTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer()
                    if let progress = engine.progress {
                        Text("\(Int(progress * 100)) %")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(LuxStoreTheme.blue)
                    }
                }
                ProgressView(value: engine.progress ?? 0)
                    .tint(LuxStoreTheme.blue)
                    .scaleEffect(x: 1, y: 1.6)
            }
            .luxCard(padding: 18)
            if !installing && error != nil {
                primaryButton("Reintentar", action: startInstall)
                Button("Cambiar la dirección IP") { stage = .address }
                    .foregroundColor(LuxStoreTheme.silver)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: 18) {
            heading("¡LuxStore instalada!", "\(deviceName) ya tiene LuxStore. Para que se abra lista para renovar:")
            VStack(alignment: .leading, spacing: 12) {
                bullet("1", "Pasa el archivo de emparejamiento al otro iPhone (AirDrop) e impórtalo allí en Ajustes de LuxStore › Ajustes avanzados del motor.")
                bullet("2", "Si va a usar tu mismo Apple ID: exporta tu certificado (.p12) en Certificados e impórtalo allí. Así no se crea otro que anule el tuyo.")
                bullet("3", "Si usa su propio Apple ID: que inicie sesión con él en su LuxStore.")
            }
            .luxCard(padding: 16)
            if let file = pairingShareFile {
                primaryButton("Compartir el archivo de emparejamiento") {
                    engine.shareFromEngine(file)
                    pairingShareFile = nil
                }
            }
            Button("Instalar en otro iPhone más") {
                stage = .intro
                ip = ""
                pairingFile = ""
            }
            .foregroundColor(LuxStoreTheme.silver)
            .frame(maxWidth: .infinity)
        }
    }
}
