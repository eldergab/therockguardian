# App Flutter do prestador

1. Instale o Flutter SDK e o Android Studio.
2. Na pasta `flutter_app/`, gere as pastas de plataforma (uma única vez):
   `flutter create --org br.com.therockguardian --project-name the_rock_guardian_provider .`
   (os arquivos `lib/` e `pubspec.yaml` deste pacote são mantidos).
3. `flutter pub get`
4. **Android** — em `android/app/src/main/AndroidManifest.xml`, dentro de `<manifest>` e antes de `<application>`, inclua:
   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
   <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
   <uses-permission android:name="android.permission.CAMERA"/>
   ```
   e dentro de `<queries>` (para abrir o mapa):
   ```xml
   <queries><intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent></queries>
   ```
5. **iOS** — em `ios/Runner/Info.plist` inclua `NSLocationWhenInUseUsageDescription` e `NSCameraUsageDescription`.
6. Execute: `flutter run --dart-define=API_BASE_URL=https://apps.therockguardian.com.br/api`
7. APK de teste: `flutter build apk --dart-define=API_BASE_URL=https://apps.therockguardian.com.br/api`

## O que o app faz
Login (só perfil prestador) → disponibilidade com envio de localização → ofertas filtradas por raio e tipo de serviço → aceite (protegido contra aceite duplo) → rota no mapa → "a caminho" → check-in por geofence (GPS ≤ 50 m, dentro do raio do cemitério) → foto "antes" → iniciar → foto "depois" → concluir → aguardar aprovação da família → extrato de ganhos.

## Limitações conhecidas
- Sem notificações push: a lista de ofertas atualiza a cada 30 s com o app aberto e por puxar para atualizar.
- A localização é enviada ao ficar disponível ou ao tocar em "Atualizar minha localização" (sem rastreamento em segundo plano).
- Este código não foi compilado no ambiente em que foi escrito (sem Flutter SDK): rode `flutter analyze` e teste em aparelho antes de publicar.
