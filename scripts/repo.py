#!/usr/bin/env python3
"""Build, test and release tasks for the Adiga repository, and installation of the Swift toolchain.

Runs on Windows, macOS and Linux with Python 3.8 or later, using only the standard library:

    python scripts/repo.py build [--output DIR] [--configuration debug|release]
    python scripts/repo.py test [--filter NAME]
    python scripts/repo.py release [--skip-build] [--skip-tests]
    python scripts/repo.py install-swift [--url URL] [--sha256 HASH] [--dry-run] [--installer-args ARGS]

On macOS and Linux use `python3` in place of `python`.

build    Builds every target with `swift build`, then copies the package's executable products and (on Windows) the Skia
         runtime DLLs to DIR: DIR/bin and DIR/runtime. DIR defaults to build/ in the repository root.
test     Runs `swift test`. On Windows it first adds the Swift Testing, XCTest and Swift runtime folders, and the Skia DLL
         folder, to PATH for the run, because the test runners fail to start without them.
release  Builds (unless --skip-build), tests (unless --skip-tests), then writes dist/adiga-<version>-<os>-<arch>.zip with
         the command-line tool, the runtime, the framework as a Swift package, the documentation and the legal notices, and
         a SHA-256 checksum in dist/SHA256SUMS.txt. The companion packages AdigaMaterial and AdigaCupertino are built and
         tested with the framework, and their compiled modules and libraries are in the bundle's framework/ folder.
install-swift
         Installs the Swift toolchain this repository builds with (Swift 6.4.x; the download is 6.4.2). Windows: downloads the official installer
         and runs it. macOS and Linux: needs --url, the package or tarball for your machine from swift.org, because this
         script does not know its exact address. Use --dry-run to print the steps without changing anything.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import platform
import re
import shutil
import stat
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.request
import zipfile
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterator

# The toolchain family this repository builds with. Any 6.4.x patch release is accepted (E17, decided by the user).
# SWIFT_VERSION is the exact build the installer downloads; the checks below use the family.
SWIFT_FAMILY = "6.4"
SWIFT_VERSION = "6.4.3"


def is_supported_swift(version_line: str) -> bool:
    """True for a line such as "Swift version 6.4.3 (...)": any 6.4.x patch release."""
    return re.search(rf"Swift version {re.escape(SWIFT_FAMILY)}\.\d+", version_line) is not None
IS_WINDOWS = sys.platform == "win32"
IS_MACOS = sys.platform == "darwin"
EXE = ".exe" if IS_WINDOWS else ""

REPOSITORY = Path(__file__).resolve().parent.parent
# The packages in Packages/ that ship with the framework: they are built, tested, cleaned and released with it.
COMPANION_PACKAGES = ["AdigaMaterial", "AdigaCupertino"]
SKIA_WINDOWS = REPOSITORY / "ThirdParty" / "skia" / "windows-shared"
SKIA_MACOS_BUNDLE = REPOSITORY / "ThirdParty" / "skia" / "CSkiaBinary.artifactbundle"


class ToolError(Exception):
    """A failed step. The message is shown to the user, and the tool exits with status 1."""


def log(tag: str, message: str) -> None:
    """Prints one progress line, prefixed with the command name, e.g. `[build] ...`."""
    print(f"[{tag}] {message}", flush=True)


@contextmanager
def step(tag: str, number: int, total: int, text: str) -> Iterator[None]:
    """Logs the start of a numbered step and how long it took, or that it failed."""
    log(tag, f"step {number}/{total}: {text} ...")
    started = time.monotonic()
    try:
        yield
    except Exception:
        log(tag, f"step {number}/{total} failed after {time.monotonic() - started:.1f}s")
        raise
    log(tag, f"step {number}/{total} done in {time.monotonic() - started:.1f}s")


# MARK: - Running programs

def child_environment(extra_folders: list[Path] | None = None) -> dict[str, str]:
    """The environment for a child program. On Windows the Skia DLL folder and any extra folders go first on PATH."""
    environment = dict(os.environ)
    if IS_WINDOWS:
        # Windows keeps PATH under any capitalisation, so use the key that exists.
        key = next((name for name in environment if name.upper() == "PATH"), "PATH")
        folders = [str(folder) for folder in (extra_folders or [])] + [str(SKIA_WINDOWS / "bin")]
        environment[key] = os.pathsep.join(folders + [environment.get(key, "")])
    return environment


def run(command: list[str], *, capture: bool = False, extra_folders: list[Path] | None = None,
        cwd: Path = REPOSITORY) -> str:
    """Runs `command`, returns its standard output when `capture` is set, and raises ToolError on failure."""
    try:
        result = subprocess.run(
            command, cwd=cwd, env=child_environment(extra_folders), text=True,
            stdout=subprocess.PIPE if capture else None, check=False)
    except FileNotFoundError as error:
        raise ToolError(f"{command[0]} was not found on PATH ({error})") from error
    if result.returncode != 0:
        raise ToolError(f"{' '.join(command)} failed (exit {result.returncode})")
    return (result.stdout or "").strip()


def swift(arguments: list[str], *, capture: bool = False, extra_folders: list[Path] | None = None,
          cwd: Path = REPOSITORY) -> str:
    return run(["swift", *arguments], capture=capture, extra_folders=extra_folders, cwd=cwd)


def companion_folders() -> list[Path]:
    """The folders of the companion packages (AdigaMaterial, AdigaCupertino), each with its own Package.swift."""
    return [REPOSITORY / "Packages" / name for name in COMPANION_PACKAGES]


def swift_bin_path(configuration: str) -> Path:
    return Path(swift(["build", "-c", configuration, "--show-bin-path"], capture=True))


def executable_products() -> list[str]:
    """The names of the package's executable products, from `swift package dump-package`."""
    package = json.loads(swift(["package", "dump-package"], capture=True))
    return [product["name"] for product in package.get("products", [])
            if "executable" in product.get("type", {})]


