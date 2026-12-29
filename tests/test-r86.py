import os
import runpy
import subprocess
import tempfile
import unittest
from pathlib import Path

verify = runpy.run_path("post_process/check-boot.py")["verify"]
UUID = "12345678-1234-1234-1234-123456789abc"
MENU = rf"""default=0
[0]
kernel=\EFI\BOOT\BOOTAA64.EFI
initrd=\nura\initramfs.img
cmdline=root=UUID={UUID} dtb=\nura\sm8550-meizu-20.dtb nura.boot=1 nura.entry=0 init=/usr/lib/systemd/systemd
[1]
kernel=\EFI\BOOT\BOOTAA64.EFI
cmdline=
"""


class Candidate(unittest.TestCase):
    def test_boot(self):
        verify(MENU, UUID)
        for bad in (MENU.replace(UUID, UUID[::-1]), MENU.replace("root=", "root=/dev/sda22 root="),
                    MENU.replace("initrd=", "ignored="), MENU.replace("dtb=", "wrong="),
                    MENU.replace("default=0", "default=1"), MENU + "initrd=extra\n"):
            with self.assertRaises((KeyError, ValueError)):
                verify(bad, UUID)

    def test_audio(self):
        route = Path("system_files/usr/lib/meizu20/meizu-audio-route.sh").read_text()
        ucm = Path("system_files/usr/share/alsa/ucm2/Qualcomm/sm8550/HiFi.conf").read_text()
        self.assertNotIn("AMP Enable Switch", ucm)
        self.assertNotIn("DACPCM Source", ucm)
        for line in route.splitlines():
            if "DACPCM Source" in line:
                self.assertRegex(line, r"DSP_TX1|Source. 3$")
        # Run only against stand-ins. No ALSA, runtime files or physical audio.
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)
            for cmd in ("amixer", "aplay", "touch"):
                mock = path / cmd
                mock.write_text("""#!/bin/bash
echo "$*" >> "$LOG"
case "$*" in
    *cget*DACPCM*) echo ': values=3' ;;
    *cget*CSPL_STATE*) echo ': values=0x00,0x00,0x00,0x00' ;;
    *cget*SPK*SELECTED*) echo ': values=0x00,0x00,0x25,0x7f' ;;
    *cget*RCV*SELECTED*) echo ": values=$RCV" ;;
esac
""")
                mock.chmod(0o755)
            for good in (False, True):
                log = path / str(good)
                result = subprocess.run(["/bin/bash", "-c", route], capture_output=True,
                                        env=dict(PATH=tmp + ":/usr/bin", LOG=str(log),
                                                 RCV="0x00,0x00,0x21,0xb2" if good else "0"))
                self.assertEqual(result.returncode == 0, good, result.stderr)
                lines = log.read_text().splitlines()
                self.assertEqual("/run/meizu-audio/verified" in lines, good)
                if not good:
                    for amp, line in zip(("SPK", "RCV"), lines[-2:]):
                        self.assertIn(f"{amp} AMP Enable Switch off", line)


if __name__ == "__main__":
    unittest.main()
