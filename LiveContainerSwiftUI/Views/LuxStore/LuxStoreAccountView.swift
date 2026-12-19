//
//  LuxStoreAccountView.swift
//  LiveContainerSwiftUI
//
//  LuxStore: cuenta de Apple sin entrar en SideStore. Iniciar y cerrar sesión pasa por el motor;
//  las preguntas (código, certificados...) salen en la ventana de LuxStore.
//

import SwiftUI

struct LuxStoreAccountView: View {
    @ObservedObject private var engine = LuxStoreEngineService.shared
    @State private var appleID = ""
    @State private var password = ""
    @State private var confirmSignOut = false

    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if LuxStoreStatus.isTestVariant {
                        LuxStoreTestVariantBanner()
                    }
                    if !engine.isAvailable {
                        notAvailableCard
                    } else if engine.account.signedIn {
                        signedInCard
                    } else {
                        signInCard
                    }
                    if engine.isBusy {
                        HStack(spacing: 12) {
                            ProgressView()
                                .tint(LuxStoreTheme.blue)
                            Text(engine.busyText)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(LuxStoreTheme.silver)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .luxCard()
                    }
                    if let error = engine.lastError {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(LuxStoreTheme.red)
                            Text(error)
                                .font(.system(size: 14))
                                .foregroundColor(LuxStoreTheme.silver)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .luxCard()
                    }
                }
                .padding(20)
            }
        }
        .navigationTitle("Cuenta de Apple")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if engine.isAvailable && !engine.isBusy {
                engine.refreshStatus()
            }
        }
        .alert("¿Cerrar sesión?", isPresented: $confirmSignOut) {
            Button("Cerrar sesión", role: .destructive) { engine.signOut() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Se conserva el certificado en este iPhone, así al volver a entrar no hará falta crear otro.")
        }
    }

    private var notAvailableCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Motor no disponible", systemImage: "bolt.slash.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            Text("Esta instalación no incluye el motor de firma de LuxStore.")
                .font(.system(size: 14))
                .foregroundColor(LuxStoreTheme.silverDim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .luxCard()
    }

    private var signedInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: "person.crop.circle.fill.badge.checkmark")
                    .font(.system(size: 38))
                    .foregroundColor(LuxStoreTheme.blue)
                    .shadow(color: LuxStoreTheme.blue.opacity(0.6), radius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text(engine.account.appleID)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("Sesión iniciada")
                        .font(.system(size: 13))
                        .foregroundColor(LuxStoreTheme.blue)
                }
            }
            Rectangle().fill(LuxStoreTheme.cardBorder).frame(height: 1)
            infoRow("Equipo", engine.account.teamName.isEmpty ? "—" : engine.account.teamName,
                    technical: engine.account.teamID.isEmpty ? nil : "Team ID: \(engine.account.teamID)")
            infoRow("Tipo de cuenta", engine.account.teamTypeText, technical: nil)
            Button {
                confirmSignOut = true
            } label: {
                Text("Cerrar sesión")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(LuxStoreTheme.red)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.black))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.red.opacity(0.5), lineWidth: 1))
            }
            .disabled(engine.isBusy)
        }
        .luxCard(padding: 18)
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Inicia sesión")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(LuxStoreTheme.silverGradient)
            Text(LuxStoreStatus.isTestVariant
                 ? "Usa un Apple ID distinto al de tu instalación buena."
                 : "Tu Apple ID se usa solo para firmar tus apps. Si Apple pide un código, aparecerá aquí mismo.")
                .font(.system(size: 14))
                .foregroundColor(LuxStoreTheme.silverDim)
                .fixedSize(horizontal: false, vertical: true)
            field("Apple ID", text: $appleID, secure: false)
            field("Contraseña", text: $password, secure: true)
            Button {
                engine.signIn(appleID: appleID.trimmingCharacters(in: .whitespaces), password: password)
                password = ""
            } label: {
                Text("Iniciar sesión")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.blue))
                    .shadow(color: LuxStoreTheme.blue.opacity(0.4), radius: 10, y: 3)
            }
            .disabled(engine.isBusy || appleID.isEmpty || password.isEmpty)
            .opacity(engine.isBusy || appleID.isEmpty || password.isEmpty ? 0.5 : 1)
            Button {
                engine.repairSignIn()
            } label: {
                VStack(spacing: 2) {
                    Text("Reparar inicio de sesión")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(LuxStoreTheme.silver)
                    Text("Servidor fijo · configuración del servidor · adi.pb nuevo")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(LuxStoreTheme.silverDim)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.cardBorder, lineWidth: 1))
            }
            .disabled(engine.isBusy)
            Text("Úsalo si Apple da error al iniciar sesión. Conserva tu certificado, así que tus apps no se ven afectadas.")
                .font(.system(size: 12))
                .foregroundColor(LuxStoreTheme.silverDim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .luxCard(padding: 18)
    }

    private func infoRow(_ title: String, _ value: String, technical: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(LuxStoreTheme.silverDim)
                .textCase(.uppercase)
            Text(value)
                .font(.system(size: 16))
                .foregroundColor(.white)
            if let technical {
                Text(technical)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(LuxStoreTheme.silverDim.opacity(0.8))
            }
        }
        .contextMenu {
            Button {
                UIPasteboard.general.string = technical ?? value
            } label: {
                Label("Copiar", systemImage: "doc.on.doc")
            }
        }
    }

    private func field(_ placeholder: String, text: Binding<String>, secure: Bool) -> some View {
        Group {
            if secure {
                SecureField(placeholder, text: text)
            } else {
                TextField(placeholder, text: text)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
            }
        }
        .font(.system(size: 17))
        .foregroundColor(.white)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(LuxStoreTheme.black))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(LuxStoreTheme.metalBorder, lineWidth: 1))
    }
}
