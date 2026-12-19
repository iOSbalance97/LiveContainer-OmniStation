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
                HStack {
                    sectionTitle("Apps del iPhone", count: data.activeApps.count)
                    if engine.isAvailable {
                        Button {
                            showImporter = true
                        } label: {
                            Label("Instalar IPA", systemImage: "plus.circle.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(LuxStoreTheme.blue)
                        }
                        .disabled(engine.isBusy)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(Array(data.activeApps.enumerated()), id: \.element.id) { index, app in
                        if index > 0 { rowDivider }
                        appRow(app, inactive: false)
                    }
                    if !data.inactiveApps.isEmpty {
                        if !data.activeApps.isEmpty { rowDivider }
                        inactiveToggle
                        if showInactive {
                            ForEach(data.inactiveApps) { app in
                                rowDivider
                                appRow(app, inactive: true)
                            }
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                if let lastUpdated = data.lastUpdated {
                    Text("Actualizado \(LuxStoreAppsHeader.relative(lastUpdated))")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 4)
                }
            }
            sectionTitle("Apps dentro de LuxStore", count: nil)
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

    private var statusCard: some View {
        let accent = LuxStoreTheme.color(for: status.signatureState)
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            showDetail = true
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(LuxStoreTheme.silver.opacity(0.12), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: status.ringFraction)
                        .stroke(accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text(status.remainingText)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                        Text(status.remainingUnit)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(LuxStoreTheme.silverDim)
                    }
                }
                .frame(width: 62, height: 62)

                VStack(alignment: .leading, spacing: 4) {
                    Text("LuxStore")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(LuxStoreTheme.silverGradient)
                    Text(status.headline)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LuxStoreTheme.black)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(accent.opacity(0.35), lineWidth: 1)
            )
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
            withAnimation(.easeInOut(duration: 0.25)) {
                showInactive.toggle()
            }
        } label: {
            HStack {
                Image(systemName: "moon.zzz.fill")
                    .foregroundColor(.secondary)
                    .frame(width: 42)
                Text("Inactivas")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                Text("\(data.inactiveApps.count)")
                    .font(.system(size: 15))
                    .foregroundColor(.secondary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
                    .rotationEffect(.degrees(showInactive ? 180 : 0))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
        .contextMenu {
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
    }

    @ViewBuilder
    private func appIcon(_ app: LuxStoreSideStoreApp) -> some View {
        if let image = data.icon(for: app) {
            Image(uiImage: image)
                .resizable()
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(.tertiarySystemFill))
                .frame(width: 42, height: 42)
                .overlay(
                    Text(String(data.displayName(for: app).prefix(1)))
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.secondary)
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
