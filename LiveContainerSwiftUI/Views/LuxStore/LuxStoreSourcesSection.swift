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
    @ObservedObject private var engine = LuxStoreEngineService.shared
    @State private var showAdd = false
    @State private var newURL = ""
    @State private var sourceToRemove: LuxStoreSideStoreSource? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                LuxStoreSourcesHeader(title: "Fuentes para el iPhone", subtitle: "Sus apps se firman y se instalan en la pantalla de inicio")
                if engine.isAvailable {
                    Button {
                        newURL = ""
                        showAdd = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(LuxStoreTheme.blue)
                    }
                    .disabled(engine.isBusy)
                    .accessibilityLabel("Añadir fuente")
                }
            }
            .padding(.top, 8)
            LuxStoreActivityBanner()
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
        }
        .sheet(isPresented: $showAdd) {
            addSheet
        }
        .alert("¿Quitar «\(sourceToRemove?.name ?? "")»?", isPresented: Binding(
            get: { sourceToRemove != nil },
            set: { if !$0 { sourceToRemove = nil } }
        )) {
            Button("Quitar", role: .destructive) {
                if let source = sourceToRemove { engine.removeSource(source.identifier) }
                sourceToRemove = nil
            }
            Button("Cancelar", role: .cancel) { sourceToRemove = nil }
        } message: {
            Text("Las apps que instalaste desde ella se quedan, pero dejarán de recibir actualizaciones.")
        }
    }

    private var addSheet: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pega la dirección de la fuente. Añade solo fuentes de confianza.")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                TextField("https://ejemplo.com/fuente.json", text: $newURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                Button {
                    if let text = UIPasteboard.general.string { newURL = text }
                } label: {
                    Label("Pegar", systemImage: "doc.on.clipboard")
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Añadir fuente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { showAdd = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Añadir") {
                        let url = newURL
                        showAdd = false
                        engine.addSource(url)
                    }
                    .disabled(newURL.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func row(_ source: LuxStoreSideStoreSource) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(source.name)
                        .font(.system(size: 16, weight: .semibold))
                        .lineLimit(1)
                    Text("iPhone")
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
            if engine.isAvailable {
                Button(role: .destructive) {
                    sourceToRemove = source
                } label: {
                    Label("Quitar fuente", systemImage: "trash")
                }
            }
        }
    }
}
