#!/usr/bin/env python3
"""LuxStore: convierte una copia de Payload en la variante de prueba que se instala AL LADO
del LiveContainer bueno sin compartir nada con él.

Uso:
  luxstore_variant.py plists <ruta a LiveContainer.app>
  luxstore_variant.py entitlements <archivo.xml>

- Identificador com.kdt.luxstore (app y extensiones) en vez de com.kdt.livecontainer.
- Llavero propio (com.kdt.luxstore.shared...) y grupo de apps propio
  (group.com.SideStore.SideStore.LuxStore), para no tocar la sesión de Apple, el certificado
  ni los datos compartidos de la instalación buena.
- Esquema luxstore:// y sin sidestore://, para no quitarle enlaces a la instalación buena.
"""
import glob
import os
import plistlib
import re
import sys

OLD_ID = "com.kdt.livecontainer"
NEW_ID = "com.kdt.luxstore"
GROUP = "group.com.SideStore.SideStore.LuxStore"


def fail(message):
    print(f"LuxStore variante: {message}")
    sys.exit(1)


def load(path):
    with open(path, "rb") as f:
        return plistlib.load(f)


def save(path, data):
    with open(path, "wb") as f:
        plistlib.dump(data, f)


def new_identifier(identifier):
    if not identifier.startswith(OLD_ID):
        fail(f"identificador inesperado {identifier}")
    return NEW_ID + identifier[len(OLD_ID):]


def edit_plists(app):
    main_plist = os.path.join(app, "Info.plist")
    info = load(main_plist)
    info["CFBundleIdentifier"] = new_identifier(info["CFBundleIdentifier"])
    info["CFBundleDisplayName"] = "LuxStore Prueba"
    info["LCKeychainGroupBase"] = NEW_ID + ".shared"
    info["LuxStoreBaseBundleID"] = NEW_ID
    info["LuxStoreVariant"] = True
    info["ALTAppGroups"] = [GROUP]

    url_types = []
    for url_type in info.get("CFBundleURLTypes", []):
        schemes = url_type.get("CFBundleURLSchemes", [])
        if "livecontainer" in schemes:
            url_type["CFBundleURLSchemes"] = ["luxstore"]
            url_type["CFBundleURLName"] = NEW_ID
        elif "sidestore" in schemes:
            continue  # sidestore:// se queda solo para la instalación buena
        else:
            url_type["CFBundleURLSchemes"] = [s.replace(OLD_ID, NEW_ID) for s in schemes]
            if "CFBundleURLName" in url_type:
                url_type["CFBundleURLName"] = url_type["CFBundleURLName"].replace(OLD_ID, NEW_ID)
        url_types.append(url_type)
    if not url_types or url_types[0].get("CFBundleURLSchemes") != ["luxstore"]:
        fail("el primer esquema no es luxstore")
    info["CFBundleURLTypes"] = url_types
    save(main_plist, info)
    print(f"LuxStore variante: {info['CFBundleIdentifier']} · esquemas {[t['CFBundleURLSchemes'] for t in url_types]}")

    for plist in glob.glob(os.path.join(app, "PlugIns", "*.appex", "Info.plist")) + \
                 glob.glob(os.path.join(app, "Extensions", "*.appex", "Info.plist")):
        ext = load(plist)
        identifier = ext.get("CFBundleIdentifier", "")
        if identifier.startswith(OLD_ID):
            ext["CFBundleIdentifier"] = new_identifier(identifier)
            save(plist, ext)
            print(f"LuxStore variante: extensión {identifier} -> {ext['CFBundleIdentifier']}")


def edit_entitlements(path):
    with open(path, "r", encoding="utf-8") as f:
        text = f.read()
    if not text.strip():
        return
    text = text.replace(OLD_ID, NEW_ID)
    text = re.sub(r"<string>group\.com\.SideStore\.SideStore</string>", f"<string>{GROUP}</string>", text)
    text = re.sub(r"<string>group\.com\.rileytestut\.AltStore</string>", f"<string>{GROUP}</string>", text)
    if "com.kdt.livecontainer" in text or "<string>group.com.SideStore.SideStore</string>" in text:
        fail(f"quedan permisos compartidos en {path}")
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        fail("uso: luxstore_variant.py plists|entitlements <ruta>")
    if sys.argv[1] == "plists":
        edit_plists(sys.argv[2])
    elif sys.argv[1] == "entitlements":
        edit_entitlements(sys.argv[2])
    else:
        fail("acción desconocida")
