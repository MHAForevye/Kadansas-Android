#!/usr/bin/env python3
"""Generate/prepare Kadansas' Android platform folder after `flutter create`."""
from pathlib import Path
import re
import shutil
import sys
import os

ROOT = Path(__file__).resolve().parents[1]
RESOURCES = ROOT / 'android_res'
ANDROID_RES = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
MANIFEST = ROOT / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml'
KOTLIN_VERSION = '2.4.10'
WIDGETS = [('HizliWidget', 'Kadansas: Hızlı sürüş'), ('CanliWidget', 'Kadansas: Canlı sürüş'), ('IstatistikWidget', 'Kadansas: İstatistik'), ('HedefWidget', 'Kadansas: Haftalık hedef')]


# (alias adı, simge, ilk kurulumda açık mı) — hangisinin ne zaman açılacağı Ikon.kt içinde.
IKONLAR = [('IkonKrem', 'ic_launcher', 'true'), ('IkonLacivert', 'ic_lacivert', 'false'), ('IkonYesil', 'ic_yesil', 'false')]


def add_icon_aliases(text: str) -> str:
    """Başlatıcı simgesini MainActivity'den alıp değiştirilebilir alias'lara taşır."""
    if '.IkonKrem' in text:
        return text
    text, count = re.subn(
        r'\s*<intent-filter>\s*<action android:name="android\.intent\.action\.MAIN"\s*/>\s*'
        r'<category android:name="android\.intent\.category\.LAUNCHER"\s*/>\s*</intent-filter>',
        '', text)
    if count != 1:
        fail('Manifest içinde MAIN/LAUNCHER intent-filter bulunamadı.')
    aliases = ''.join(
        f'\n        <activity-alias android:name=".{ad}" android:targetActivity=".MainActivity" '
        f'android:icon="@mipmap/{simge}" android:enabled="{acik}" android:exported="true">'
        '<intent-filter><action android:name="android.intent.action.MAIN"/>'
        '<category android:name="android.intent.category.LAUNCHER"/></intent-filter></activity-alias>'
        for ad, simge, acik in IKONLAR)
    end = text.index('</activity>') + len('</activity>')
    return text[:end] + aliases + text[end:]


def fail(message: str) -> None:
    print(f'HATA: {message}', file=sys.stderr)
    raise SystemExit(1)


def upgrade_kotlin() -> None:
    """maplibre_gl için Kotlin sürümünü yükselt ve eski kotlinOptions yazımını değiştir."""
    settings = ROOT / 'android' / 'settings.gradle.kts'
    app_gradle = ROOT / 'android' / 'app' / 'build.gradle.kts'
    if not settings.is_file() or not app_gradle.is_file():
        fail('Gradle dosyaları (.kts) bulunamadı.')

    text, count = re.subn(
        r'(id\("org\.jetbrains\.kotlin\.android"\)\s+version\s+")[^"]+(")',
        rf'\g<1>{KOTLIN_VERSION}\g<2>',
        settings.read_text(encoding='utf-8'),
    )
    if count != 1:
        fail('settings.gradle.kts içinde Kotlin sürüm satırı bulunamadı.')
    settings.write_text(text, encoding='utf-8')

    # Yeni Kotlin, .kts dosyalarında kotlinOptions kullanımını hata sayıyor.
    text = app_gradle.read_text(encoding='utf-8')
    text = re.sub(r'\n[ \t]*kotlinOptions\s*\{[^{}]*\}[ \t]*\n', '\n', text)
    if 'compilerOptions' not in text:
        text += ('\nkotlin {\n'
                 '    compilerOptions {\n'
                 '        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11\n'
                 '    }\n'
                 '}\n')
    app_gradle.write_text(text, encoding='utf-8')


