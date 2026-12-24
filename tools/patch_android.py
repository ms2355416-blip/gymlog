"""يعدّل مشروع أندرويد المولّد بـ flutter create. يفشل بوضوح لو القالب اتغير."""
import pathlib, sys

APP_ID = 'com.gymlog.gymlog'  # لا تغيّره: تغييره يعني تطبيق جديد وبيانات فاضية

def sub(s, old, new):
    if old not in s:
        sys.exit(f'patch_android: لم أجد {old!r}')
    return s.replace(old, new, 1)

root = pathlib.Path('android/app')
g = root / 'build.gradle.kts'
s = g.read_text(encoding='utf-8')
if f'applicationId = "{APP_ID}"' not in s:
    sys.exit('patch_android: applicationId اتغير!')
s = sub(s, 'android {', '''android {
    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("KEYSTORE_PATH"))
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
        }
    }
    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }''')
s = sub(s, 'signingConfig = signingConfigs.getByName("debug")', '''signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false''')
s = sub(s, 'minSdk = flutter.minSdkVersion', 'minSdk = maxOf(24, flutter.minSdkVersion)')
s = sub(s, 'compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true')
s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
g.write_text(s, encoding='utf-8')

m = root / 'src/main/AndroidManifest.xml'
s = m.read_text(encoding='utf-8')
perms = ''.join(f'<uses-permission android:name="android.permission.{p}"/>\n    ' for p in
                ['INTERNET', 'CAMERA', 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED', 'VIBRATE'])
s = sub(s, '<application', perms +
        '<uses-feature android:name="android.hardware.camera" android:required="false"/>\n    '
        '<uses-feature android:name="android.hardware.camera.flash" android:required="false"/>\n    '
        '<application\n        android:fullBackupContent="@xml/backup_rules"\n        android:dataExtractionRules="@xml/extraction_rules"')
s = sub(s, 'android:label="gymlog"', 'android:label="جيم لوج"')
p = 'com.dexterous.flutterlocalnotifications.'
actions = ''.join(f'                <action android:name="{a}"/>\n' for a in
                  ['android.intent.action.BOOT_COMPLETED', 'android.intent.action.MY_PACKAGE_REPLACED',
                   'android.intent.action.QUICKBOOT_POWERON', 'com.htc.intent.action.QUICKBOOT_POWERON'])
s = sub(s, '</application>',
        f'    <receiver android:exported="false" android:name="{p}ScheduledNotificationReceiver"/>\n'
        f'        <receiver android:exported="false" android:name="{p}ScheduledNotificationBootReceiver">\n'
        f'            <intent-filter>\n{actions}            </intent-filter>\n        </receiver>\n    </application>')
m.write_text(s, encoding='utf-8')

# النموذج (2.5GB) خارج النسخ الاحتياطي، وإلا يتجاوز الحصة فلا تُنسخ بيانات المستخدم أصلًا.
x = root / 'src/main/res/xml'
x.mkdir(parents=True, exist_ok=True)
ex = '<exclude domain="file" path="models/"/>'
(x / 'backup_rules.xml').write_text(f'<?xml version="1.0" encoding="utf-8"?>\n<full-backup-content>{ex}</full-backup-content>\n')
(x / 'extraction_rules.xml').write_text(f'<?xml version="1.0" encoding="utf-8"?>\n<data-extraction-rules><cloud-backup>{ex}</cloud-backup><device-transfer>{ex}</device-transfer></data-extraction-rules>\n')
print('android patched')
