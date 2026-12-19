//
//  LuxStoreAnisetteView.swift
//  LiveContainerSwiftUI
//
//  LuxStore: servidor de inicio de sesión (anisette) elegido, rotación, actualizar la lista y
//  reparar el inicio de sesión. Necesita pruebas en el iPhone.
//

import SwiftUI

struct LuxStoreAnisetteView: View {
    @ObservedObject private var engine = LuxStoreEngineService.shared
    @State private var servers: [(name: String, address: String)] = []
    @State private var selected = ""
    @State private var rotation = false
    @State private var loaded = false
    @State private var confirmRepair = false

    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    LuxStoreActivityBanner()
                    Text("Apple pide estos datos al iniciar sesión y al renovar. Lo más fiable es usar siempre el mismo servidor, sin rotación.")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.silverDim)
                        .fixedSize(horizontal: false, vertical: true)
                    serversCard
                    rotationCard
                    actionsCard
                }
                .padding(20)
            }
        }
        .navigationTitle("Servidor de inicio de sesión")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { request(["action": "anisette"], busy: "Leyendo servidores…") }
        .alert("¿Reparar el inicio de sesión?", isPresented: $confirmRepair) {
            Button("Reparar", role: .destructive) { engine.repairSignIn() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Fija «SideStore (New)», guarda su configuración y crea un adi.pb nuevo. Se cierra la sesión de Apple (habrá que volver a entrar), pero se conserva el certificado: tus apps no se ven afectadas.")
        }
    }

    private func request(_ body: [String: Any], busy: String) {
        guard engine.isAvailable else { return }
        engine.send(body, busy: busy) { response in
            if let list = response["servers"] as? [[String: Any]] {
                servers = list.map { ($0["name"] as? String ?? "", $0["address"] as? String ?? "") }
            }
            selected = response["selected"] as? String ?? selected
            rotation = response["rotation"] as? Bool ?? rotation
            loaded = true
        }
    }

    private var serversCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Servidores")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(LuxStoreTheme.silverGradient)
                .padding(.bottom, 6)
            if servers.isEmpty {
                Text(loaded ? "No hay servidores. Pulsa «Actualizar la lista»." : "Cargando…")
                    .font(.system(size: 14))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            ForEach(servers, id: \.address) { server in
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    request(["action": "setAnisette", "server": server.address], busy: "Cambiando de servidor…")
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: selected == server.address ? "largecircle.fill.circle" : "circle")
                            .foregroundColor(selected == server.address ? LuxStoreTheme.blue : LuxStoreTheme.silverDim)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(server.name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                            Text(server.address)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(LuxStoreTheme.silverDim)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 7)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(engine.isBusy)
            }
        }
        .luxCard(padding: 16)
    }

    private var rotationCard: some View {
        Toggle(isOn: Binding(get: { rotation }, set: { value in
            rotation = value
            request(["action": "setAnisette", "rotation": value], busy: "Guardando…")
        })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Rotar si falla")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                Text("Prueba otros servidores si el elegido no responde. Apple puede ver cada uno como un Mac distinto.")
                    .font(.system(size: 12))
                    .foregroundColor(LuxStoreTheme.silverDim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(LuxStoreTheme.blue)
        .luxCard(padding: 16)
    }

    private var actionsCard: some View {
        VStack(spacing: 10) {
            actionButton("Actualizar la lista", "arrow.triangle.2.circlepath") {
                request(["action": "syncAnisette"], busy: "Descargando la lista…")
            }
            actionButton("Reparar inicio de sesión", "wrench.and.screwdriver") {
                confirmRepair = true
            }
        }
    }

    private func actionButton(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.cardBorder, lineWidth: 1))
        }
        .disabled(engine.isBusy || !engine.isAvailable)
    }
}
