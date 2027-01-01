"""Package only an actual Release-iphoneos .app produced by Xcode."""
from pathlib import Path
import plistlib
import sys
import zipfile

def verify(test, detail):
    if not test:
        raise RuntimeError(detail)

def manifest(bundle):
    info = plistlib.loads((bundle / "Info.plist").read_bytes())
    name = info["CFBundleExecutable"]
    binary = bundle / name
    verify(binary.is_file() and binary.stat().st_mode & 0o111, f"Not executable: {binary}")
    verify(info["CFBundleSupportedPlatforms"] == ["iPhoneOS"], f"Device build required: {bundle}")
    return info

def main():
    root = Path(sys.argv[1]).resolve()
    out = Path(sys.argv[2]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    plugin = root / "PlugIns" / "DingBoBroadcast.appex"
    host, child = manifest(root), manifest(plugin)
    verify(host["CFBundleIdentifier"] == sys.argv[3], "Unexpected iOS bundle ID")
    verify(child["CFBundleIdentifier"] == sys.argv[3]+".broadcast", "Invalid extension bundle ID")
    for key in ("CFBundleVersion", "CFBundleShortVersionString"):
        verify(host[key] == child[key], "Host and extension versions differ")
    config = child["NSExtension"]
    verify(config["NSExtensionPointIdentifier"] == "com.apple.broadcast-services-upload", "Missing ReplayKit extension point")
    verify(config["RPBroadcastProcessMode"] == "RPBroadcastProcessModeSampleBuffer", "Wrong broadcast mode")
    verify(config["NSExtensionPrincipalClass"] == "DingBoBroadcast.SampleHandler", "Unexpected sample handler")
    verify((root/"DingBo.wav").is_file() and (plugin/"DingBo.wav").is_file(), "Missing alarm sound")
    files = [p for p in sorted(root.rglob("*")) if p.is_file()]
    verify(not any("_CodeSignature" in p.parts or p.name == "embedded.mobileprovision" for p in files), "Expected an unsigned app")
    version = host["CFBundleShortVersionString"]
    name = out / f"DingBo-iOS-{version}-unsigned.ipa"
    with zipfile.ZipFile(name, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            archive.write(path, "Payload/DingBo.app/" + path.relative_to(root).as_posix())
    with zipfile.ZipFile(name) as archive:
        verify(archive.testzip() is None, "Invalid IPA archive")
        verify("Payload/DingBo.app/PlugIns/DingBoBroadcast.appex/DingBoBroadcast" in archive.namelist(), "Broadcast target missing")
    details = (f"未签名安装包  {name.name}\n主应用  {host['CFBundleIdentifier']}\n"
               f"屏幕直播扩展  {child['CFBundleIdentifier']}\n"
               "签名时保留 PlugIns/DingBoBroadcast.appex，并使用同一开发团队分别签名。\n"
               "安装后请确认屏幕录制菜单有「盯播识别」。\n")
    (out/"Signing.txt").write_text(details, encoding="utf-8")
    print(details)

if __name__ == "__main__":
    main()
