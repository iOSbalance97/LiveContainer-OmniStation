//
//  LuxStoreView.swift
//  LiveContainerSwiftUI
//
//  LuxStore, fase 1: pantalla principal. Negro, plata y azul (azul = renovación en perfecto estado).
//

import SwiftUI

enum LuxStoreTheme {
    static let black = Color(red: 0.02, green: 0.02, blue: 0.03)
    static let card = Color(red: 0.08, green: 0.08, blue: 0.10)
    static let cardBorder = Color(red: 0.78, green: 0.80, blue: 0.84).opacity(0.18)
    static let silver = Color(red: 0.78, green: 0.80, blue: 0.84)
    static let silverDim = Color(red: 0.55, green: 0.57, blue: 0.61)
    static let blue = Color(red: 0.18, green: 0.48, blue: 1.0)
    static let red = Color(red: 0.95, green: 0.33, blue: 0.33)

    static func color(for state: LuxStoreCheckState) -> Color {
        switch state {
        case .ok: return blue
        case .attention: return silver
        case .problem: return red
        }
    }

    /// Borde de metal cepillado, como el marco del icono.
    static let metalBorder = LinearGradient(
        colors: [Color.white.opacity(0.55), silver.opacity(0.18), Color.white.opacity(0.40), silver.opacity(0.15)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let silverGradient = LinearGradient(
        colors: [Color.white, silver, silverDim],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct LuxStoreView: View {
    @StateObject private var status = LuxStoreStatus()
    @ObservedObject private var engine = LuxStoreEngineService.shared
    @State private var renewMessage: String? = nil
    @Environment(\.scenePhase) private var scenePhase

    // Se usa dentro de una navegación: como detalle de la tarjeta de la pestaña Apps (hoja)
    // y como «Ajustes de LuxStore» en los Ajustes de LiveContainer.
    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    header
                    ring
                    actions
                    accountLink
                    sideBySideLink
                    certificatesLink
                    anisetteLink
                    vpnChooser
                    checksCard
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationTitle("Ajustes de LuxStore")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            status.refresh()
            if engine.isAvailable && !engine.isBusy {
                engine.refreshStatus()
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                status.refresh()
                if engine.isAvailable && !engine.isBusy {
                    engine.refreshStatus()
                }
            }
        }
    }

    // MARK: - Partes

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("LuxStore")
                .font(.system(size: 34, weight: .semibold, design: .default))
                .foregroundStyle(LuxStoreTheme.silverGradient)
            Spacer()
            Button {
                withAnimation(.easeInOut(duration: 0.3)) {
                    status.refresh()
                }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.silver)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(LuxStoreTheme.card))
                    .overlay(Circle().stroke(LuxStoreTheme.cardBorder, lineWidth: 1))
            }
            .accessibilityLabel("Volver a comprobar")
        }
        .padding(.top, 12)
    }

    private var ring: some View {
        let accent = LuxStoreTheme.color(for: status.signatureState)
        return VStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(LuxStoreTheme.silver.opacity(0.10), lineWidth: 16)
                Circle()
                    .trim(from: 0, to: status.ringFraction)
                    .stroke(
                        AngularGradient(colors: [accent.opacity(0.55), accent], center: .center),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: accent.opacity(0.45), radius: 10)
                    .animation(.easeInOut(duration: 0.8), value: status.ringFraction)
                VStack(spacing: 2) {
                    Text(status.remainingText)
                        .font(.system(size: 64, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    Text(status.remainingUnit)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
            }
            .frame(width: 220, height: 220)

            HStack(spacing: 8) {
                Circle()
                    .fill(LuxStoreTheme.color(for: status.overallState))
                    .frame(width: 8, height: 8)
                Text(status.headline)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LuxStoreTheme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(LuxStoreTheme.cardBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var actions: some View {
        if LuxStoreStatus.isTestVariant {
            LuxStoreTestVariantBanner()
        }
        renewButton
        if let renewMessage {
            Text(renewMessage)
                .font(.system(size: 13))
                .foregroundColor(LuxStoreTheme.silverDim)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var sideBySideLink: some View {
        NavigationLink {
            LuxStoreSideBySideView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                    .font(.system(size: 22))
                    .foregroundColor(LuxStoreTheme.blue)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Instalar en otro iPhone")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Side by Side · por la Wi-Fi, sin ordenador")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }

    private var anisetteLink: some View {
        NavigationLink {
            LuxStoreAnisetteView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "server.rack")
                    .font(.system(size: 22))
                    .foregroundColor(LuxStoreTheme.silver)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Servidor de inicio de sesión")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Anisette · reparar si Apple da error")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }

    // Certificados y App IDs (funciona también sin sesión, con lo guardado en el iPhone)
    private var certificatesLink: some View {
        NavigationLink {
            LuxStoreCertificatesView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.seal")
                    .font(.system(size: 24))
                    .foregroundColor(LuxStoreTheme.silver)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Certificados y App IDs")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Ver, usar, exportar, importar y revocar")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }

    // Cuenta de Apple, integrada (sin entrar en SideStore)
    private var accountLink: some View {
        NavigationLink {
            LuxStoreAccountView()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: engine.account.signedIn ? "person.crop.circle.fill.badge.checkmark" : "person.crop.circle.badge.plus")
                    .font(.system(size: 26))
                    .foregroundColor(engine.account.signedIn ? LuxStoreTheme.blue : LuxStoreTheme.silver)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Cuenta de Apple")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    Text(engine.account.signedIn ? engine.account.appleID : "Iniciar sesión")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.silverDim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.silverDim)
            }
            .luxCard()
        }
        .buttonStyle(.plain)
    }

    private var renewButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            if engine.isAvailable {
                // renovar con el motor, sin abrir SideStore
                renewMessage = nil
                engine.refreshAll { error in
                    renewMessage = error == nil ? "Apps renovadas." : "No se pudo renovar: \(error ?? "")"
                    status.refresh()
                }
            } else {
                LCUtils.openSideStore()
            }
        } label: {
            HStack(spacing: 10) {
                if engine.isBusy {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
                Text(engine.isBusy ? engine.busyText : "Renovar ahora")
            }
            .font(.system(size: 17, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LuxStoreTheme.blue)
            )
            .shadow(color: LuxStoreTheme.blue.opacity(0.35), radius: 12, y: 4)
        }
        .disabled(engine.isBusy)
    }

    private var vpnChooser: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("VPN")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(LuxStoreTheme.silverDim)
                .textCase(.uppercase)
            HStack(spacing: 8) {
                vpnOption(.automatic, title: "Automático")
                vpnOption(.wireGuard, title: "WireGuard")
                vpnOption(.localDevVPN, title: "LocalDevVPN")
            }
            Text(vpnCaption)
                .font(.system(size: 12))
                .foregroundColor(LuxStoreTheme.silverDim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var vpnCaption: String {
        let emProxy = status.emProxyEnabled ? "EMProxy encendido" : "EMProxy apagado"
        if status.vpnMode == .automatic {
            if let kind = status.vpnKind {
                return "Detectado: \(kind.name). \(emProxy). LuxStore lo ajusta solo cada vez que se abre."
            }
            return "Conecta la VPN una vez y LuxStore detectará cuál usas. \(emProxy)."
        }
        return "Elegido a mano. \(emProxy)."
    }

    private func vpnOption(_ mode: LuxStoreVPNMode, title: String) -> some View {
        let selected = status.vpnMode == mode
        return Button {
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(.easeInOut(duration: 0.2)) {
                status.chooseVPNMode(mode)
            }
        } label: {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(selected ? .white : LuxStoreTheme.silver)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? LuxStoreTheme.blue.opacity(0.22) : LuxStoreTheme.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(selected ? LuxStoreTheme.blue : LuxStoreTheme.cardBorder, lineWidth: selected ? 1.5 : 1)
                )
        }
    }

    private var checksCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(status.checks.enumerated()), id: \.element.id) { index, check in
                if index > 0 {
                    Rectangle()
                        .fill(LuxStoreTheme.cardBorder)
                        .frame(height: 1)
                        .padding(.leading, 56)
                }
                checkRow(check)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LuxStoreTheme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(LuxStoreTheme.cardBorder, lineWidth: 1)
        )
    }

    private func checkRow(_ check: LuxStoreCheck) -> some View {
        let color = LuxStoreTheme.color(for: check.state)
        return HStack(spacing: 14) {
            Image(systemName: check.icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(color)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(check.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                Text(check.detail)
                    .font(.system(size: 13))
                    .foregroundColor(LuxStoreTheme.silverDim)
                    .fixedSize(horizontal: false, vertical: true)
                Text(check.technical)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(LuxStoreTheme.silverDim.opacity(0.7))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .contextMenu {
                Button {
                    UIPasteboard.general.string = check.technical
                } label: {
                    Label("Copiar dato técnico", systemImage: "doc.on.doc")
                }
            }
            Spacer(minLength: 8)
            Image(systemName: check.state == .ok ? "checkmark.circle.fill" : (check.state == .problem ? "exclamationmark.circle.fill" : "circle.dashed"))
                .font(.system(size: 18))
                .foregroundColor(color)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var footer: some View {
        NavigationLink {
            LuxStoreAboutView()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                Text("Acerca de y licencias")
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(LuxStoreTheme.silverDim)
            .padding(.top, 4)
        }
        .buttonStyle(.plain)
    }
}

/// Tarjeta oscura con borde metálico, el estilo base de toda LuxStore.
struct LuxCardModifier: ViewModifier {
    var padding: CGFloat = 16
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(LuxStoreTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(LuxStoreTheme.metalBorder, lineWidth: 1)
            )
    }
}

extension View {
    func luxCard(padding: CGFloat = 16, cornerRadius: CGFloat = 22) -> some View {
        modifier(LuxCardModifier(padding: padding, cornerRadius: cornerRadius))
    }
}