# MARK: - Files

def copy_file(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)


def copy_tree(source: Path, destination: Path) -> None:
    if destination.exists():
        shutil.rmtree(destination)
    shutil.copytree(source, destination, ignore=shutil.ignore_patterns("__pycache__", ".DS_Store"))


def copy_from_repository(names: list[str], folder: Path) -> None:
    for name in names:
        source = REPOSITORY / name
        if not source.exists():
            raise ToolError(f"missing {name}")
        destination = folder / name
        if source.is_dir():
            copy_tree(source, destination)
        else:
            copy_file(source, destination)


def skia_runtime_dlls() -> list[Path]:
    """The Skia files that programs need beside them at run time: the DLLs, and icudtl.dat, the ICU data that text
    layout reads (Skia looks for it next to the program). Only Windows has them."""
    if not IS_WINDOWS:
        return []
    folder = SKIA_WINDOWS / "bin"
    if not folder.is_dir():
        raise ToolError(f"missing {folder}")
    files = sorted(folder.glob("*.dll"))
    icu_data = folder / "icudtl.dat"
    if not icu_data.is_file():
        raise ToolError(f"missing {icu_data}; text layout needs the ICU data file")
    return files + [icu_data]


def platform_tag() -> str:
    system = {"win32": "windows", "darwin": "macos"}.get(sys.platform, "linux")
    machine = platform.machine().lower()
    arch = {"amd64": "x64", "x86_64": "x64", "arm64": "arm64", "aarch64": "arm64"}.get(machine, machine)
    return f"{system}-{arch}"


# MARK: - Toolchain folders for the Windows test runners

def swift_root_on_windows() -> Path:
    """The Swift installation folder (the one holding Toolchains, Platforms and Runtimes)."""
    found = shutil.which("swift")
    if found:
        # .../Swift/Toolchains/<version>/usr/bin/swift.exe
        candidate = Path(found).resolve().parents[4]
        if (candidate / "Platforms").is_dir():
            return candidate
    return Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "Swift"


def installed_family_folder(parent: Path) -> Path:
    """The installed folder for the 6.4 family in `parent`, whatever its patch number (6.4.3, 6.4.2, ...)."""
    matches = sorted(folder for folder in parent.glob(f"{SWIFT_FAMILY}.*") if folder.is_dir())
    if not matches:
        raise ToolError(f"no {SWIFT_FAMILY}.x folder under {parent}")
    return matches[-1]


def windows_test_folders() -> list[Path]:
    root = swift_root_on_windows()
    platform_folder = installed_family_folder(root / "Platforms")
    version = platform_folder.name
    library = platform_folder / "Windows.platform" / "Developer" / "Library"
    folders = [
        library / f"Testing-{version}" / "usr" / "bin64",
        library / f"XCTest-{version}" / "usr" / "bin64",
        installed_family_folder(root / "Runtimes") / "usr" / "bin",
    ]
    missing = [folder for folder in folders if not folder.is_dir()]
    if missing:
        raise ToolError("missing toolchain folders: " + ", ".join(str(folder) for folder in missing))
    return folders


# MARK: - Commands

