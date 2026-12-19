//
//  LuxStoreGlass.swift
//  LiveContainerSwiftUI
//
//  LuxStore: el lenguaje visual propio. Fondo «aurora» (negro profundo con destellos azules y de
//  metal que se mueven despacio) y superficies de cristal líquido (Liquid Glass en iOS 26, material
//  translúcido en versiones anteriores).
//

import SwiftUI

// MARK: - Cristal

struct LuxGlassModifier<S: Shape>: ViewModifier {
    let shape: S
    var tint: Color? = nil
    var interactive = false

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(glass, in: shape)
        } else {
            content
                .background(
                    shape.fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)
                        .overlay(shape.fill((tint ?? .black).opacity(tint == nil ? 0.35 : 0.18)))
                )
                .overlay(shape.stroke(LuxStoreTheme.metalBorder, lineWidth: 1))
        }
    }

    @available(iOS 26.0, *)
    private var glass: Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint.opacity(0.35)) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}

extension View {
    /// Superficie de cristal de LuxStore con la forma indicada.
    func luxGlass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(LuxGlassModifier(shape: shape, tint: tint, interactive: interactive))
    }

    /// Tarjeta de cristal redondeada.
    func luxGlassCard(cornerRadius: CGFloat = 24, tint: Color? = nil, interactive: Bool = false) -> some View {
        luxGlass(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), tint: tint, interactive: interactive)
    }

    /// Fondo aurora de LuxStore detrás de la pantalla (y listas transparentes encima).
    func luxBackdrop() -> some View {
        self
            .modifier(LuxHiddenListBackground())
            .background(LuxStoreBackdrop().ignoresSafeArea())
    }
}

private struct LuxHiddenListBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollContentBackground(.hidden)
        } else {
            content
        }
    }
}

// MARK: - Fondo aurora

struct LuxStoreBackdrop: View {
    @State private var drift = false

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                Color.black
                // destello azul principal (como el brillo del icono)
                Circle()
                    .fill(LuxStoreTheme.blue.opacity(0.42))
                    .frame(width: w * 1.1, height: w * 1.1)
                    .blur(radius: 90)
                    .offset(x: drift ? w * 0.28 : w * 0.12, y: -h * 0.42)
                // reflejo metálico
                Ellipse()
                    .fill(Color(red: 0.75, green: 0.80, blue: 0.90).opacity(0.10))
                    .frame(width: w * 0.9, height: w * 0.5)
                    .blur(radius: 70)
                    .offset(x: drift ? -w * 0.3 : -w * 0.15, y: -h * 0.18)
                // azul profundo abajo
                Circle()
                    .fill(Color(red: 0.05, green: 0.16, blue: 0.55).opacity(0.45))
                    .frame(width: w * 1.2, height: w * 1.2)
                    .blur(radius: 110)
                    .offset(x: drift ? -w * 0.2 : w * 0.05, y: h * 0.48)
                // grano muy suave para que no parezca un degradado plano
                LinearGradient(colors: [.white.opacity(0.03), .clear, .white.opacity(0.02)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .frame(width: w, height: h)
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

// MARK: - Piezas

/// Baldosa de cristal con icono iluminado, título y subtítulo.
struct LuxGlassTile: View {
    let icon: String
    let title: String
    let subtitle: String
    var accent: Color = LuxStoreTheme.blue

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [accent.opacity(0.9), accent.opacity(0.35)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 40, height: 40)
                    .shadow(color: accent.opacity(0.6), radius: 10)
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(LuxStoreTheme.silverDim)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .padding(16)
        .luxGlassCard(cornerRadius: 26, interactive: true)
    }
}

/// Título de sección grande con un pequeño destello.
struct LuxSectionTitle: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Capsule()
                    .fill(LuxStoreTheme.blue)
                    .frame(width: 4, height: 18)
                    .shadow(color: LuxStoreTheme.blue.opacity(0.8), radius: 6)
                Text(title)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(LuxStoreTheme.silverGradient)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundColor(LuxStoreTheme.silverDim)
                    .padding(.leading, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
