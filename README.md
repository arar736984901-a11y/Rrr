# النظام المحاسبي المستقل (Flutter + SQLite)

## كيفية فك الضغط واستخراج ملف التثبيت APK:
1. فك الضغط عن الملف المضغوط في ذاكرة جهازك أو مجلد العمل، وستجد المجلد `accounting_erp` بجميع ملفاته (`lib/`، `tool/`، `test/`، `android/`، `pubspec.yaml`).
2. افتح الطرفية داخل مجلد `accounting_erp` ثم نفّذ:
   ```bash
   flutter pub get
   flutter test
   ```
3. لتوليد ملف التثبيت النهائي (`APK`) على جهازك بعد توفر بيئة Flutter و Android SDK:
   ```bash
   flutter build apk --release
   ```
   سيخرج ملف التثبيت في المسار:
   `build/app/outputs/flutter-apk/app-release.apk`
   *(ملاحظة: في البيئة السحابية هنا لا يتوفر Android SDK لبناء ملف `APK` جاهز بصيغة `.apk` مباشرة، لذلك يتم بناء `app-release.apk` على جهازك أو بيئة بناء Flutter + Android SDK).*
