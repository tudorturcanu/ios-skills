#!/usr/bin/env python3
"""Check a built .app or .ipa for missing privacy declarations. Read-only; needs Xcode tools (macOS).

For the app and each embedded framework and extension it compares what the binary references
(imported symbols, Objective-C selectors and class names) with that bundle's privacy manifest,
and compares permission APIs with the Info.plist usage strings. References are not proof of
execution, and dynamic or obfuscated calls are invisible.
"""
import argparse
import json
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

# developer.apple.com/documentation/bundleresources/app-privacy-configuration, read 2026-12-29.
PREFIX = 'NSPrivacyAccessedAPICategory'
REASONS = {
    'FileTimestamp': {'DDA9.1', 'C617.1', '3B52.1', '0A2A.1'},
    'SystemBootTime': {'35F9.1', '8FFB.1', '3D61.1'},
    'DiskSpace': {'85F4.1', 'E174.1', '7D9E.1', 'B728.1'},
    'ActiveKeyboards': {'3EC4.1', '54BD.1'},
    'UserDefaults': {'CA92.1', '1C8F.1', 'C56D.1', 'AC6B.1'},
}
SDK_ONLY = {'0A2A.1', 'C56D.1'}
# Exact symbol (leading underscore removed) or selector. getattrlist* belongs to two categories.
REQUIRED = {
    'FileTimestamp': ['NSFileCreationDate', 'NSFileModificationDate', 'NSURLCreationDateKey',
                      'NSURLContentModificationDateKey', 'fileCreationDate', 'fileModificationDate', 'stat', 'fstat',
                      'fstatat', 'lstat', 'stat$INODE64', 'fstat$INODE64', 'lstat$INODE64'],
    'SystemBootTime': ['systemUptime', 'mach_absolute_time'],
    'DiskSpace': ['NSURLVolumeAvailableCapacityKey', 'NSURLVolumeAvailableCapacityForImportantUsageKey',
                  'NSURLVolumeAvailableCapacityForOpportunisticUsageKey', 'NSURLVolumeTotalCapacityKey',
                  'NSFileSystemFreeSize', 'NSFileSystemSize', 'statfs', 'statvfs', 'fstatfs', 'fstatvfs'],
    'ActiveKeyboards': ['activeInputModes'],
    'UserDefaults': ['OBJC_CLASS_$_NSUserDefaults'],
}
SHARED = ['getattrlist', 'fgetattrlist', 'getattrlistat', 'getattrlistbulk']
# (usage key, references that need it, certainty). "check": the binary alone cannot tell.
USAGE = [
    ('NSCameraUsageDescription', ['AVMediaTypeVideo'], 'check'),
    ('NSMicrophoneUsageDescription', ['AVMediaTypeAudio', 'requestRecordPermission:', 'requestRecordPermissionWithCompletionHandler:'], 'check'),
    ('NSLocationWhenInUseUsageDescription', ['requestWhenInUseAuthorization', 'requestAlwaysAuthorization'], 'required'),
    ('NSLocationAlwaysAndWhenInUseUsageDescription', ['requestAlwaysAuthorization'], 'required'),
    ('NSPhotoLibraryAddUsageDescription', ['UIImageWriteToSavedPhotosAlbum', 'UISaveVideoAtPathToSavedPhotosAlbum'], 'required'),
    ('NSPhotoLibraryAddUsageDescription', ['requestAuthorizationForAccessLevel:handler:'], 'check'),
    ('NSPhotoLibraryUsageDescription', ['OBJC_CLASS_$_PHAsset', 'OBJC_CLASS_$_PHAssetCollection'], 'check'),
    ('NSContactsUsageDescription', ['requestAccessForEntityType:completionHandler:+OBJC_CLASS_$_CNContactStore'], 'required'),
    ('NSFaceIDUsageDescription', ['evaluatePolicy:localizedReason:reply:'], 'required'),
    ('NSUserTrackingUsageDescription', ['requestTrackingAuthorizationWithCompletionHandler:'], 'required'),
    ('NSCalendarsFullAccessUsageDescription', ['requestFullAccessToEventsWithCompletion:'], 'required'),
    ('NSCalendarsWriteOnlyAccessUsageDescription', ['requestWriteOnlyAccessToEventsWithCompletion:'], 'required'),
    ('NSRemindersFullAccessUsageDescription', ['requestFullAccessToRemindersWithCompletion:'], 'required'),
    ('NSBluetoothAlwaysUsageDescription', ['OBJC_CLASS_$_CBCentralManager', 'OBJC_CLASS_$_CBPeripheralManager'], 'required'),
    ('NSMotionUsageDescription', ['OBJC_CLASS_$_CMMotionActivityManager', 'OBJC_CLASS_$_CMPedometer'], 'required'),
    ('NSSpeechRecognitionUsageDescription', ['OBJC_CLASS_$_SFSpeechRecognizer'], 'required'),
    ('NSAppleMusicUsageDescription', ['OBJC_CLASS_$_MPMediaLibrary'], 'check'),
    ('NSHealthShareUsageDescription', ['OBJC_CLASS_$_HKHealthStore'], 'check'),
    ('NSHealthUpdateUsageDescription', ['OBJC_CLASS_$_HKHealthStore'], 'check'),
    ('NFCReaderUsageDescription', ['OBJC_CLASS_$_NFCNDEFReaderSession', 'OBJC_CLASS_$_NFCTagReaderSession'], 'required'),
    ('NSHomeKitUsageDescription', ['OBJC_CLASS_$_HMHomeManager'], 'required'),
    ('NSLocalNetworkUsageDescription', ['OBJC_CLASS_$_NSNetServiceBrowser', 'nw_browser_create'], 'check'),
    ('NSSiriUsageDescription', ['requestSiriAuthorization:'], 'required'),
]


