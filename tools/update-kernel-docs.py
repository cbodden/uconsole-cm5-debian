#!/usr/bin/env python3
"""Regenerate the kernel-version-dependent parts of the docs.

Each generated part sits between markers that render invisibly in Markdown:

    <!-- auto:NAME [key=value ...] -->
    ...generated, don't edit by hand...
    <!-- /auto:NAME -->

Blocks:
  kernel-update   docs/INSTALL.md: "Current kernel update" through the end of "Updating the kernel"
  kernel-line     README / forum post: the "Kernel updates" line; needs link=<url of the INSTALL section>
  kernel-heading  SOURCES.md: the kernel heading and "Base" line
  kernel-configs  SOURCES.md: the list of released kernel configs (from kernel/config-*-uconsole)

Inputs: --krel (the current kernel update, e.g. 7.3.9-uconsole) and docs/images.txt (current images and the
kernel each ships). Used by the kernel-release workflow; also fine to run by hand.

  tools/update-kernel-docs.py --krel 7.3.9-uconsole README.md docs/INSTALL.md SOURCES.md
  tools/update-kernel-docs.py --krel 7.3.9-uconsole --check ...   # exit 1 if anything would change
"""
import argparse
import os
import re
import sys

REPO = "cbodden/uconsole-cm5-debian"
REL = f"https://github.com/{REPO}/releases"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KREL_RE = re.compile(r"^(\d+)\.(\d+)\.(\d+)-uconsole$")


def ver(krel):
    m = KREL_RE.match(krel)
    if not m:
        sys.exit(f"not a kernel release name: {krel!r} (want e.g. 7.3.9-uconsole)")
    return tuple(int(x) for x in m.groups())


def short(krel):
    return krel[: -len("-uconsole")]


def join_and(items):
    items = list(items)
    if len(items) <= 1:
        return "".join(items)
    return ", ".join(items[:-1]) + " and " + items[-1]


def read_images(path):
    imgs = []
    for line in open(path):
        line = line.split("#", 1)[0].strip()
        if line:
            name, krel = line.split()
            ver(krel)
            imgs.append((name, krel))
    if not imgs:
        sys.exit(f"{path}: no images listed")
    return imgs


def block_kernel_update(k, imgs, attrs):
    v = short(k)
    need = [(n, kr) for n, kr in imgs if ver(kr) < ver(k)]
    have = [n for n, kr in imgs if ver(kr) >= ver(k)]
    applies = []
    if need:
        applies.append("It's for " + join_and(f"{n} installs (which ship {short(kr)})" for n, kr in need) + ".")
    if have:
        applies.append(join_and(have) + (" already ship" if len(have) > 1 else " already ships")
                       + f" {v} or newer, so you don't need it there.")
    if not need:
        applies = ["All current images already ship it."]
    dl = f"{REL}/download/kernel-{k}"
    return f"""**Current kernel update:** [kernel-{k}]({REL}/tag/kernel-{k}). {" ".join(applies)}

```sh
# once, on images up to v3: the kexec tool for the one-time test boot
sudo apt-get update && sudo apt-get install -y kexec-tools

cd /var/tmp
wget {dl}/kernel-{k}.tar.xz
wget {dl}/kernel-{k}.tar.xz.sha256
sha256sum -c kernel-{k}.tar.xz.sha256

# images up to v3 don't have the tool yet; take it from the package
sudo tar -xJf kernel-{k}.tar.xz -C / ./usr/local/sbin/uconsole-kernel-install

sudo uconsole-kernel-install install kernel-{k}.tar.xz   # copies files; the boot menu is unchanged
sudo uconsole-kernel-install try {k}                     # reboots into {v} ONCE
```

After `try`, the uConsole restarts straight into {v}, without going through the bootloader. Log in and check it:
- `uname -r` shows `{k}`
- the screen and brightness keys work, and so does Wi-Fi
- the hardware you use works (GPS, SDR and so on)

If anything is wrong, or it doesn't come back, power it off and on: it boots the old kernel, as nothing has changed yet. If it works, make it the default:

```sh
sudo uconsole-kernel-install default {k}   # the old kernel stays as the second boot entry
sudo reboot                                # a normal boot, now on {v}
sudo uconsole-kernel-install list          # shows what's installed, running, default and fallback
```

You can only pick the second boot entry with a serial console, or by editing `/boot/extlinux/extlinux.conf` from another system. Never skip the `try` step. `uconsole-kernel-install remove <version>` deletes an old kernel once it's no longer in the boot menu."""


