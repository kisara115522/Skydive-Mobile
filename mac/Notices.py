"""Package copyright notices from the locked build environment."""
from importlib.metadata import distributions
from pathlib import Path
import sys
import sysconfig

target = Path(sys.argv[1])
seen = set()
with target.open("w",encoding="utf-8") as out:
    print("Skydive Mobile · third-party software notices\n",file=out)
    license_path = Path(sysconfig.get_path("stdlib")) / "LICENSE.txt"
    if license_path.is_file():
        print("Python", sys.version.split()[0], license_path.read_text(), sep="\n",file=out)
    for dist in sorted(distributions(), key=lambda d:d.name.lower()):
        print("\n",dist.name, dist.version, file=out)
        for item in dist.files or []:
            if item.name.lower().startswith(("license", "licence", "copying", "notice")):
                path = Path(dist.locate_file(item))
                if path.is_file() and path.suffix not in (".py",".pyc"):
                    text = path.read_text(errors="replace")
                    if text not in seen:
                        print(text, file=out)
                        seen.add(text)
        if dist.name=="sounddevice":
            for item in dist.files or []:
                if "portaudio-binaries/README.md" in str(item):
                    print(Path(dist.locate_file(item)).read_text(),file=out)
    print("PortAudio · https://www.portaudio.com/license.html",file=out)
