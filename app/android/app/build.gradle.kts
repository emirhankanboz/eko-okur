import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---------------- Release imzalama (fail-closed; Play App Signing YÜKLEME anahtarı) ----------------
// android/key.properties (Git'e ASLA girmez; şablon: android/key.properties.example) YALNIZCA gizli olmayan
// bilgileri tutar: storeFile (PROJE DIŞINDA mutlak yol) ve keyAlias. PAROLALAR DOSYADA OLAMAZ — yalnızca o
// oturuma özgü geçici ortam değişkenlerinden okunur (scripts\build-android-release.ps1 bunları gizli girişle
// ayarlar ve bitince temizler). Dosyada parola alanı varsa HER derleme durur.
// Release görevi istendiğinde dosya/anahtar/parola eksikse derleme açık bir hatayla durur; debug imzasına
// SESSİZCE DÜŞÜLMEZ. Debug/profile derlemeleri (flutter run, emulator akışı) parola İSTEMEZ ve etkilenmez.
val releaseStorePasswordEnv = "EKO_UPLOAD_STORE_PASSWORD"
val releaseKeyPasswordEnv = "EKO_UPLOAD_KEY_PASSWORD" // boşsa depo parolası kullanılır (PKCS12'de ikisi aynıdır)
val repoRootDir: File = rootProject.projectDir.parentFile.parentFile.canonicalFile // app/android -> depo kökü
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
    val plaintext = keystoreProperties.stringPropertyNames().filter { it.lowercase().contains("pass") }
    if (plaintext.isNotEmpty()) {
        throw GradleException(
            "android/key.properties içinde parola alanı var (${plaintext.sorted().joinToString()}). Parolalar dosyaya " +
                "YAZILMAZ: alanı silin ve parolayı yalnızca derleme sırasında $releaseStorePasswordEnv ortam " +
                "değişkeniyle verin (scripts\\build-android-release.ps1)."
        )
    }
}
fun envSecret(name: String): String? = System.getenv(name)?.takeIf { it.isNotEmpty() }
val releaseStoreFile: File? =
    keystoreProperties.getProperty("storeFile")?.trim()?.takeIf { it.isNotEmpty() }?.let { File(it) }
val releaseKeyAlias: String? = keystoreProperties.getProperty("keyAlias")?.trim()?.takeIf { it.isNotEmpty() }

/** Release imzalama yapılandırmasındaki sorunlar (boşsa imzalamaya hazır). Parola DEĞERLERİ asla yazılmaz. */
fun releaseSigningProblems(): List<String> {
    if (!hasReleaseKeystore) {
        return listOf("android/key.properties bulunamadı (şablon: android/key.properties.example).")
    }
    val problems = mutableListOf<String>()
    val store = releaseStoreFile
    when {
        store == null -> problems += "key.properties: 'storeFile' eksik."
        !store.isAbsolute -> problems += "key.properties: 'storeFile' mutlak yol olmalı (anahtar PROJE DIŞINDA durur)."
        store.canonicalFile.toPath().startsWith(repoRootDir.toPath()) ->
            problems += "İmza anahtarı proje klasörünün İÇİNDE olamaz: ${store.path}. Proje dışına taşıyın."
        !store.isFile -> problems += "İmza anahtarı dosyası bulunamadı: ${store.path}"
    }
    if (releaseKeyAlias == null) problems += "key.properties: 'keyAlias' eksik."
    if (envSecret(releaseStorePasswordEnv) == null) {
        problems += "$releaseStorePasswordEnv ortam değişkeni tanımlı değil (scripts\\build-android-release.ps1 kullanın)."
    }
    return problems
}

android {
    namespace = "com.ekookur.eko_okur"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Kalıcı uygulama kimliği: Firebase Android uygulaması ve Play kaydı bununla eşleşir; ilk Play yüklemesinden sonra
        // DEĞİŞTİRİLEMEZ (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.ekookur.eko_okur"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore && releaseStoreFile != null && releaseKeyAlias != null) {
            create("release") {
                // Değerler yalnızca bellekte; eksikse görev grafiği kontrolü (aşağıda) release'i durdurur.
                storeFile = releaseStoreFile
                keyAlias = releaseKeyAlias
                storePassword = envSecret(releaseStorePasswordEnv)
                keyPassword = envSecret(releaseKeyPasswordEnv) ?: envSecret(releaseStorePasswordEnv)
            }
        }
    }

    buildTypes {
        release {
            // Debug anahtarı ile release imzalama BİLEREK kaldırıldı.
            signingConfigs.findByName("release")?.let { signingConfig = it }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// Release görevi istendiğinde imzalama hazır değilse derlemeyi açık bir hatayla durdur (fail-closed).
// Yapılandırma önbelleği (configuration cache) release'te reddedilir: ortam değişkeninden okunan parola önbellek
// kaydına (Gradle kullanıcı klasörü) yazılabilirdi.
val appProject = project
gradle.taskGraph.whenReady {
    val wantsRelease = allTasks.any { it.project == appProject && it.name.contains("Release") }
    if (!wantsRelease) return@whenReady
    val problems = releaseSigningProblems().toMutableList()
    @Suppress("DEPRECATION")
    if (gradle.startParameter.isConfigurationCacheRequested) {
        problems += "Release derlemesi yapılandırma önbelleğiyle (configuration cache) çalıştırılamaz."
    }
    if (problems.isNotEmpty()) {
        throw GradleException(
            "Release derlemesi durduruldu — gerçek yükleme anahtarı olmadan release APK/AAB üretilmez " +
                "(debug imzasına düşülmez). Geliştirme için 'flutter run' (debug) kullanın.\n - " +
                problems.joinToString("\n - ")
        )
    }
}