def block_kernel_line(k, imgs, attrs):
    if "link" not in attrs:
        sys.exit("kernel-line needs link=<url of the INSTALL section>")
    ships = join_and(f"{n} ships {short(kr)}" for n, kr in imgs)
    return (f"**Kernel updates:** newer kernels install on a running uConsole without reflashing. You test-boot each one "
            f"once before it becomes the default. The current update is **{short(k)}** ({ships}); "
            f"see [Updating the kernel]({attrs['link']}).")


def roles(imgs, k):
    """{krel: [role, ...]} for every kernel an image ships, plus the current update; newest first."""
    r = {}
    for n, kr in imgs:
        r.setdefault(kr, []).append(f"{n} image")
    r.setdefault(k, []).append(f"release `kernel-{k}`")
    return sorted(r.items(), key=lambda x: ver(x[0]), reverse=True)


def block_kernel_heading(k, imgs, attrs):
    rs = roles(imgs, k)
    head = "## Linux kernel: " + join_and(f"{kr} ({', '.join(x)})" for kr, x in rs)
    major = ver(k)[0]
    base = ("- **Base:** Linux " + join_and(f"**{short(kr)}**" for kr, _ in rs)
            + f" from kernel.org (`https://cdn.kernel.org/pub/linux/kernel/v{major}.x/linux-<version>.tar.xz`), "
            "with the patches and config fragment in [`kernel/`](kernel/).")
    return head + "\n\n" + base


def block_kernel_configs(k, imgs, attrs):
    kdir = os.path.join(ROOT, "kernel")
    cfgs = [f for f in os.listdir(kdir) if re.fullmatch(r"config-\d+\.\d+\.\d+-uconsole", f)]
    if f"config-{k}" not in cfgs:
        sys.exit(f"kernel/config-{k} is missing; add the released kernel's full .config first")
    cfgs.sort(key=lambda f: ver(f[len("config-"):]))
    return "**Released kernel configs** (the complete `.config` of each): " + ", ".join(f"`{c}`" for c in cfgs) + "."


BLOCKS = {
    "kernel-update": block_kernel_update,
    "kernel-line": block_kernel_line,
    "kernel-heading": block_kernel_heading,
    "kernel-configs": block_kernel_configs,
}
MARK = re.compile(r"<!-- auto:([a-z-]+)((?: [a-z]+=\S+)*) -->\n(.*?)\n<!-- /auto:\1 -->", re.S)


def render(text, k, imgs):
    def sub(m):
        name, attr_s = m.group(1), m.group(2)
        if name not in BLOCKS:
            sys.exit(f"unknown block auto:{name}")
        attrs = dict(a.split("=", 1) for a in attr_s.split())
        return f"<!-- auto:{name}{attr_s} -->\n{BLOCKS[name](k, imgs, attrs)}\n<!-- /auto:{name} -->"
    return MARK.subn(sub, text)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--krel", required=True, help="current kernel update, e.g. 7.3.9-uconsole")
    ap.add_argument("--images", default=os.path.join(ROOT, "docs", "images.txt"))
    ap.add_argument("--check", action="store_true", help="exit 1 if a file would change")
    ap.add_argument("files", nargs="+")
    a = ap.parse_args()
    ver(a.krel)
    imgs = read_images(a.images)
    changed = False
    for p in a.files:
        old = open(p).read()
        new, n = render(old, a.krel, imgs)
        if n == 0:
            sys.exit(f"{p}: no <!-- auto:... --> blocks")
        if new != old:
            changed = True
            if not a.check:
                open(p, "w").write(new)
        print(f"{p}: {n} block(s), {'changed' if new != old else 'unchanged'}")
    sys.exit(1 if (a.check and changed) else 0)


if __name__ == "__main__":
    main()