def build(output: str | None, configuration: str) -> None:
    total = 4
    with step("build", 1, total, f"swift build -c {configuration} (compiling, this can take minutes)"):
        swift(["build", "-c", configuration])
        for folder in companion_folders():
            log("build", f"  building {folder.name} ({folder})")
            swift(["build", "-c", configuration], cwd=folder)

    destination = Path(output).resolve() if output else REPOSITORY / "build"
    bin_folder = destination / "bin"
    runtime_folder = destination / "runtime"
    bin_folder.mkdir(parents=True, exist_ok=True)
    runtime_folder.mkdir(parents=True, exist_ok=True)

    programs = []
    with step("build", 2, total, "reading the executable products"):
        built = swift_bin_path(configuration)
        products = executable_products()
        log("build", f"products: {', '.join(products)}")
    with step("build", 3, total, f"copying programs to {bin_folder}"):
        for name in products:
            source = built / f"{name}{EXE}"
            if source.exists():
                copy_file(source, bin_folder / source.name)
                programs.append(source.name)
                log("build", f"  copied {source.name}")
            else:
                log("build", f"  skipped {name}: no program was built")
    with step("build", 4, total, f"copying Skia runtime DLLs to {runtime_folder}"):
        dlls = skia_runtime_dlls()
        for dll in dlls:
            copy_file(dll, runtime_folder / dll.name)
        log("build", f"  copied {len(dlls)} DLLs" if dlls else "  no Skia DLLs on this platform")
    log("build", f"finished: {len(programs)} programs in {bin_folder}")


def test(filter_name: str | None) -> None:
    arguments = ["test"] + (["--filter", filter_name] if filter_name else [])
    with step("test", 1, 2, "checking the test runtime folders"):
        extra = windows_test_folders() if IS_WINDOWS else None
        if extra:
            for folder in extra:
                log("test", f"  on PATH for the run: {folder}")
    with step("test", 2, 2, "swift " + " ".join(arguments) + " (running the unit tests)"):
        swift(arguments, extra_folders=extra)
        for folder in companion_folders():
            log("test", f"  testing {folder.name} ({folder})")
            swift(arguments, extra_folders=extra, cwd=folder)
    log("test", "all tests passed")


def git_text(arguments: list[str], default: str) -> str:
    try:
        return run(["git", *arguments], capture=True) or default
    except ToolError:
        return default


def zip_folder(folder: Path, archive: Path) -> None:
    """Zips `folder` (with its name as the top folder), keeping the executable bit on Unix."""
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED) as zipped:
        for path in sorted(folder.rglob("*")):
            name = path.relative_to(folder.parent).as_posix()
            if path.is_dir():
                zipped.write(path, name)
                continue
            info = zipfile.ZipInfo.from_file(path, name)
            if not IS_WINDOWS:
                info.external_attr = (stat.S_IMODE(path.stat().st_mode) | stat.S_IFREG) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with path.open("rb") as source:
                zipped.writestr(info, source.read())


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


# MARK: - Prebuilt framework

# The Swift modules an app that imports Adiga needs. The tools, the tests and the examples are not shipped.
FRAMEWORK_MODULES = ["Adiga", "AdigaFoundation", "AdigaGraphics", "AdigaRenderer", "AdigaSoftware",
                     "AdigaPlatform", "AdigaFramework", "AdigaSkia"]
# The Swift Foundation and collections modules that the framework's Foundation code uses. Apple platforms use the SDK's
# Foundation, so only Windows (and Linux) ship them.
FOUNDATION_MODULES = ["FoundationEssentials", "DequeModule", "OrderedCollections", "InternalCollectionsUtilities",
                      "_RopeModule"]
# The C module that wraps the Skia shim, and the module that wraps the UI Automation shim (Windows only).
SKIA_HEADERS = REPOSITORY / "Sources" / "CSkia" / "include"
UIA_HEADERS = REPOSITORY / "Sources" / "CWin32UIA" / "include"
WINDOWS_SYSTEM_LIBRARIES = ["d3d12", "dxgi", "uiautomationcore", "ole32", "oleaut32", "user32", "gdi32", "dwmapi",
                            "advapi32", "imm32"]
MACOS_FRAMEWORKS = ["Metal", "CoreFoundation", "CoreGraphics", "CoreText", "ApplicationServices"]


def archive_name(name: str) -> str:
    return f"{name}.lib" if IS_WINDOWS else f"lib{name}.a"