# Background mode -> references that would justify declaring it (guideline 2.5.4).
MODES = {
    'audio': ('AVAudio', 'AVPlayer', 'AVQueuePlayer', 'AudioQueue', 'AudioComponent', 'AudioUnit', 'MPMusicPlayer', 'AVSpeech', 'WKWebView'),
    'location': ('CLLocationManager', 'CLLocationUpdate', 'CLBackgroundActivity', 'CLMonitor'),
    'bluetooth-central': ('CBCentralManager',),
    'bluetooth-peripheral': ('CBPeripheralManager',),
    'voip': ('PKPushRegistry',),
}


def run(*command):
    return subprocess.run(command, capture_output=True, text=True, errors='replace', check=True).stdout


def references(binary):
    symbols = {line.strip().split()[-1] for line in run('xcrun', 'nm', '-u', str(binary)).splitlines() if line.strip()}
    found = {s[1:] if s.startswith('_') else s for s in symbols}
    for section in ('__objc_methname', '__objc_classname'):
        output = run('xcrun', 'otool', '-v', '-s', '__TEXT', section, str(binary))
        for line in output.splitlines():
            match = re.match(r'^[0-9a-f]{8,16}\s+(.*)$', line)
            if match:
                found.add(match[1])
    return found


def load_plist(path):
    with path.open('rb') as handle:
        return plistlib.load(handle)


def bundles(app):
    yield app
    for pattern in ('Frameworks/*.framework', 'PlugIns/*.appex', 'Extensions/*.appex', 'PlugIns/*.appex/Frameworks/*.framework',
                    'Watch/*.app'):
        yield from sorted(app.glob(pattern))


