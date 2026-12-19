//
//  LuxStoreActivityBanner.swift
//  LiveContainerSwiftUI
//
//  LuxStore: lo que está haciendo el motor ahora mismo (con barra de progreso real al instalar o
//  renovar) y el último error, en las pestañas Apps y Fuentes.
//

import SwiftUI

struct LuxStoreActivityBanner: View {
    @ObservedObject private var engine = LuxStoreEngineService.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if engine.isBusy || engine.progress != nil {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        if engine.progress == nil {
                            ProgressView().tint(LuxStoreTheme.blue)
                        }
                        Text(engine.progress != nil && !engine.progressTitle.isEmpty ? engine.progressTitle : engine.busyText)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        if let progress = engine.progress {
                            Text("\(Int(progress * 100)) %")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(LuxStoreTheme.blue)
                        }
                    }
                    if let progress = engine.progress {
                        ProgressView(value: progress)
                            .tint(LuxStoreTheme.blue)
                    }
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.black))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.blue.opacity(0.35), lineWidth: 1))
                .transition(.opacity)
            }
            if let error = engine.lastError, !engine.isBusy {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(LuxStoreTheme.red)
                    Text(error)
                        .font(.system(size: 13))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button {
                        engine.lastError = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(LuxStoreTheme.red.opacity(0.12)))
                .contextMenu {
                    Button {
                        UIPasteboard.general.string = error
                    } label: {
                        Label("Copiar error", systemImage: "doc.on.doc")
                    }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: engine.isBusy)
    }
}