def module_archive(bin_path: Path, name: str, destination: Path) -> None:
    """Writes the static library of a Swift module to `destination`.

    SwiftPM writes a `.lib` only for library products. A module that is only a dependency of one (such as
    FoundationEssentials) has just its object files in `<name>.objlib`, so those are packed into a library here.
    """
    archive = bin_path / archive_name(name)
    if archive.is_file():
        copy_file(archive, destination)
        return
    objects = sorted(path for path in (bin_path / f"{name}.objlib").glob("*") if path.suffix in (".o", ".obj"))
    if not objects:
        raise ToolError(f"missing {archive} and {name}.objlib; run without --skip-build")
    make_archive(objects, destination)


def make_archive(objects: list[Path], destination: Path) -> None:
    """A static library from object files: llvm-lib (from the Swift toolchain) on Windows, libtool on macOS."""
    if not objects:
        raise ToolError(f"no object files for {destination.name}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    if IS_WINDOWS:
        swift_executable = shutil.which("swift")
        if swift_executable is None:
            raise ToolError("swift was not found on PATH (needed for llvm-lib)")
        tool = Path(swift_executable).parent / "llvm-lib.exe"
        run([str(tool), f"/OUT:{destination}", *map(str, objects)])
    else:
        run(["libtool", "-static", "-o", str(destination), *map(str, objects)])


def write_c_module(folder: Path, module: str, header: Path) -> None:
    """A clang module for a C header, in its own folder so the app can add that folder with -I."""
    folder.mkdir(parents=True, exist_ok=True)
    copy_file(header, folder / header.name)
    (folder / "module.modulemap").write_text(
        f'module {module} {{\n  header "{header.name}"\n  export *\n}}\n', encoding="utf-8")


def stage_prebuilt_framework(framework: Path, bin_path: Path, version: str) -> None:
    """Writes the compiled framework: static libraries, Swift module interfaces, C modules and the Skia libraries.

    The layout is described by framework/adiga.json, which `adiga create` reads to link an app against the bundle.
    No source is copied.
    """
    modules_folder = framework / "modules"
    lib_folder = framework / "lib"
    swift_modules = FRAMEWORK_MODULES + (FOUNDATION_MODULES if not IS_MACOS else [])
    if IS_WINDOWS:
        swift_modules = swift_modules + ["AdigaWin32"]
    if IS_MACOS:
        swift_modules = swift_modules + ["AdigaMacOS"]
    c_modules: list[str] = []

    for module in swift_modules:
        module_folder = bin_path / f"{module}.swiftmodule"
        if not module_folder.is_dir():
            raise ToolError(f"missing {module_folder}; run without --skip-build")
        copy_tree(module_folder, modules_folder / f"{module}.swiftmodule")
        module_archive(bin_path, module, lib_folder / archive_name(module))
    log("release", f"  copied {len(swift_modules)} Swift modules and their libraries")

    # The companion packages (AdigaMaterial, AdigaCupertino) are compiled here too: their modules and libraries go in
    # the same folders, so an app links them from the bundle. Their sources are not copied.
    for folder in companion_folders():
        module = folder.name
        companion_bin = Path(swift(["build", "-c", "release", "--show-bin-path"], capture=True, cwd=folder))
        module_folder = companion_bin / f"{module}.swiftmodule"
        if not module_folder.is_dir():
            raise ToolError(f"missing {module_folder}; run without --skip-build")
        copy_tree(module_folder, modules_folder / f"{module}.swiftmodule")
        module_archive(companion_bin, module, lib_folder / archive_name(module))
        swift_modules = swift_modules + [module]
        log("release", f"  copied the compiled {module} module and its library")

    # CSkia is C++; its objects are packed into one static library.
    skia_objects = sorted((bin_path / "CSkia.objlib").glob("*.o"))
    if not skia_objects and (bin_path / "CSkia.o").is_file():
        # Some SwiftPM builds (this macOS toolchain) link the C++ target into a single CSkia.o instead of an
        # .objlib folder. That object holds every shim function the header declares.
        skia_objects = [bin_path / "CSkia.o"]
    make_archive(skia_objects, lib_folder / archive_name("CSkia"))
    write_c_module(modules_folder / "CSkia", "CSkia", SKIA_HEADERS / "adiga_skia.h")
    c_modules.append("CSkia")
    if IS_WINDOWS:
        uia_objects = sorted((bin_path / "CWin32UIA.objlib").glob("*.o"))
        make_archive(uia_objects, lib_folder / archive_name("CWin32UIA"))
        write_c_module(modules_folder / "CWin32UIA", "CWin32UIA", UIA_HEADERS / "CWin32UIA.h")
        c_modules.append("CWin32UIA")
        # _FoundationCShims is not shipped: the Windows SDK already provides that clang module, and a second copy
        # makes every build fail with "redefinition of module".
    log("release", "  built the C libraries and wrote their clang modules")

    libraries = ["Adiga", "CSkia"] + COMPANION_PACKAGES
    system_libraries: list[str] = []
    frameworks: list[str] = []
    if IS_WINDOWS:
        # The Skia import libraries (their DLLs are in runtime/).
        skia_libs = sorted((SKIA_WINDOWS / "lib").glob("*.lib"))
        if not skia_libs:
            raise ToolError(f"missing the Skia import libraries in {SKIA_WINDOWS / 'lib'}")
        for lib in skia_libs:
            copy_file(lib, lib_folder / lib.name)
        libraries += ["CWin32UIA", "FoundationEssentials", "skia", "skshaper", "skparagraph", "skunicode_core",
                      "skunicode_icu"]
        system_libraries = WINDOWS_SYSTEM_LIBRARIES
    else:
        # The Skia static library from the artifact bundle, for this Mac's architecture.
        arch = "arm64" if platform.machine() == "arm64" else "x64"
        skia_archive = SKIA_MACOS_BUNDLE / "CSkiaBinary" / f"macos-{arch}" / "libSkiaAll.a"
        if not skia_archive.is_file():
            raise ToolError(f"missing {skia_archive}")
        copy_file(skia_archive, lib_folder / "libSkiaAll.a")
        libraries += ["SkiaAll"]
        frameworks = MACOS_FRAMEWORKS
        system_libraries = ["c++"]

    manifest = {
        "format": 1,
        "version": version,
        "platform": platform_tag(),
        "swift": SWIFT_VERSION,
        "swiftModules": swift_modules,
        "cModules": c_modules,
        "includeDirectories": ["modules"] + [f"modules/{module}" for module in c_modules],
        "libraryDirectories": ["lib"],
        "libraries": libraries,
        "systemLibraries": system_libraries,
        "frameworks": frameworks,
    }
    (framework / "adiga.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    log("release", "  wrote framework/adiga.json")


def release(skip_build: bool, skip_tests: bool) -> None:
    total = 8
    if skip_build:
        log("release", "step 1/8: build skipped (--skip-build)")
    else:
        with step("release", 1, total, "building the release configuration"):
            build(output=None, configuration="release")
    if skip_tests:
        log("release", "step 2/8: tests skipped (--skip-tests)")
    else:
        with step("release", 2, total, "running the unit tests"):
            test(filter_name=None)

    version = git_text(["describe", "--tags", "--always", "--dirty"], "dev")
    commit = git_text(["rev-parse", "HEAD"], "unknown")
    if version.endswith("-dirty"):
        log("release", "warning: the working tree has uncommitted changes; this bundle is not a clean release")

    name = f"adiga-{version}-{platform_tag()}"
    dist = REPOSITORY / "dist"
    stage = dist / name
    with step("release", 3, total, f"preparing {stage}"):
        if stage.exists():
            shutil.rmtree(stage)
        stage.mkdir(parents=True)

        # The command-line tool, from the release build.
        adiga = swift_bin_path("release") / f"adiga{EXE}"
        if not adiga.exists():
            raise ToolError(f"missing {adiga}; run without --skip-build")
        copy_file(adiga, stage / "bin" / adiga.name)
        log("release", f"  copied the command-line tool from {adiga.parent}")
        dlls = skia_runtime_dlls()
        for dll in dlls:
            copy_file(dll, stage / "runtime" / dll.name)
        log("release", f"  copied {len(dlls)} Skia runtime DLLs" if dlls else "  no Skia runtime DLLs on this platform")

    with step("release", 4, total, "packaging the compiled framework (libraries and Swift modules, no source)"):
        stage_prebuilt_framework(stage / "framework", swift_bin_path("release"), version)

    with step("release", 5, total, "copying documentation and legal notices"):
        copy_from_repository(["README.md", "LICENSE", "NOTICE", "THIRD_PARTY_LICENSES.md"], stage)
        copy_from_repository(["docs/widgets.md", "docs/writing-an-app.md", "docs/decisions"], stage)
        log("release", "  copied README, LICENSE, NOTICE, THIRD_PARTY_LICENSES and the docs")
        # The installer for the customer, at the top of the bundle so it runs from the unzipped folder.
        installer_script = REPOSITORY / "installer" / ("install.ps1" if IS_WINDOWS else "install.sh")
        copy_file(installer_script, stage / installer_script.name)
        log("release", f"  copied the installer {installer_script.name}")

    with step("release", 6, total, "writing VERSION.txt"):
        built_at = datetime.now(timezone.utc).isoformat(timespec="seconds")
        swift_line = (swift(["--version"], capture=True).splitlines() or [""])[0]
        (stage / "VERSION.txt").write_text(
            f"Adiga {version} ({platform_tag()})\n"
            f"Commit: {commit}\n"
            f"Built: {built_at}\n"
            f"Swift: {swift_line}\n\n"
            "Contents: bin/ (command-line tool), runtime/ (Skia DLLs on Windows; add to PATH for apps),\n"
            "framework/ (the compiled framework: lib/ static libraries, modules/ Swift and C modules, adiga.json),\n"
            "docs/ (guides and widget reference).\n\n"
            "Legal: the licence and third-party notices are a draft. Legal, Compliance or the relevant control owner must\n"
            "review them before release.\n",
            encoding="utf-8",
        )

    zip_path = dist / f"{name}.zip"
    with step("release", 7, total, f"zipping to {zip_path}"):
        if zip_path.exists():
            zip_path.unlink()
        zip_folder(stage, zip_path)
        log("release", f"  {zip_path.stat().st_size / 1e6:.1f} MB")

    with step("release", 8, total, "computing the SHA-256 checksum"):
        digest = sha256_of(zip_path)
        (dist / "SHA256SUMS.txt").write_text(f"{digest}  {zip_path.name}\n", encoding="ascii")
        log("release", f"  {digest}")
    log("release", f"finished: {zip_path}")


# MARK: - Installing Swift

def windows_installer_url(version: str) -> str:
    release_name = f"swift-{version}-RELEASE"
    return f"https://download.swift.org/swift-{version}-release/windows10/{release_name}/{release_name}-windows10.exe"


def installed_swift_version() -> str | None:
    """The version of the `swift` on PATH, or None when there is none."""
    if not shutil.which("swift"):
        return None
    try:
        return swift(["--version"], capture=True).splitlines()[0]
    except ToolError:
        return None


def download(url: str, destination: Path) -> None:
    """Downloads `url` to `destination`, logging progress every 10 MB and at the end."""
    log("install-swift", f"downloading {url}")
    chunk_size = 1 << 16
    report_every = 10 << 20
    with urllib.request.urlopen(url) as response, destination.open("wb") as file:
        length = response.headers.get("Content-Length")
        total = int(length) if length else None
        received = 0
        next_report = report_every
        started = time.monotonic()
        while chunk := response.read(chunk_size):
            file.write(chunk)
            received += len(chunk)
            if received >= next_report:
                percent = f" ({100 * received / total:.0f}%)" if total else ""
                log("install-swift", f"  {received / 1e6:.0f} MB{percent}")
                next_report += report_every
    log("install-swift", f"  downloaded {received / 1e6:.1f} MB in {time.monotonic() - started:.1f}s")


def check_sha256(path: Path, expected: str | None) -> None:
    if not expected:
        log("install-swift", "no --sha256 given, so the download is not verified")
        return
    actual = sha256_of(path)
    if actual.lower() != expected.lower():
        path.unlink(missing_ok=True)
        raise ToolError(f"SHA-256 mismatch: expected {expected}, got {actual}; the download was deleted")
    log("install-swift", "SHA-256 matches")


def install_swift(url: str | None, sha256: str | None, dry_run: bool, installer_args: str) -> None:
    current = installed_swift_version()
    if current and is_supported_swift(current):
        log("install-swift", f"already installed: {current}")
        return

    if IS_WINDOWS:
        url = url or windows_installer_url(SWIFT_VERSION)
        installer = Path(tempfile.gettempdir()) / Path(url).name
        steps = [f"download {url} to {installer}", "verify the SHA-256 when given",
                 "run the installer (the normal installer window opens unless --installer-args gives silent switches)"]
    elif IS_MACOS:
        if not url:
            raise ToolError("macOS needs --url: the Swift package (.pkg) for macOS from https://www.swift.org/install/macos/")
        installer = Path(tempfile.gettempdir()) / Path(url).name
        steps = [f"download {url} to {installer}", "verify the SHA-256 when given",
                 "install it for the current user: installer -target CurrentUserHomeDirectory -pkg <file>"]
    else:
        if not url:
            raise ToolError("Linux needs --url: the Swift tarball for your system from https://www.swift.org/install/linux/")
        installer = Path(tempfile.gettempdir()) / Path(url).name
        install_dir = Path.home() / ".local" / "share" / f"swift-{SWIFT_VERSION}"
        steps = [f"download {url} to {installer}", "verify the SHA-256 when given",
                 f"extract it to {install_dir}", "print the PATH line to add"]

    for number, step in enumerate(steps, 1):
        log("install-swift", f"{number}. {step}")
    if dry_run:
        log("install-swift", "dry run: nothing was changed")
        return

    download(url, installer)
    check_sha256(installer, sha256)

    if IS_WINDOWS:
        arguments = installer_args.split() if installer_args else []
        log("install-swift", "running the installer")
        result = subprocess.run([str(installer), *arguments], check=False)
        if result.returncode != 0:
            raise ToolError(f"the installer exited with code {result.returncode}")
        verify_windows_install()
    elif IS_MACOS:
        log("install-swift", "installing the package (this may ask for your password)")
        run(["installer", "-target", "CurrentUserHomeDirectory", "-pkg", str(installer)])
        log("install-swift", "to use it: xcrun --toolchain swift swift --version")
    else:
        install_dir = Path.home() / ".local" / "share" / f"swift-{SWIFT_VERSION}"
        install_dir.mkdir(parents=True, exist_ok=True)
        log("install-swift", f"extracting to {install_dir}")
        with tarfile.open(installer) as archive:
            archive.extractall(install_dir)
        usr_bin = next(install_dir.rglob("usr/bin"), None)
        if not usr_bin:
            raise ToolError(f"no usr/bin folder found under {install_dir}")
        log("install-swift", f"add this to your shell profile: export PATH={usr_bin}:\"$PATH\"")


def verify_windows_install() -> None:
    """Finds the installed swift.exe, because the installer does not add it to this session's PATH."""
    toolchains = swift_root_on_windows() / "Toolchains"
    found = next(toolchains.rglob("swift.exe"), None) if toolchains.is_dir() else None
    if not found:
        raise ToolError(f"swift.exe was not found under {toolchains}")
    reported = subprocess.run([str(found), "--version"], capture_output=True, text=True).stdout.splitlines()
    line = reported[0] if reported else ""
    log("install-swift", f"installed: {line}")
    if not is_supported_swift(line):
        raise ToolError(f"the installed toolchain does not report Swift {SWIFT_FAMILY}.x")
    log("install-swift", "add these folders to PATH to run the tests from a plain shell (or use `test`, which adds them)")


# MARK: - Dependencies and cleaning

# SwiftPM keeps the packages this repository depends on in two folders under .build/: the source checkouts, and the
# bare repositories they are cloned from. Together they are the dependencies. A normal clean keeps them, so the next
# build does not download them again.
DEPENDENCY_FOLDERS = ("checkouts", "repositories")


def build_folders() -> list[Path]:
    """The folders that hold a SwiftPM build: the root package and each companion package."""
    return [REPOSITORY] + companion_folders()


def dependency_names(folder: Path) -> set[str]:
    """The names of the dependencies SwiftPM has checked out for the package in `folder`."""
    checkouts = folder / ".build" / "checkouts"
    if not checkouts.is_dir():
        return set()
    return {entry.name for entry in checkouts.iterdir() if entry.is_dir()}


def missing_dependencies(folder: Path) -> list[str]:
    """The dependencies that Package.resolved names and that are not checked out yet. When there is no Package.resolved,
    nothing is known yet, so this returns an empty list and the caller resolves the package."""
    resolved = folder / "Package.resolved"
    if not resolved.is_file():
        return []
    pins = json.loads(resolved.read_text(encoding="utf-8")).get("pins", [])
    wanted = [pin["identity"] for pin in pins]
    available = dependency_names(folder)
    return [name for name in wanted if name not in available]


def fetch_dependencies() -> None:
    """Downloads the dependencies of each package that is not already available locally. A package whose pinned
    dependencies are all checked out is left alone, so nothing is fetched from the network. Otherwise
    `swift package resolve` downloads what is missing, at the versions Package.resolved pins."""
    folders = build_folders()
    for number, folder in enumerate(folders, 1):
        name = folder.name
        log("fetch", f"step {number}/{len(folders)}: {name}: checking dependencies")
        missing = missing_dependencies(folder)
        if not missing and (folder / "Package.resolved").is_file():
            log("fetch", f"  already available locally ({len(dependency_names(folder))} dependencies)")
            continue
        before = dependency_names(folder)
        swift(["package", "resolve"], cwd=folder)
        added = sorted(dependency_names(folder) - before)
        log("fetch", f"  downloaded {len(added)}: {', '.join(added)}" if added else "  resolved; nothing new was downloaded")
    log("fetch", "finished: the dependencies are available locally")


def remove_path(path: Path) -> None:
    """Removes a file, folder, symbolic link or junction. A link is removed without touching what it points to."""
    is_junction = getattr(path, "is_junction", lambda: False)()
    if is_junction or path.is_symlink():
        if path.is_dir():
            os.rmdir(path)
        else:
            path.unlink()
    elif path.is_dir():
        shutil.rmtree(path)
    else:
        path.unlink()


def clean(keep_swift_build: bool, remove_dependencies: bool) -> None:
    """Removes the built artifacts: build/ (the build command's output) and dist/ (the release bundles). Inside each
    SwiftPM build folder (.build/) it removes the build output, but keeps the dependencies (checkouts and repositories)
    unless `remove_dependencies` is set. `keep_swift_build` keeps all of .build/. A folder that cannot be removed, for
    example because a program has files open in it, is reported, and the others are still removed."""
    targets = [REPOSITORY / "build", REPOSITORY / "dist"]
    if not keep_swift_build:
        for folder in build_folders():
            swift_build = folder / ".build"
            if remove_dependencies:
                targets.append(swift_build)
            elif swift_build.is_dir():
                targets += [entry for entry in swift_build.iterdir() if entry.name not in DEPENDENCY_FOLDERS]

    failed: list[str] = []
    removed = 0
    for number, path in enumerate(targets, 1):
        if not path.exists() and not path.is_symlink():
            log("clean", f"step {number}/{len(targets)}: {path} is not there, nothing to remove")
            continue
        log("clean", f"step {number}/{len(targets)}: removing {path} ...")
        started = time.monotonic()
        try:
            remove_path(path)
        except OSError as error:
            failed.append(str(path))
            log("clean", f"  could not remove {path}: {error.strerror or error}. Close any program using it, then run clean again.")
            continue
        removed += 1
        log("clean", f"  removed in {time.monotonic() - started:.1f}s")

    if failed:
        raise ToolError("these folders were not removed: " + ", ".join(failed))
    if remove_dependencies:
        log("clean", "the dependencies were removed too; the next build or fetch-dependencies downloads them again")
    elif not keep_swift_build:
        log("clean", "the dependencies were kept (use --remove-dependencies to remove them)")
    if removed:
        log("clean", "finished: the built artifacts are removed")
    else:
        log("clean", "finished: there was nothing to remove")


# MARK: - Command line

def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="repo.py", description="Adiga repository tasks.")
    commands = parser.add_subparsers(dest="command", required=True)

    build_parser = commands.add_parser("build", help="build and copy the programs")
    build_parser.add_argument("--output", help="output folder (default: build/)")
    build_parser.add_argument("--configuration", choices=["debug", "release"], default="release")

    test_parser = commands.add_parser("test", help="run the unit tests")
    test_parser.add_argument("--filter", help="run only the tests matching this name")

    release_parser = commands.add_parser("release", help="build, test and write the zipped bundle")
    release_parser.add_argument("--skip-build", action="store_true")
    release_parser.add_argument("--skip-tests", action="store_true")

    commands.add_parser("fetch-dependencies", help="download the dependencies that are not available locally")

    clean_parser = commands.add_parser(
        "clean", help="remove build/, dist/ and the build output in .build/ (the dependencies are kept)")
    clean_parser.add_argument("--keep-swift-build", action="store_true",
                              help="keep all of SwiftPM's .build/ folder, including the build output")
    clean_parser.add_argument("--remove-dependencies", action="store_true",
                              help="also remove the dependencies in .build/ (they are downloaded again on the next build)")

    install_parser = commands.add_parser("install-swift", help="install the Swift toolchain")
    install_parser.add_argument("--url", help="download address (required on macOS and Linux)")
    install_parser.add_argument("--sha256", help="expected SHA-256 of the download")
    install_parser.add_argument("--dry-run", action="store_true", help="print the steps and change nothing")
    install_parser.add_argument("--installer-args", default="", help="arguments for the Windows installer")

    arguments = parser.parse_args(argv)
    try:
        if arguments.command == "build":
            build(arguments.output, arguments.configuration)
        elif arguments.command == "test":
            test(arguments.filter)
        elif arguments.command == "release":
            release(arguments.skip_build, arguments.skip_tests)
        elif arguments.command == "fetch-dependencies":
            fetch_dependencies()
        elif arguments.command == "clean":
            clean(arguments.keep_swift_build, arguments.remove_dependencies)
        elif arguments.command == "install-swift":
            install_swift(arguments.url, arguments.sha256, arguments.dry_run, arguments.installer_args)
    except ToolError as error:
        print(f"repo: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
