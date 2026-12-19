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

/// Botón de OmniStation en la barra superior: cápsula negra con borde azul y brillo.
struct LuxStoreOmniStationPill: View {
    let icon: UIImage?
    @State private var glow = false

    var body: some View {
        HStack(spacing: 7) {
            if let icon {
                Image(uiImage: icon)
                    .resizable()
                    .frame(width: 20, height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            } else {
                Image(systemName: "gamecontroller.fill")
                    .foregroundColor(LuxStoreTheme.blue)
            }
            Text("OmniStation")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LuxStoreTheme.silverGradient)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule().fill(LuxStoreTheme.black))
        .overlay(
            Capsule().stroke(
                LinearGradient(colors: [LuxStoreTheme.blue, LuxStoreTheme.blue.opacity(0.35)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1.2)
        )
        .shadow(color: LuxStoreTheme.blue.opacity(glow ? 0.55 : 0.2), radius: glow ? 8 : 4)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                glow = true
            }
        }
        .accessibilityLabel("Abrir OmniStation")
    }
}
