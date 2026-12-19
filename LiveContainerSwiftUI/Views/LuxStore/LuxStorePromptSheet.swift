//
//  LuxStorePromptSheet.swift
//  LiveContainerSwiftUI
//
//  LuxStore: ventana con la que se responden las preguntas del motor (contraseña, código de
//  verificación, certificados, errores...). Sustituye a las pantallas de SideStore.
//

import SwiftUI

struct LuxStorePromptPhone: Identifiable {
    let id: String
    let number: String
}

struct LuxStorePromptTeam: Identifiable {
    let id: String
    let name: String
    let type: String
}

struct LuxStorePromptCertificate: Identifiable {
    let serial: String
    let name: String
    let expires: String
    var id: String { serial }
}

struct LuxStorePromptSheet: View {
    let prompt: LuxStorePrompt
    let onAnswer: ([String: Any]) -> Void

    @State private var appleID = ""
    @State private var password = ""
    @State private var code = ""
    @State private var selectedSerials: Set<String> = []

    var body: some View {
        ZStack {
            LuxStoreTheme.black.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    content
                }
                .padding(22)
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var content: some View {
        switch prompt.kind {
        case "credentials":
            title("Inicia sesión", icon: "person.crop.circle.badge.checkmark")
            text("Escribe tu Apple ID y su contraseña. Se usan solo para firmar tus apps.")
            luxField("Apple ID", text: $appleID, secure: false)
            luxField("Contraseña", text: $password, secure: true)
            primary("Continuar", enabled: !appleID.isEmpty && !password.isEmpty) {
                onAnswer(["action": "submit", "appleID": appleID, "password": password])
            }
            secondary("Cancelar") { onAnswer(["action": "cancel"]) }

        case "code":
            codeContent

        case "revoke":
            revokeContent

        case "error":
            title(prompt.string("title").isEmpty ? "Algo ha fallado" : prompt.string("title"), icon: "exclamationmark.triangle.fill", tint: LuxStoreTheme.red)
            text(prompt.string("message"))
            primary("Reintentar") { onAnswer(["action": "retry"]) }
            secondary("Omitir por ahora") { onAnswer(["action": "skip"]) }
            secondary("Cancelar") { onAnswer(["action": "cancel"]) }

        case "info":
            title(prompt.string("title"), icon: "info.circle.fill")
            text(prompt.string("message"))
            primary("Entendido") { onAnswer(["action": "ok"]) }

        case "resign":
            title("Reinstalar LuxStore", icon: "arrow.triangle.2.circlepath")
            text("LuxStore está firmada con otro certificado y hay que reinstalarla con el actual para que no caduque. La app se cerrará y podrás abrirla al momento.")
            technical(prompt.string("reason"))
            primary("Reinstalar ahora") { onAnswer(["action": "yes"]) }
            secondary("Ahora no") { onAnswer(["action": "no"]) }

        case "repair":
            title("Apple pide revisar tu cuenta", icon: "person.badge.shield.checkmark")
            text(prompt.string("message").isEmpty ? "Apple necesita que aceptes condiciones o verifiques algo en tu cuenta de desarrollador." : prompt.string("message"))
            text("Si lo omites muchas veces, Apple puede limitar la cuenta.")
            if let url = URL(string: prompt.string("url")) {
                primary("Abrir en Safari") {
                    UIApplication.shared.open(url)
                    onAnswer(["action": "cancel"])
                }
            }
            secondary("Continuar igualmente") { onAnswer(["action": "proceed"]) }
            secondary("Cancelar") { onAnswer(["action": "cancel"]) }

        case "anisetteOutdated":
            title("Servidor desactualizado", icon: "exclamationmark.shield.fill", tint: LuxStoreTheme.red)
            text("El servidor de inicio de sesión elegido es antiguo y aumenta el riesgo de que Apple bloquee la cuenta. Mejor cambia de servidor en Ajustes de LuxStore.")
            technical("Servidor anisette")
            primary("Cancelar") { onAnswer(["action": "cancel"]) }
            secondary("Continuar igualmente") { onAnswer(["action": "continue"]) }

        case "team":
            title("Elige el equipo", icon: "person.3.fill")
            text("Tu Apple ID pertenece a varios equipos. ¿Con cuál firmamos?")
            ForEach(teams) { team in
                secondary("\(team.name) · \(team.type)") { onAnswer(["action": "select", "id": team.id]) }
            }
            secondary("Cancelar") { onAnswer(["action": "cancel"]) }

        default:
            title("Petición desconocida", icon: "questionmark.circle")
            technical(prompt.kind)
            primary("Cerrar") { onAnswer(["action": "cancel"]) }
        }
    }

    // MARK: - Código de verificación

    private var phones: [LuxStorePromptPhone] {
        let list = prompt.payload["phones"] as? [[String: Any]] ?? []
        return list.map { LuxStorePromptPhone(id: $0["id"] as? String ?? "", number: $0["number"] as? String ?? "") }
    }

    private var teams: [LuxStorePromptTeam] {
        let list = prompt.payload["teams"] as? [[String: Any]] ?? []
        return list.map { LuxStorePromptTeam(id: $0["id"] as? String ?? "", name: $0["name"] as? String ?? "", type: $0["type"] as? String ?? "") }
    }

    @ViewBuilder
    private var codeContent: some View {
        let mode = prompt.string("mode")
        title("Código de verificación", icon: "lock.shield.fill")
        if !prompt.string("error").isEmpty {
            Text(prompt.string("error"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(LuxStoreTheme.red)
        }
        if mode == "select" {
            text("¿Cómo quieres recibir el código?")
            secondary("En mis dispositivos Apple") { onAnswer(["action": "trustedDevice"]) }
            ForEach(phones) { phone in
                secondary("SMS a \(phone.number)") { onAnswer(["action": "sms", "phoneID": phone.id]) }
                secondary("Llamada a \(phone.number)") { onAnswer(["action": "voice", "phoneID": phone.id]) }
            }
            secondary("Cancelar") { onAnswer(["action": "cancel"]) }
        } else {
            switch mode {
            case "sms":
                text("Escribe el código de 6 cifras que te ha llegado por SMS.")
            case "voice":
                text("Escribe el código de 6 cifras que te han dicho por teléfono.")
            default:
                text("Escribe el código de 6 cifras que ha aparecido en tus dispositivos Apple.")
            }
            luxField("Código", text: $code, secure: false, numbers: true)
            primary("Verificar", enabled: code.count >= 6) { onAnswer(["action": "code", "code": code]) }
            if mode == "trustedDevice", let phone = phones.first {
                secondary("Recibirlo por SMS en \(phone.number)") { onAnswer(["action": "sms", "phoneID": phone.id]) }
            }
            secondary("Cancelar") { onAnswer(["action": "cancel"]) }
        }
    }

    // MARK: - Certificados

    private var certificates: [LuxStorePromptCertificate] {
        let list = prompt.payload["certificates"] as? [[String: Any]] ?? []
        return list.map { LuxStorePromptCertificate(serial: $0["serial"] as? String ?? "", name: $0["name"] as? String ?? "", expires: $0["expires"] as? String ?? "") }
    }

    @ViewBuilder
    private var revokeContent: some View {
        title("Certificados de tu cuenta", icon: "checkmark.seal.fill")
        text("Tu cuenta ya tiene certificados de firma. Lo recomendable es no revocar nada: revocar un certificado hace que dejen de abrirse las apps firmadas con él, también en otros iPhone.")
        if prompt.string("teamType") == "free" {
            text("Con una cuenta gratuita solo puede haber uno activo.")
        }
        VStack(spacing: 0) {
            ForEach(certificates) { certificate in
                Button {
                    if selectedSerials.contains(certificate.serial) {
                        selectedSerials.remove(certificate.serial)
                    } else {
                        selectedSerials.insert(certificate.serial)
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: selectedSerials.contains(certificate.serial) ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(selectedSerials.contains(certificate.serial) ? LuxStoreTheme.red : LuxStoreTheme.silverDim)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(certificate.name)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Caduca: \(String(certificate.expires.prefix(10)))")
                                .font(.system(size: 12))
                                .foregroundColor(LuxStoreTheme.silverDim)
                            Text("Número de serie: \(certificate.serial)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(LuxStoreTheme.silverDim.opacity(0.8))
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                }
                .buttonStyle(.plain)
            }
        }
        .luxCard(padding: 0)
        primary("No revocar nada (recomendado)") { onAnswer(["action": "keep"]) }
        Button {
            onAnswer(["action": "revoke", "serials": Array(selectedSerials)])
        } label: {
            Text(selectedSerials.isEmpty ? "Revocar seleccionados" : "Revocar seleccionados (\(selectedSerials.count))")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(selectedSerials.isEmpty ? LuxStoreTheme.silverDim : LuxStoreTheme.red)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .disabled(selectedSerials.isEmpty)
    }

    // MARK: - Piezas

    private func title(_ text: String, icon: String, tint: Color = LuxStoreTheme.blue) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(tint)
                .shadow(color: tint.opacity(0.6), radius: 8)
            Text(text)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(LuxStoreTheme.silverGradient)
        }
        .padding(.top, 8)
    }

    private func text(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 15))
            .foregroundColor(LuxStoreTheme.silver)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func technical(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 11, design: .monospaced))
            .foregroundColor(LuxStoreTheme.silverDim.opacity(0.8))
    }

    private func luxField(_ placeholder: String, text: Binding<String>, secure: Bool, numbers: Bool = false) -> some View {
        Group {
            if secure {
                SecureField(placeholder, text: text)
            } else {
                TextField(placeholder, text: text)
                    .keyboardType(numbers ? .numberPad : .emailAddress)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
            }
        }
        .font(.system(size: 17))
        .foregroundColor(.white)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(LuxStoreTheme.card))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(LuxStoreTheme.metalBorder, lineWidth: 1))
    }

    private func primary(_ label: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(enabled ? LuxStoreTheme.blue : LuxStoreTheme.card))
                .shadow(color: enabled ? LuxStoreTheme.blue.opacity(0.4) : .clear, radius: 10, y: 3)
        }
        .disabled(!enabled)
    }

    private func secondary(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(LuxStoreTheme.silver)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(LuxStoreTheme.card))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LuxStoreTheme.metalBorder, lineWidth: 1))
        }
    }
}
