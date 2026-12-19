//
//  LuxStoreAboutView.swift
//  LiveContainerSwiftUI
//
//  LuxStore: «Acerca de y licencias». LiveContainer y SideStore son AGPL-3.0: se puede cambiar el
//  nombre y el aspecto, pero hay que mostrar de dónde viene, su licencia y dónde está el código.
//

import SwiftUI

struct LuxStoreAboutView: View {
    static let sourceURL = "https://github.com/iOSbalance97/LiveContainer-OmniStation/tree/luxstore"

    private struct Credit: Identifiable {
        let name: String
        let detail: String
        let license: String
        let url: String
        var id: String { name }
    }

    private let credits: [Credit] = [
        Credit(name: "LiveContainer", detail: "Ejecuta apps dentro de LuxStore sin instalarlas. Autor: Duy Tran (khanhduytran0) y colaboradores.",
               license: "AGPL-3.0", url: "https://github.com/LiveContainer/LiveContainer"),
        Credit(name: "SideStore", detail: "Motor de firma e instalación en el iPhone. Equipo de SideStore y colaboradores; basado en AltStore de Riley Testut.",
               license: "AGPL-3.0", url: "https://github.com/SideStore/SideStore"),
        Credit(name: "minimuxer", detail: "Conexión con el propio iPhone a través de la VPN.",
               license: "AGPL-3.0", url: "https://github.com/SideStore/minimuxer"),
        Credit(name: "SideSign", detail: "Inicio de sesión con Apple y firma de apps (parte de SideStore).",
               license: "Ver su repositorio", url: "https://github.com/SideStore/SideStore"),
        Credit(name: "SideInstaller", detail: "Referencia para la instalación de un iPhone a otro (Side by Side). SideInstaller by FrizzleM.",
               license: "Solo como referencia, sin copiar código", url: "https://github.com/FrizzleM/SideInstaller")
    ]

    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("LuxStore")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(LuxStoreTheme.silverGradient)
                        Text(versionText)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(LuxStoreTheme.silverDim)
                        Text("Firma, renueva y ejecuta tus apps desde un solo sitio. Es software libre: puedes ver, cambiar y compartir su código bajo la licencia AGPL-3.0.")
                            .font(.system(size: 14))
                            .foregroundColor(LuxStoreTheme.silver)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 4)
                    }
                    linkButton("Código fuente de LuxStore", icon: "chevron.left.forwardslash.chevron.right", url: LuxStoreAboutView.sourceURL)
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Hecho a partir de")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(LuxStoreTheme.silverGradient)
                        ForEach(credits) { credit in
                            Link(destination: URL(string: credit.url)!) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(credit.name)
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundColor(.white)
                                        Spacer()
                                        Text(credit.license)
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(LuxStoreTheme.blue)
                                            .multilineTextAlignment(.trailing)
                                    }
                                    Text(credit.detail)
                                        .font(.system(size: 13))
                                        .foregroundColor(LuxStoreTheme.silverDim)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .luxCard(padding: 16)
                    linkButton("Texto de la licencia AGPL-3.0", icon: "doc.text", url: "https://www.gnu.org/licenses/agpl-3.0.html")
                    Text("Este programa se distribuye con la esperanza de que sea útil, pero SIN NINGUNA GARANTÍA. Consulta la licencia para más detalles.")
                        .font(.system(size: 11))
                        .foregroundColor(LuxStoreTheme.silverDim.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
        }
        .navigationTitle("Acerca de y licencias")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Versión \(version) (\(build))"
    }

    private func linkButton(_ title: String, icon: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Label(title, systemImage: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.cardBorder, lineWidth: 1))
        }
    }
}
