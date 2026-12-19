//
//  LuxStoreSettingsHome.swift
//  LiveContainerSwiftUI
//
//  LuxStore: pantalla de Ajustes propia. Arriba, el estado de la firma; debajo, baldosas de cristal
//  para cada parte (cuenta, renovación, certificados, otro iPhone…) y, al final, «Todos los ajustes»
//  con la lista completa de siempre, para no perder nada.
//

import SwiftUI

struct LuxStoreSettingsHome<AllSettings: View>: View {
    let showsEngine: Bool
    let showsStorage: Bool
    @ViewBuilder let allSettings: () -> AllSettings

    @StateObject private var status = LuxStoreStatus()
    @ObservedObject private var engine = LuxStoreEngineService.shared
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if showsEngine {
                    hero
                    LuxSectionTitle(title: "Firma", subtitle: "Todo lo que mantiene tus apps funcionando")
                    LazyVGrid(columns: columns, spacing: 14) {
                        tile(icon: "person.crop.circle.fill", title: "Cuenta de Apple",
                             subtitle: engine.account.signedIn ? engine.account.appleID : "Iniciar sesión") { LuxStoreAccountView() }
                        tile(icon: "arrow.triangle.2.circlepath", title: "Renovación y VPN",
                             subtitle: status.headline) { LuxStoreView() }
                        tile(icon: "checkmark.seal.fill", title: "Certificados",
                             subtitle: "Ver, usar, exportar, revocar") { LuxStoreCertificatesView() }
                        tile(icon: "iphone.gen3.radiowaves.left.and.right", title: "Otro iPhone",
                             subtitle: "Side by Side por la Wi-Fi") { LuxStoreSideBySideView() }
                        tile(icon: "server.rack", title: "Inicio de sesión",
                             subtitle: "Servidor y reparar", accent: Color(red: 0.45, green: 0.55, blue: 0.75)) { LuxStoreAnisetteView() }
                        Button {
                            LCUtils.openSideStore()
                        } label: {
                            LuxGlassTile(icon: "gearshape.2.fill", title: "Motor avanzado",
                                         subtitle: "Ajustes internos del motor de firma",
                                         accent: Color(red: 0.45, green: 0.55, blue: 0.75))
                        }
                        .buttonStyle(.plain)
                    }
                }
                LuxSectionTitle(title: "LuxStore", subtitle: "Tu espacio y tus datos")
                LazyVGrid(columns: columns, spacing: 14) {
                    if showsStorage {
                        tile(icon: "internaldrive.fill", title: "Almacenamiento",
                             subtitle: "Qué ocupa cada app", accent: Color(red: 0.30, green: 0.75, blue: 0.95)) { LCStorageManagementView() }
                    }
                    tile(icon: "tray.full.fill", title: "Datos",
                         subtitle: "Copias, carpetas y limpieza", accent: Color(red: 0.30, green: 0.75, blue: 0.95)) { LCDataManagementView() }
                    tile(icon: "slider.horizontal.below.square.filled.and.square", title: "Todos los ajustes",
                         subtitle: "JIT, firma, multitarea y más", accent: Color(red: 0.70, green: 0.74, blue: 0.82)) {
                        allSettings()
                    }
                    tile(icon: "info.circle.fill", title: "Acerca de",
                         subtitle: "Créditos y licencias", accent: Color(red: 0.70, green: 0.74, blue: 0.82)) { LuxStoreAboutView() }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .luxBackdrop()
        .navigationTitle("lc.tabView.settings".loc)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { LuxStoreWordmark() }
        }
        .onAppear {
            status.refresh()
            if showsEngine && engine.isAvailable && !engine.isBusy { engine.refreshStatus() }
        }
    }

    private func tile<Destination: View>(icon: String, title: String, subtitle: String,
                                         accent: Color = LuxStoreTheme.blue,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            LuxGlassTile(icon: icon, title: title, subtitle: subtitle, accent: accent)
        }
        .buttonStyle(.plain)
    }

    private var hero: some View {
        let accent = LuxStoreTheme.color(for: status.signatureState)
        return HStack(spacing: 18) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: status.ringFraction)
                    .stroke(AngularGradient(colors: [accent.opacity(0.4), accent, .white.opacity(0.9)], center: .center),
                            style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: accent.opacity(0.7), radius: 10)
                VStack(spacing: 0) {
                    Text(status.remainingText)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(status.remainingUnit)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
            }
            .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 6) {
                Text(status.headline)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(engine.account.signedIn ? engine.account.appleID : "Sin sesión")
                    .font(.system(size: 13))
                    .foregroundColor(LuxStoreTheme.silverDim)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .luxGlassCard(cornerRadius: 30, tint: accent)
    }
}
