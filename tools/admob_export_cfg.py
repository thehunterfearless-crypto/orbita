"""Genera addons/AdmobPlugin/android_export.cfg (App ID que va al AndroidManifest) a partir de config/ads.cfg."""
import configparser, pathlib, sys

root = pathlib.Path(__file__).resolve().parent.parent
cp = configparser.ConfigParser(inline_comment_prefixes=(";",))
cp.read(root / "config/ads.cfg", encoding="utf-8")
is_real = cp.get("ads", "is_real").strip().lower() == "true"
test_id = cp.get("test", "app_id").strip()
real_id = cp.get("real", "app_id").strip()
if is_real and real_id in ('""', ""):
    sys.exit("config/ads.cfg: is_real=true pero falta [real] app_id")
out = root / "addons/AdmobPlugin/android_export.cfg"
out.write_text(f"[General]\n\nis_real={'true' if is_real else 'false'}\n\n[Debug]\n\napp_id={test_id}\n\n[Release]\n\napp_id={real_id if real_id else chr(34)*2}\n", encoding="utf-8")
print(out.read_text())
