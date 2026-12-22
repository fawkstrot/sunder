from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
master = Image.open(ROOT / "assets/branding/Sunder-master.png").convert("RGBA")
brand = ROOT / "addon/Sunder/Media/Brand"
brand.mkdir(exist_ok=True)

# Trace the outer bevel on the original artwork. A brightness cutoff would
# punch holes through the charcoal and keep the amber glow outside the shield.
SHIELD = [
    (632, 34), (828, 157), (835, 161), (963, 170), (970, 174),
    (1014, 270), (1098, 290), (1105, 296), (1125, 467), (1122, 473),
    (1073, 507), (1069, 515), (1021, 727), (1013, 734), (1018, 741),
    (994, 878), (990, 884), (880, 977), (870, 982), (867, 990),
    (625, 1201), (620, 1203), (614, 1199), (396, 1004), (393, 996),
    (384, 992), (253, 884), (249, 875), (221, 715), (224, 710),
    (218, 702), (177, 515), (173, 509), (124, 473), (123, 466),
    (145, 300), (149, 292), (155, 289), (238, 269), (283, 173),
    (289, 168), (419, 157), (427, 153), (623, 36),
]


def settings_mask(size):
    if master.size != (1254, 1254):
        raise ValueError("Retrace the shield outline for the new master dimensions.")
    alpha = Image.new("L", master.size)
    ImageDraw.Draw(alpha).polygon(SHIELD, fill=255)
    return alpha.resize(size, Image.Resampling.LANCZOS)


for size, name in [(256, "SunderIcon"), (64, "SunderMinimap"), (512, "SunderSettings")]:
    icon = master.resize((size, size), Image.Resampling.LANCZOS)
    if name == "SunderSettings":
        icon.putalpha(settings_mask(icon.size))
    icon.save(brand / (name + ".tga"), compression=None)

master.resize((512, 512), Image.Resampling.LANCZOS).save(ROOT / "assets/branding/Sunder-project-icon.png")
master.resize((256, 256), Image.Resampling.LANCZOS).save(ROOT / "addon/Sunder/Media/Icon.tga", compression=None)
print("Rebuilt Sunder texture derivatives from the preserved master.")