def main() -> None:
    if not RESOURCES.is_dir():
        fail('android_res klasörü bulunamadı.')
    if not MANIFEST.is_file():
        fail('AndroidManifest.xml bulunamadı. Önce flutter create komutunu çalıştır.')

    ANDROID_RES.mkdir(parents=True, exist_ok=True)
    for source in RESOURCES.iterdir():
        target = ANDROID_RES / source.name
        if source.is_dir():
            shutil.copytree(source, target, dirs_exist_ok=True)
        else:
            shutil.copy2(source, target)

    text = MANIFEST.read_text(encoding='utf-8')
    application = re.search(r'<application\b[^>]*>', text, flags=re.S)
    if not application:
        fail('Manifest içinde <application> etiketi bulunamadı.')

    tag = application.group(0)
    if re.search(r'android:label="[^"]*"', tag):
        tag = re.sub(r'android:label="[^"]*"', 'android:label="Kadansas"', tag, count=1)
    else:
        tag = tag[:-1] + ' android:label="Kadansas">'
    if re.search(r'android:allowBackup="[^"]*"', tag):
        tag = re.sub(r'android:allowBackup="[^"]*"', 'android:allowBackup="false"', tag, count=1)
    else:
        tag = tag[:-1] + ' android:allowBackup="false">'
    text = text[:application.start()] + tag + text[application.end():]

    permissions = [
        'INTERNET',
        'ACCESS_FINE_LOCATION',
        'ACCESS_COARSE_LOCATION',
        'FOREGROUND_SERVICE',
        'FOREGROUND_SERVICE_LOCATION',
        'WAKE_LOCK',
    ]
    additions = []
    for permission in permissions:
        declaration = f'android:name="android.permission.{permission}"'
        if declaration not in text:
            additions.append(f'    <uses-permission {declaration}/>' )
    if additions:
        marker = re.search(r'<application\b', text)
        if not marker:
            fail('İzinleri eklemek için <application> etiketi bulunamadı.')
        text = text[:marker.start()] + '\n'.join(additions) + '\n    ' + text[marker.start():]

    if 'android.intent.action.TTS_SERVICE' not in text:
        query = ('    <queries><intent><action '
                 'android:name="android.intent.action.TTS_SERVICE"/>'
                 '</intent></queries>\n')
        text = text.replace('</manifest>', query + '</manifest>', 1)

    # Kadansas widget ve bildirimleri
    for permission in ('POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED'):
        if permission not in text:
            text = text.replace('<application', f'<uses-permission android:name="android.permission.{permission}"/>\n    <application', 1)
    if '.HizliWidget' not in text:
        parts = ''.join(
            f'<receiver android:name=".{n}" android:label="{l}" android:exported="false">'
            '<intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>'
            '<meta-data android:name="android.appwidget.provider" android:resource="@xml/kadansas_widget_info"/></receiver>\n'
            for n, l in WIDGETS)
        parts += ('<receiver android:name=".Alici" android:exported="false"><intent-filter>'
                  '<action android:name="android.intent.action.BOOT_COMPLETED"/>'
                  '<action android:name="android.intent.action.MY_PACKAGE_REPLACED"/></intent-filter></receiver>\n')
        text = text.replace('</application>', parts + '</application>', 1)

    # Supabase OAuth deep-link callback; follows the package name selected by CI.
    callback_scheme = os.environ.get('PACKAGE_NAME', 'io.github.kadansas.app').strip()
    if not callback_scheme or not re.fullmatch(r'[A-Za-z0-9_.]+', callback_scheme):
        fail('PACKAGE_NAME geçerli bir Android paket adı değil.')
    if f'android:scheme="{callback_scheme}"' not in text:
        activity_tag = re.search(r'<activity\b[^>]*>', text, flags=re.S)
        if not activity_tag:
            fail('Deep link eklemek için <activity> etiketi bulunamadı.')
        close = text.find('</activity>', activity_tag.end())
        if close < 0:
            fail('MainActivity kapanış etiketi bulunamadı.')
        callback = (
            '<intent-filter android:label="Kadansas OAuth callback">'
            '<action android:name="android.intent.action.VIEW"/>'
            '<category android:name="android.intent.category.DEFAULT"/>'
            '<category android:name="android.intent.category.BROWSABLE"/>'
            f'<data android:scheme="{callback_scheme}" android:host="login-callback"/>'
            '</intent-filter>'
        )
        text = text[:close] + callback + text[close:]

    text = add_icon_aliases(text)

    MANIFEST.write_text(text, encoding='utf-8')

    activity = next((ROOT / 'android' / 'app' / 'src' / 'main').rglob('MainActivity.kt'), None)
    if activity is None:
        fail('MainActivity.kt bulunamadı.')
    package = re.search(r'^package\s+([\w.]+)', activity.read_text(encoding='utf-8'), re.M).group(1)
    for source in (ROOT / 'android_native').glob('*.kt'):
        code = source.read_text(encoding='utf-8').replace('__PKG__', package)
        (activity.parent / source.name).write_text(code, encoding='utf-8')

    # Flutter'ın ürettiği Gradle dosyasına kalıcı release anahtarını bağla.
    # key.properties yalnızca CI secret'larından build sırasında oluşturulur.
    gradle_kts = ROOT / 'android' / 'app' / 'build.gradle.kts'
    gradle_groovy = ROOT / 'android' / 'app' / 'build.gradle'
    kotlin_signing = r'''
// Kadansas: kalıcı imza anahtarı yoksa CI debug imzası ile test APK'sı üretir.
val kadansasKeyFile = rootProject.file("key.properties")
val kadansasProps = Properties()
if (kadansasKeyFile.exists()) {
    kadansasKeyFile.inputStream().use { kadansasProps.load(it) }
}
android {
    signingConfigs {
        if (kadansasKeyFile.exists()) {
            create("kadansasRelease") {
                keyAlias = kadansasProps.getProperty("keyAlias")
                keyPassword = kadansasProps.getProperty("keyPassword")
                storeFile = rootProject.file(kadansasProps.getProperty("storeFile"))
                storePassword = kadansasProps.getProperty("storePassword")
            }
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = if (kadansasKeyFile.exists()) signingConfigs.getByName("kadansasRelease") else signingConfigs.getByName("debug")
        }
    }
}
'''
    groovy_signing = '''
// Kadansas release signing. A missing keystore falls back to debug signing.
def kadansasKeyFile = rootProject.file("key.properties")
def kadansasProps = new Properties()
if (kadansasKeyFile.exists()) { kadansasKeyFile.withInputStream { kadansasProps.load(it) } }
android {
    signingConfigs {
        if (kadansasKeyFile.exists()) {
            kadansasRelease {
                keyAlias kadansasProps['keyAlias']
                keyPassword kadansasProps['keyPassword']
                storeFile file(kadansasProps['storeFile'])
                storePassword kadansasProps['storePassword']
            }
        }
    }
    buildTypes { release { signingConfig kadansasKeyFile.exists() ? signingConfigs.kadansasRelease : signingConfigs.debug } }
}
'''
    for gradle_file, snippet in ((gradle_kts, kotlin_signing), (gradle_groovy, groovy_signing)):
        if gradle_file.is_file():
            gradle_text = gradle_file.read_text(encoding='utf-8')
            # Gradle Kotlin/Groovy import'ları dosyanın başında olmalı; sonuna eklenmez.
            if gradle_file.suffix == '.kts' and 'import java.util.Properties' not in gradle_text:
                gradle_text = 'import java.util.Properties\n\n' + gradle_text
            elif gradle_file.suffix == '.gradle' and 'import java.util.Properties' not in gradle_text:
                gradle_text = 'import java.util.Properties\n\n' + gradle_text
            if 'kadansasKeyFile' not in gradle_text:
                gradle_text += snippet
            gradle_file.write_text(gradle_text, encoding='utf-8')
            break
    upgrade_kotlin()
    print('Kadansas Android kaynakları, izinleri ve release imzası hazırlandı.')


if __name__ == '__main__':
    main()
