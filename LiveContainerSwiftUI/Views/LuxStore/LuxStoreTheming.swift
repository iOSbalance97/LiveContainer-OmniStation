//
//  LuxStoreTheming.swift
//  LiveContainerSwiftUI
//
//  LuxStore: aspecto propio en toda la app (negro, metal plateado y azul) y el botón de OmniStation.
//

import SwiftUI
import UIKit

enum LuxStoreAppearance {
    /// Barras de navegación y de pestañas con el estilo de LuxStore. Se llama una vez al arrancar.
    static func apply() {
        let blue = UIColor(LuxStoreTheme.blue)
        let silver = UIColor(red: 0.86, green: 0.88, blue: 0.91, alpha: 1)
        let silverDim = UIColor(red: 0.55, green: 0.58, blue: 0.63, alpha: 1)

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = UIColor.black
        nav.shadowColor = UIColor.white.withAlphaComponent(0.06)
        nav.titleTextAttributes = [.foregroundColor: silver, .font: UIFont.systemFont(ofSize: 17, weight: .semibold)]
        nav.largeTitleTextAttributes = [.foregroundColor: silver, .font: UIFont.systemFont(ofSize: 34, weight: .bold)]
        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithDefaultBackground()
        scrolled.backgroundEffect = UIBlurEffect(style: .systemChromeMaterialDark)
        scrolled.titleTextAttributes = nav.titleTextAttributes
        scrolled.largeTitleTextAttributes = nav.largeTitleTextAttributes
        UINavigationBar.appearance().standardAppearance = scrolled
        UINavigationBar.appearance().compactAppearance = scrolled
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().tintColor = blue

        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()
        tab.backgroundEffect = UIBlurEffect(style: .systemChromeMaterialDark)
        tab.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        tab.shadowColor = UIColor.white.withAlphaComponent(0.08)
        for item in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
            item.normal.iconColor = silverDim
            item.normal.titleTextAttributes = [.foregroundColor: silverDim]
            item.selected.iconColor = blue
            item.selected.titleTextAttributes = [.foregroundColor: blue]
        }
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        UITabBar.appearance().tintColor = blue

        // Fondo negro en listas y formularios (Ajustes, Fuentes…)
        UITableView.appearance().backgroundColor = .black
        UICollectionView.appearance(whenContainedInInstancesOf: [UINavigationController.self]).backgroundColor = .black
        UISwitch.appearance().onTintColor = blue
    }
}

// MARK: - Dock flotante

struct LuxStoreDockItem: Identifiable {
    let tab: LCTabIdentifier
    let title: String
    let icon: String
    var id: LCTabIdentifier { tab }
}

/// Barra inferior propia de LuxStore: cápsula de cristal oscuro con borde metálico; la sección
/// elegida se ilumina en azul.
struct LuxStoreDock: View {
    @Binding var selection: LCTabIdentifier
    let items: [LuxStoreDockItem]
    @Namespace private var glow

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let selected = selection == item.tab
                Button {
                    guard selection != item.tab else { return }
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        selection = item.tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 19, weight: selected ? .semibold : .regular))
                        Text(item.title)
                            .font(.system(size: 10, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundColor(selected ? .white : LuxStoreTheme.silverDim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if selected {
                            Capsule()
                                .fill(LinearGradient(colors: [LuxStoreTheme.blue.opacity(0.55), LuxStoreTheme.blue.opacity(0.25)],
                                                     startPoint: .top, endPoint: .bottom))
                                .overlay(Capsule().stroke(LuxStoreTheme.blue.opacity(0.8), lineWidth: 1))
                                .shadow(color: LuxStoreTheme.blue.opacity(0.55), radius: 10)
                                .matchedGeometryEffect(id: "glow", in: glow)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(6)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .overlay(Capsule().fill(Color.black.opacity(0.55)))
        )
        .overlay(Capsule().stroke(LuxStoreTheme.metalBorder, lineWidth: 1))
        .shadow(color: .black.opacity(0.6), radius: 18, y: 8)
        .padding(.horizontal, 18)
    }
}

// MARK: - Marca

/// «LuxStore» en metal plateado con el destello azul: va en el centro de la barra superior.
struct LuxStoreWordmark: View {
    var body: some View {
        HStack(spacing: 7) {
            Image("LuxStoreLogo")
                .resizable()
                .frame(width: 24, height: 24)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: LuxStoreTheme.blue.opacity(0.6), radius: 5)
            Text("LuxStore")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(LuxStoreTheme.silverGradient)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("LuxStore")
    }
}

// MARK: - OmniStation

extension Notification.Name {
    /// Pide abrir OmniStation (lo atiende la lista de apps, que sabe lanzarla).
    static let luxStoreOpenOmniStation = Notification.Name("LuxStoreOpenOmniStation")
}

/// Tarjeta grande de OmniStation en la pantalla de inicio de LuxStore.
struct LuxStoreOmniStationCard: View {
    let icon: UIImage?
    @State private var glow = false

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            NotificationCenter.default.post(name: .luxStoreOpenOmniStation, object: nil)
        } label: {
            HStack(spacing: 14) {
                Group {
                    if let icon {
                        Image(uiImage: icon).resizable()
                    } else {
                        Image(systemName: "gamecontroller.fill").resizable().scaledToFit().padding(10)
                            .foregroundColor(LuxStoreTheme.blue)
                    }
                }
                .frame(width: 54, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .shadow(color: LuxStoreTheme.blue.opacity(glow ? 0.7 : 0.25), radius: glow ? 12 : 5)
                VStack(alignment: .leading, spacing: 3) {
                    Text("OmniStation")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(LuxStoreTheme.silverGradient)
                    Text("Tus juegos y emuladores")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Image(systemName: "play.fill").font(.system(size: 12, weight: .bold))
                    Text("Jugar").font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(LuxStoreTheme.blue))
                .shadow(color: LuxStoreTheme.blue.opacity(0.5), radius: 8)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.06, green: 0.09, blue: 0.17), LuxStoreTheme.black],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(LuxStoreTheme.blue.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { glow = true }
        }
        .accessibilityLabel("Abrir OmniStation")
    }
}
