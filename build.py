#!/usr/bin/env python3
"""Build AAProdigy.

  python build.py package    build/pkg: the app folder as it sits on the unit
  python build.py package 3.0   build/pkg-3.0: the same for an IHU 3.0 only, with what app-3.0.conf adds: the service that starts with the car
  python build.py test       build/ihu/test.exe: the program for the test of the driver display's map
  python build.py car <XX>   the same, then build/car: a VBF for a USB stick. XX = version letters,
                             higher than those of any VBF installed with the car's own update before (Homebrew ignores them)
  python build.py car <XX> 3.0  that of build/pkg-3.0, in build/car-3.0

Needs Python 3.9 or later and `pip install ziglang`."""
import glob
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "ihu"))
import manifest  # noqa: E402
import toolchain  # noqa: E402

SDK, OUT, SRC, CORE, BR = (os.path.join(HERE, *p) for p in (("ihu", "openihu"), ("build",), ("src",), ("core",), ("third_party", "bearssl")))
CONF = manifest.read_conf(os.path.join(HERE, "app.conf"))
priority = os.environ.get("RADIO_LAB_AUDIO_PRIORITY", CONF["AudioPriority"])
if priority not in ("2", "3"):
    sys.exit("RADIO_LAB_AUDIO_PRIORITY must be 2 (navigation) or 3 (telephone)")
CONF["AudioPriority"] = priority
category = os.environ.get("RADIO_LAB_CATEGORY", CONF["Category"])
if category not in ("0", "1", "2", "3"):
    sys.exit("RADIO_LAB_CATEGORY must be 0 (navigation), 1 (media), 2 (telephone) or 3 (other)")
CONF["Category"] = category
SERVICE = "AAProdigyService.exe"
# BearSSL without anything of the operating system: the random numbers come from src/session.c, and there is no clock
BR_FLAGS = "-w -DBR_USE_WIN32_RAND=0 -DBR_USE_WIN32_TIME=0 -DBR_USE_UNIX_TIME=0 -DBR_USE_URANDOM=0 -DBR_USE_GETENTROPY=0 -DBR_LE_UNALIGNED=0 -DBR_BE_UNALIGNED=0".split()

# FFmpeg's H.264 decoder: of FFmpeg only what is needed for it, and ihu/h264 in place of the rest
FF, FF_PORT = os.path.join(HERE, "third_party", "ffmpeg"), os.path.join(HERE, "ihu", "h264")
FF_FLAGS = "-w -std=c11 -fno-math-errno -fbuiltin -ffunction-sections -fdata-sections -DHAVE_AV_CONFIG_H".split()
FF_C = "cabac golomb h2645_parse h2645_vui h2645data h264_cabac h264_cavlc h264_direct h264_loopfilter h264_mb h264_parse h264_picture h264_ps h264_refs h264_slice " \
       "h264chroma h264data h264dec h264dsp h264idct h264pred h264qpel mathtables refstruct startcode vlc videodsp".split()
FF_ARM = "h264chroma_init_arm.c h264cmc_neon.S h264dsp_init_arm.c h264dsp_neon.S h264idct_neon.S h264pred_init_arm.c h264pred_neon.S h264qpel_init_arm.c " \
         "h264qpel_neon.S hpeldsp_neon.S videodsp_armv5te.S videodsp_init_arm.c videodsp_init_armv5te.c".split()


def ffmpeg_sources(arm):
    lib = os.path.join(FF, "libavcodec")
    f = [os.path.join(lib, n + ".c") for n in FF_C] + [os.path.join(FF, "libavutil", n) for n in ("log2_tab.c", "reverse.c")] + [os.path.join(FF_PORT, "h264.c")]
    return f + ([os.path.join(lib, "arm", n) for n in FF_ARM] + [os.path.join(FF_PORT, "arm.S")] if arm else [])


def compile_all(jobs):
    """[(command, source, object, theirs)]: several at a time, if older than any source"""
    own = [f for d in ("src", "ihu", "core") for f in glob.glob(os.path.join(HERE, d, "**", "*.*"), recursive=True) if f.endswith((".h", ".py", ".spec", ".imports"))]
    build = max(os.path.getmtime(f) for f in glob.glob(os.path.join(HERE, "ihu", "*.py")) + glob.glob(os.path.join(FF_PORT, "**", "*.h"), recursive=True) + [__file__])
    newest = max(max(map(os.path.getmtime, own)), build, os.path.getmtime(os.path.join(HERE, "app.conf")))
    todo = [j for j in jobs if not os.path.isfile(j[2]) or os.path.getmtime(j[2]) < max(build if j[3] else newest, os.path.getmtime(j[1]))]
    print("compiling %d of %d files" % (len(todo), len(jobs)))

    def one(j):
        r = subprocess.run(j[0] + ["-c", "-o", j[2], j[1]], capture_output=True, text=True)
        return r.returncode, os.path.basename(j[1]) + "\n" + r.stderr.strip() if r.stderr.strip() else ""
    with ThreadPoolExecutor(min(8, os.cpu_count() or 4)) as pool:
        results = list(pool.map(one, todo))
    for code, text in results:
        if text: print(text)
    if any(code for code, _ in results): sys.exit("FAILED")


