//
//  LuxStoreAppsHeader.swift
//  LiveContainerSwiftUI
//
//  LuxStore: parte de arriba de la pestaña Apps unificada.
//  Tarjeta de estado (días de firma) · apps de SideStore · desplegable de inactivas · título de las de LiveContainer.
//

import SwiftUI
import UniformTypeIdentifiers

struct LuxStoreAppsHeader: View {
    @StateObject private var status = LuxStoreStatus()
    @StateObject private var data = LuxStoreSideStoreData()
    @State private var showDetail = false
    @State private var showInactive = false
    @State private var showImporter = false
    @State private var appToDelete: LuxStoreSideStoreApp? = nil
    @ObservedObject private var engine = LuxStoreEngineService.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if LuxStoreStatus.isTestVariant {
                LuxStoreTestVariantBanner()
            }
            statusCard
            if UserDefaults.omniStationExist() {
                LuxStoreOmniStationCard(icon: BuiltInOmniStationAppInfo.shared.iconIsDarkIcon(true))
            }
            LuxStoreActivityBanner()
            if !data.activeApps.isEmpty || !data.inactiveApps.isEmpty {
                HStack(alignment: .center) {
                    LuxSectionTitle(title: "En tu iPhone", subtitle: "\(data.activeApps.count) activas · mantén pulsada para más")
                    if engine.isAvailable {
                        Button {
                            showImporter = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 40, height: 40)
                                .luxGlass(Circle(), tint: LuxStoreTheme.blue, interactive: true)
                        }
                        .disabled(engine.isBusy)
                        .accessibilityLabel("Instalar IPA")
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(data.activeApps) { app in
                            appTile(app, inactive: false)
                        }
                        if showInactive {
                            ForEach(data.inactiveApps) { app in
                                appTile(app, inactive: true)
                            }
                        }
                        if !data.inactiveApps.isEmpty {
                            inactiveToggle
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 2)
                }
                if let lastUpdated = data.lastUpdated {
                    Text("Actualizado \(LuxStoreAppsHeader.relative(lastUpdated))")
                        .font(.system(size: 12))
                        .foregroundColor(LuxStoreTheme.silverDim)
                        .padding(.horizontal, 4)
                }
            }
            LuxSectionTitle(title: "Dentro de LuxStore", subtitle: "Se abren aquí, sin instalarse")
                .padding(.top, 6)
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .onAppear {
            status.refresh()
            data.reload()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                status.refresh()
                data.reload()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .luxStoreDataChanged)) { _ in
            status.refresh()
            data.reload()
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result {
                engine.installIPA(from: url)
            }
        }
        .alert("¿Borrar \(appToDelete.map { data.displayName(for: $0) } ?? "la app")?", isPresented: Binding(
            get: { appToDelete != nil },
            set: { if !$0 { appToDelete = nil } }
        )) {
            Button("Borrar", role: .destructive) {
                if let app = appToDelete { engine.deleteApp(app.bundleIdentifier) }
                appToDelete = nil
            }
            Button("Cancelar", role: .cancel) { appToDelete = nil }
        } message: {
            Text("Se desinstala del iPhone y se borran sus datos.")
        }
        .sheet(isPresented: $showDetail, onDismiss: {
            status.refresh()
        }) {
            NavigationView {
                LuxStoreView()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Cerrar") { showDetail = false }
                        }
                    }
            }
            .navigationViewStyle(.stack)
        }
    }

    // MARK: - Tarjeta de estado

    /// Tarjeta principal de Inicio: anillo de días grande en cristal tintado según el estado.
    private var statusCard: some View {
        let accent = LuxStoreTheme.color(for: status.signatureState)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showDetail = true
        } label: {
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 9)
                    Circle()
                        .trim(from: 0, to: status.ringFraction)
                        .stroke(AngularGradient(colors: [accent.opacity(0.35), accent, .white.opacity(0.95)], center: .center),
                                style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .shadow(color: accent.opacity(0.75), radius: 12)
                    VStack(spacing: 0) {
                        Text(status.remainingText)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(status.remainingUnit)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(LuxStoreTheme.silverDim)
                    }
                }
                .frame(width: 104, height: 104)

                VStack(alignment: .leading, spacing: 8) {
                    Text(status.headline)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Circle().fill(accent).frame(width: 7, height: 7)
                            .shadow(color: accent, radius: 4)
                        Text("Ver estado y renovar")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(LuxStoreTheme.silver)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(20)
            .luxGlassCard(cornerRadius: 32, tint: accent, interactive: true)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Apps de SideStore

    private func sectionTitle(_ title: String, count: Int?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.title2).bold())
            if let count {
                Text("\(count)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color(.separator))
            .frame(height: 0.5)
            .padding(.leading, 70)
    }

    private var inactiveToggle: some View {
        Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                showInactive.toggle()
            }
        } label: {
            VStack(spacing: 10) {
                Image(systemName: showInactive ? "chevron.left.circle.fill" : "moon.zzz.fill")
                    .font(.system(size: 26))
                    .foregroundColor(LuxStoreTheme.silver)
                    .frame(width: 58, height: 58)
                Text(showInactive ? "Ocultar" : "Inactivas")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                Text("\(data.inactiveApps.count)")
                    .font(.system(size: 11))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            .frame(width: 104, height: 150)
            .luxGlassCard(cornerRadius: 26, interactive: true)
        }
        .buttonStyle(.plain)
    }

    /// Baldosa de cristal de una app instalada en el iPhone: icono grande, nombre y días.
    private func appTile(_ app: LuxStoreSideStoreApp, inactive: Bool) -> some View {
        let color = inactive ? LuxStoreTheme.silverDim : LuxStoreAppsHeader.expiryColor(app)
        return VStack(spacing: 8) {
            appIcon(app, size: 58)
                .opacity(inactive ? 0.45 : 1)
                .shadow(color: color.opacity(inactive ? 0 : 0.45), radius: 10)
            Text(data.displayName(for: app))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
            Text(inactive ? "Inactiva" : LuxStoreAppsHeader.shortExpiry(app))
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(color.opacity(0.15)))
        }
        .frame(width: 104, height: 150)
        .luxGlassCard(cornerRadius: 26, interactive: true)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .contextMenu { appMenu(app, inactive: inactive) }
    }

    static func shortExpiry(_ app: LuxStoreSideStoreApp) -> String {
        let seconds = app.secondsLeft
        if seconds <= 0 { return "Caducada" }
        if seconds >= 86400 { return "\(Int((seconds / 86400).rounded(.up))) d" }
        return "\(max(1, Int(seconds / 3600))) h"
    }

    private func appRow(_ app: LuxStoreSideStoreApp, inactive: Bool) -> some View {
        Button {
            // Abre la app instalada (si está activa); las acciones están en la pulsación larga.
            if !inactive, let url = URL(string: "\(app.bundleIdentifier)://"), UIApplication.shared.canOpenURL(url) {
                UIApplication.shared.open(url)
            }
        } label: {
            HStack(spacing: 14) {
                appIcon(app)
                    .opacity(inactive ? 0.45 : 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(data.displayName(for: app))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(inactive ? "Inactiva: no ocupa hueco de firma" : LuxStoreAppsHeader.expiryText(app))
                        .font(.system(size: 13))
                        .foregroundColor(inactive ? .secondary : LuxStoreAppsHeader.expiryColor(app))
                    Text(app.bundleIdentifier)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.8))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { appMenu(app, inactive: inactive) }
    }

    @ViewBuilder
    private func appMenu(_ app: LuxStoreSideStoreApp, inactive: Bool) -> some View {
            if engine.isAvailable {
                let isEngine = app.bundleIdentifier == LuxStoreSideStoreData.selfBundleId
                if !inactive {
                    Button {
                        engine.refreshApp(app.bundleIdentifier)
                    } label: {
                        Label("Renovar ahora", systemImage: "arrow.clockwise")
                    }
                }
                if !isEngine {
                    Button {
                        engine.setActive(app.bundleIdentifier, active: inactive)
                    } label: {
                        if inactive {
                            Label("Activar (ocupa un hueco de firma)", systemImage: "bolt.fill")
                        } else {
                            Label("Desactivar (libera un hueco)", systemImage: "moon.zzz")
                        }
                    }
                    Button(role: .destructive) {
                        appToDelete = app
                    } label: {
                        Label("Borrar", systemImage: "trash")
                    }
                }
            }
            Button {
                UIPasteboard.general.string = app.bundleIdentifier
            } label: {
                Label("Copiar identificador (bundle ID)", systemImage: "doc.on.doc")
            }
    }

    @ViewBuilder
    private func appIcon(_ app: LuxStoreSideStoreApp, size: CGFloat = 42) -> some View {
        let radius = size * 0.24
        if let image = data.icon(for: app) {
            Image(uiImage: image)
                .resizable()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .frame(width: size, height: size)
                .overlay(
                    Text(String(data.displayName(for: app).prefix(1)))
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundColor(LuxStoreTheme.silver)
                )
        }
    }

    // MARK: - Textos

    static func expiryText(_ app: LuxStoreSideStoreApp) -> String {
        let seconds = app.secondsLeft
        if seconds <= 0 { return "Caducada" }
        let days = Int((seconds / 86400).rounded(.up))
        if seconds >= 86400 { return days == 1 ? "Caduca en 1 día" : "Caduca en \(days) días" }
        let hours = max(1, Int(seconds / 3600))
        return hours == 1 ? "Caduca en 1 hora" : "Caduca en \(hours) horas"
    }

    static func expiryColor(_ app: LuxStoreSideStoreApp) -> Color {
        let seconds = app.secondsLeft
        if seconds <= 0 { return LuxStoreTheme.red }
        if seconds < 3 * 86400 { return .secondary }
        return LuxStoreTheme.blue
    }

    static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "es_ES")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

/// Aviso fijo de la variante de prueba.
struct LuxStoreTestVariantBanner: View {
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(LuxStoreTheme.red)
            Text(LuxStoreStatus.testVariantWarning)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(LuxStoreTheme.red.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(LuxStoreTheme.red.opacity(0.5), lineWidth: 1)
        )
    }
}
