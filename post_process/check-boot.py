"""Validate Mu's two entries, including an unmodified built-in rescue path."""
import configparser
import sys
import uuid
from pathlib import Path


def verify(text, root):
    config = configparser.ConfigParser(interpolation=None)
    config.read_string("[menu]\n" + text)
    if config.sections() != ["menu", "0", "1"] or config["menu"]["default"] != "0":
        raise ValueError("unexpected Mu boot menu")
    main, rescue = config["0"], config["1"]
    for entry in (main, rescue):
        if entry["kernel"] != r"\EFI\BOOT\BOOTAA64.EFI":
            raise ValueError("wrong EFI path")
    if rescue["cmdline"] or "initrd" in rescue:
        raise ValueError("rescue must use built-in command line and Mu DTB")
    if main["initrd"] != r"\nura\initramfs.img":
        raise ValueError("wrong initrd path")
    args = main["cmdline"].split()
    for wanted in ("root=UUID=" + str(uuid.UUID(root)), r"dtb=\nura\sm8550-meizu-20.dtb",
                   "nura.boot=1", "nura.entry=0", "init=/usr/lib/systemd/systemd"):
        prefix = wanted.split("=")[0] + "="
        if [arg for arg in args if arg.startswith(prefix)] != [wanted]:
            raise ValueError(f"missing or conflicting {wanted}")


if __name__ == "__main__":
    verify(Path(sys.argv[1]).read_text(), sys.argv[2])