def audit(app):
    findings, scanned, all_refs = [], [], set()
    app_info = load_plist(app / 'Info.plist')

    def report(severity, bundle, item, message, evidence=None):
        findings.append({'severity': severity, 'bundle': bundle, 'item': item, 'message': message,
                         **({'evidence': sorted(evidence)[:6]} if evidence else {})})

    for bundle in bundles(app):
        name = str(bundle.relative_to(app)) if bundle != app else app.name
        info = load_plist(bundle / 'Info.plist') if (bundle / 'Info.plist').is_file() else {}
        binary = bundle / info.get('CFBundleExecutable', bundle.stem)
        if not binary.is_file():
            report('note', name, 'executable', 'No executable found; bundle not scanned')
            continue
        scanned.append(name)
        refs = references(binary)
        all_refs.update(refs)
        if bundle.suffix == '.appex':
            host = app_info.get('CFBundleIdentifier', '')
            if host and not str(info.get('CFBundleIdentifier', '')).startswith(host + '.'):
                report('error', name, 'CFBundleIdentifier', f'Extension identifier must start with "{host}."')
            rule = info.get('NSExtension', {}).get('NSExtensionAttributes', {}).get('NSExtensionActivationRule')
            if isinstance(rule, str) and 'TRUEPREDICATE' in rule:
                report('error', name, 'NSExtensionActivationRule', 'TRUEPREDICATE activation rules are rejected')
        if bundle != app:
            for key in ('CFBundleIdentifier', 'CFBundleShortVersionString', 'CFBundleVersion', 'MinimumOSVersion'):
                if not str(info.get(key, '')).strip() and not (key == 'MinimumOSVersion' and bundle.suffix != '.framework'):
                    report('error', name, key, 'Embedded bundle Info.plist lacks this key; upload validation rejects it')

        manifest, declared = bundle / 'PrivacyInfo.xcprivacy', {}
        if manifest.is_file():
            try:
                entries = load_plist(manifest).get('NSPrivacyAccessedAPITypes', [])
            except (ValueError, plistlib.InvalidFileException) as exc:
                report('error', name, 'PrivacyInfo.xcprivacy', f'Unreadable privacy manifest: {exc}')
                entries = []
            for entry in entries:
                category = str(entry.get('NSPrivacyAccessedAPIType', '')).replace(PREFIX, '')
                reasons = entry.get('NSPrivacyAccessedAPITypeReasons', [])
                declared[category] = reasons
                if category not in REASONS:
                    report('error', name, PREFIX + category, 'Unknown required reason API category')
                elif not isinstance(reasons, list) or not reasons:
                    report('error', name, PREFIX + category, 'No reason array declared')
                else:
                    for code in reasons:
                        if code not in REASONS[category]:
                            report('error', name, PREFIX + category, f'"{code}" is not an approved reason for this category')
                        elif code in SDK_ONLY and bundle == app:
                            report('error', name, PREFIX + category, f'"{code}" may only be declared by third-party SDKs')

        for category, needles in REQUIRED.items():
            used = refs & set(needles)
            if used and category not in declared:
                where = 'privacy manifest does not declare it' if manifest.is_file() else 'bundle has no PrivacyInfo.xcprivacy'
                report('error', name, PREFIX + category, f'Uses required reason API; {where}', used)
        shared = refs & set(SHARED)
        if shared and not {'FileTimestamp', 'DiskSpace'} & set(declared):
            report('check', name, 'getattrlist', 'Needs FileTimestamp or DiskSpace depending on the attributes read', shared)

        owner = info if bundle.suffix == '.appex' else app_info
        for key, needles, certainty in USAGE:
            used = set()
            for needle in needles:
                parts = needle.split('+')
                if all(p in refs for p in parts):
                    used.update(parts)
            if not used:
                continue
            value = owner.get(key)
            if value is None:
                severity = 'error' if certainty == 'required' else 'check'
                hint = '' if certainty == 'required' else ' Confirm the call path before calling it a defect.'
                report(severity, name, key, 'Referenced API needs this usage string and it is missing.' + hint, used)
            elif not str(value).strip():
                report('error', name, key, 'Usage string is empty', used)

    # TN3208: required for uploads built with the iOS 27 SDK or later.
    if not {'UILaunchScreen', 'UILaunchScreens', 'UILaunchStoryboardName'} & set(app_info):
        report('error', app.name, 'UILaunchScreen', 'No launch screen configuration (ITMS-90870 with the iOS 27 SDK)')
    main_binary = app / app_info.get('CFBundleExecutable', app.stem)
    # TN3187: built with the latest SDK after iOS 26, a UIKit app without scenes does not launch.
    if (main_binary.is_file() and 'UIApplicationSceneManifest' not in app_info
            and 'application:configurationForConnectingSceneSession:options:' not in references(main_binary)):
        report('check', app.name, 'UIApplicationSceneManifest',
               'No scene life cycle found; built with the iOS 27 SDK the app will not launch without it (TN3187)')
    if not any(key.startswith('CFBundleIcon') for key in app_info):
        report('error', app.name, 'CFBundleIcons', 'No app icon declared in Info.plist; upload validation rejects it')
    modes = app_info.get('UIBackgroundModes', [])
    if 'processing' in modes and not app_info.get('BGTaskSchedulerPermittedIdentifiers'):
        report('error', app.name, 'BGTaskSchedulerPermittedIdentifiers', 'Required with the processing background mode')
    elif any('BGTaskScheduler' in ref for ref in all_refs) and not app_info.get('BGTaskSchedulerPermittedIdentifiers'):
        report('error', app.name, 'BGTaskSchedulerPermittedIdentifiers', 'BGTaskScheduler is used; task registration fails without it')
    for mode in modes:
        needles = MODES.get(mode)
        if needles and not any(needle in ref for ref in all_refs for needle in needles):
            report('check', app.name, 'UIBackgroundModes', f'"{mode}" is declared but no API that needs it was found (guideline 2.5.4)')
    if app_info.get('NSAppTransportSecurity', {}).get('NSAllowsArbitraryLoads'):
        report('check', app.name, 'NSAllowsArbitraryLoads', 'App Transport Security is disabled; review may ask why')
    if 'ITSAppUsesNonExemptEncryption' not in app_info:
        report('note', app.name, 'ITSAppUsesNonExemptEncryption', 'Unset; App Store Connect will ask about export compliance')
    order = ['error', 'check', 'note']
    findings.sort(key=lambda f: (order.index(f['severity']), f['bundle'], f['item']))
    return {'scanned': scanned, 'findings': findings,
            'limitations': ['error = a declaration is missing or invalid for an API the binary references.',
                            'check = depends on arguments or call paths; verify with source or disassembly.',
                            'Does not check signing, entitlements, icon images, metadata, collected data types or guideline fit.']}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app', type=Path, help='A .app directory or .ipa file')
    args = parser.parse_args()
    try:
        if not shutil.which('xcrun'):
            raise ValueError('xcrun not found; this check needs Xcode command line tools')
        if args.app.suffix == '.ipa':
            with tempfile.TemporaryDirectory() as temp:
                with zipfile.ZipFile(args.app) as archive:
                    archive.extractall(temp)  # zipfile strips absolute and ".." path parts.
                apps = list(Path(temp).glob('Payload/*.app'))
                if len(apps) != 1:
                    raise ValueError('Expected exactly one Payload/*.app in the .ipa')
                result = audit(apps[0])
        else:
            result = audit(args.app.resolve())
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile, plistlib.InvalidFileException) as exc:
        print(json.dumps({'error': str(exc)}), file=sys.stderr)
        return 2
    print(json.dumps(result, indent=2))
    return 0


if __name__ == '__main__':
    sys.exit(main())
