//
//  LuxStoreSourcesSection.swift
//  LiveContainerSwiftUI
//
//  LuxStore: fuentes de la SideStore integrada dentro de la pestaña Fuentes de LiveContainer,
//  separadas y marcadas para distinguir de dónde es cada una.
//

import SwiftUI

struct LuxStoreSourcesHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(.title2).bold())
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LuxStoreSideStoreSourcesSection: View {
    let sources: [LuxStoreSideStoreSource]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LuxStoreSourcesHeader(title: "SideStore", subtitle: "Instalan las apps firmadas en el iPhone; se gestionan en SideStore")
                .padding(.top, 8)
            VStack(spacing: 0) {
                ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
                    if index > 0 {
                        Rectangle()
                            .fill(Color(.separator))
                            .frame(height: 0.5)
                            .padding(.leading, 14)
                    }
                    row(source)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )
            Button {
                LCUtils.openSideStore()
            } label: {
                Label("Gestionar fuentes en SideStore", systemImage: "arrow.up.forward.app")
                    .font(.system(size: 15, weight: .semibold))
            }
            .padding(.horizontal, 4)
        }
    }

    private func row(_ source: LuxStoreSideStoreSource) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(source.name)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                    Text("SideStore")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(LuxStoreTheme.blue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(LuxStoreTheme.blue.opacity(0.15)))
                }
                if let subtitle = source.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                Text(source.sourceURL)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.8))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            Text(source.appCount == 1 ? "1 app" : "\(source.appCount) apps")
                .font(.system(size: 13))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contextMenu {
            Button {
                UIPasteboard.general.string = source.sourceURL
            } label: {
                Label("Copiar URL de la fuente", systemImage: "doc.on.doc")
            }
        }
    }
}