def program(test=False):
    """test: with the stand-ins of tests/cluster_stub.c for the driver display's decoder and surface"""
    out = os.path.join(OUT, "ihu")
    for d in ("br", "ff"): os.makedirs(os.path.join(out, d), exist_ok=True)
    tc = toolchain.Ihu(SDK, out)
    tc.imports("coredll", [os.path.join(SDK, "spec", "coredll.spec"), os.path.join(HERE, "ihu", "coredll_auto.spec")])
    tc.cxx_imports("qt", os.path.join(SRC, "qt.imports"))
    tc.cflags.append("-ffile-prefix-map=%s=." % HERE)      # no path of this PC in the program
    inc = ["-I", os.path.join(HERE, "ihu", "libc"), "-I", CORE, "-I", os.path.join(BR, "inc")]
    tc.cflags.append("-Wframe-larger-than=3900")           # see touch_stack in src/session.c: such functions run on threads that have touched their stack
    names = ['-DAPP_VERSION="%s"' % CONF["VersionName"]]
    obj = lambda f, *d: os.path.join(out, *d, os.path.splitext(os.path.basename(f))[0] + ".o")
    jobs = [(tc.cc + tc.cflags + BR_FLAGS + inc + ["-I", os.path.join(BR, "src")], f, obj(f, "br"), True) for f in sorted(glob.glob(os.path.join(BR, "src", "**", "*.c"), recursive=True))]
    ff = tc.cc + tc.cflags + FF_FLAGS + ["-mfpu=neon", "-I", FF_PORT, "-I", os.path.join(FF_PORT, "libc"), "-I", FF]
    jobs += [(ff, f, obj(f, "ff"), not f.startswith(FF_PORT)) for f in ffmpeg_sources(True)]
    jobs += [(tc.cc + tc.cflags + inc + ["-Wall", "-Wextra"], f, obj(f), False) for f in sorted(glob.glob(os.path.join(CORE, "*.c")))]
    vector = lambda f: ["-mfpu=neon"] if os.path.basename(f) == "convert.c" else []
    jobs += [(tc.cc + tc.cflags + vector(f) + inc + names + ["-Wall", "-Wextra"], f, obj(f), False) for f in sorted(glob.glob(os.path.join(SRC, "*.c")))]
    jobs += [(tc.cxx + tc.cflags + tc.cxxflags + inc + names + ["-Wall"], f, obj(f), False) for f in sorted(glob.glob(os.path.join(SRC, "*.cpp")))]
    if test:
        jobs = [j for j in jobs if os.path.basename(j[1]) not in ("clusterdec.c", "clusterout.c")]
        stub = os.path.join(HERE, "tests", "cluster_stub.c")
        jobs.append((tc.cc + tc.cflags + inc + ["-I", SRC, "-Wall", "-Wextra"], stub, obj(stub), False))
    if test:
        compile_all(jobs)
        return tc.link("test.exe", [j[2] for j in jobs], ["coredll", "qt"])
    # the service: one file of its own, and the core's small helpers
    mine = [(tc.cc + tc.cflags + inc + names + ["-Wall", "-Wextra"], os.path.join(HERE, "service", "service.c"), obj("service.c", "service"), False)]
    os.makedirs(os.path.join(out, "service"), exist_ok=True)
    compile_all(jobs + mine)
    service = tc.link(SERVICE, [mine[0][2], obj(os.path.join(CORE, "util.c"))], ["coredll"])
    return tc.link(CONF["ViewProcess"], [j[2] for j in jobs], ["coredll", "qt"]), service


def package(old=False):
    """old: for an IHU 3.0"""
    exe, service = program()
    conf = dict(CONF, **manifest.read_conf(os.path.join(HERE, "app-3.0.conf"))) if old else CONF
    pkg = os.path.join(OUT, "pkg-3.0" if old else "pkg")
    shutil.rmtree(pkg, ignore_errors=True)
    shutil.copytree(os.path.join(HERE, "qml"), os.path.join(pkg, "qml"))
    for f in glob.glob(os.path.join(HERE, "assets", "*.png")) + [exe] + [service] * old + [os.path.join(HERE, "LICENSE"), os.path.join(HERE, "THIRD-PARTY.md")]:
        shutil.copy(f, pkg)
    for f in ("default-cert.pem", "default-key.pem"):    # the built-in head unit identity (aasdk's public pair), so the app works with nothing from the user
        shutil.copy(os.path.join(HERE, "assets", f), pkg)
    manifest.write_manifest(conf, os.path.join(pkg, "ManifestFile.ini"))
    print("package folder %s (%d kB)" % (pkg, sum(os.path.getsize(os.path.join(r, f)) for r, _, fs in os.walk(pkg) for f in fs) // 1024))
    return pkg


def car(letters, old=False):
    pkg, out = package(old), os.path.join(OUT, "car-3.0" if old else "car")
    lzss = os.path.join(OUT, "lzss.exe" if os.name == "nt" else "lzss")
    subprocess.check_call(toolchain.zig("cc") + ["-O2", "-w", "-o", lzss, os.path.join(HERE, "tools", "lzss.c")])
    shutil.rmtree(out, ignore_errors=True)
    subprocess.check_call([sys.executable, os.path.join(HERE, "tools", "deploy-vbf.py"), "pack", pkg, out, "--lzss", lzss,
                           "--sw-version", letters, "--app-version", CONF["VersionName"]])


if __name__ == "__main__":
    a = sys.argv[1:]
    old = a[-1:] == ["3.0"]
    if old: a.pop()
    if a == ["package"]: package(old)
    elif a == ["test"] and not old: program(True)
    elif len(a) == 2 and a[0] == "car": car(a[1], old)
    else: sys.exit(__doc__)
