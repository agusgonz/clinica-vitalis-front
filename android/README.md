# Configuración de Build y Firma Release Android

- **Application ID / Namespace:** `com.clinicavitalis.app`
- **Nombre visible (`android:label`):** `Clínica Vitalis`
- **Tráfico HTTP plano (`usesCleartextTraffic`):** habilitado únicamente en `src/debug/AndroidManifest.xml` para desarrollo local (`localhost`, `127.0.0.1`, `10.0.2.2`). Los builds `release` exigen HTTPS.

## 1. Generar el Keystore de Firma (una sola vez)

```bash
keytool -genkey -v -keystore android/vitalis-release-keystore.jks -alias vitalis-release -keyalg RSA -keysize 2048 -validity 10000
```

## 2. Configurar `android/key.properties`

Copiar `android/key.properties.example` a `android/key.properties` (archivo excluido de Git) y completar las credenciales reales del keystore:

```properties
storePassword=<tu_store_password>
keyPassword=<tu_key_password>
keyAlias=vitalis-release
storeFile=../vitalis-release-keystore.jks
```

> Nota: `storeFile` se resuelve relativo a `android/app/` (por ejemplo `../vitalis-release-keystore.jks` apunta a `android/vitalis-release-keystore.jks`).

## 3. Compilar APK Release Ofuscado

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

Para generar un Android App Bundle (`.aab`) para Play Store:

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```
