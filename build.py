#!/usr/bin/env python3
from pathlib import Path
from typing import TypedDict
import subprocess
import json
import shutil

build_path = Path("build").absolute()
build_root = str(Path(__file__).parent)

files_path = build_path / "container-files"

apps_path = Path("apps").absolute()
external_libs_path = Path("libs").absolute()
libcache_path = external_libs_path / "libcache.json"

dnf_cache_path = Path("dnf-cache").absolute()


class ExternalLib(TypedDict):
    name: str
    submodule_path: Path
    build_commands: tuple[subprocess._CMD, ...]
    install_commands: tuple[subprocess._CMD, ...]


libs: list[ExternalLib] = [
    {
        "name": "Plasma Bigscreen UI Toolkit",
        "submodule_path": external_libs_path / "bigscreen-ui",
        "build_commands": (
            ("cmake", "-B", "build"),
            ("cmake", "--build", "build"),
        ),
        "install_commands": (
            ("cmake", "--install", "build", "--prefix", files_path / "usr"),
        ),
    }
]

# Add apps from /apps to be installed to the OS image
whitelisted_apps: set[str] = {"visiolite_welcome", "visiolite_discplayer"}


def ignore_app_files(directory: str, files: list[str]):
    directory_path = Path(directory)
    for file in files:
        if (
            directory_path.name == "__pycache__"
            or "__pycache__" in file
            or (directory_path.name == "translations" and file.endswith(".ts"))
        ):
            yield file


def main():
    # Step 0: Prepare folders
    if build_path.exists():
        print(
            "A build folder from the last build was found. This will be deleted if you continue."
        )
        while True:
            resp = input("Continue? [y/n] ").lower().strip()
            if resp == "y":
                try:
                    shutil.rmtree(build_path)
                except PermissionError:
                    print(
                        "Not the entire folder could be deleted due to a permission issue. Please delete it yourself"
                    )
                    return 2
                break
            elif resp == "n":
                return 1

    build_path.mkdir()

    if files_path.is_dir():
        shutil.rmtree(files_path)
    elif files_path.exists():
        files_path.unlink()
    files_path.mkdir(parents=True)

    # Step 1: Building external libraries
    print("[visiolite] [Step 1] Building external libraries...")
    # libcache stores the last commit id for the repository, to know when to rebuild
    libcache: dict[str, str] = {}
    if libcache_path.is_file():
        with open(libcache_path) as f:
            libcache = json.load(f)

    subprocess.run(("git", "submodule", "init"), check=True)

    for lib in libs:
        print(f"[visiolite]          Processing {lib['name']}...")
        subprocess.run(
            ("git", "submodule", "update", "--remote", (lib["submodule_path"])),
            check=True,
        )

        current_commit = subprocess.check_output(
            ("git", "rev-parse", "HEAD"), cwd=lib["submodule_path"], text=True
        ).strip()
        last_build_hash = libcache.get(lib["name"])

        # Build library
        if last_build_hash != current_commit:
            print(f"[visiolite]          Building {lib['name']}...")
            shutil.rmtree(lib["submodule_path"] / "build")
            for cmd in lib["build_commands"]:
                subprocess.run(cmd, cwd=lib["submodule_path"], check=True)
            libcache[lib["name"]] = current_commit

        # Install library
        print(f"[visiolite]          Installing {lib['name']}...")
        for cmd in lib["install_commands"]:
            subprocess.run(cmd, cwd=lib["submodule_path"], check=True)

    with open(libcache_path, "w") as f:
        json.dump(libcache, f)

    # Step 2: Prepare to install builtins applications

    print("[visiolite] [Step 2] Preparing homemade applications...")
    for app_folder in apps_path.iterdir():
        if not app_folder.is_dir() or app_folder.name not in whitelisted_apps:
            continue
        print(f"[visiolite]          Processing {app_folder.name}...")

        # Compile translations
        for translation_file in (app_folder / "translations").iterdir():
            if not translation_file.name.endswith(".ts"):
                continue

            subprocess.run(
                (
                    "pyside6-lrelease",
                    translation_file,
                    "-qm",
                    translation_file.parent
                    / (translation_file.name.split(".")[0] + ".qm"),
                ),
                check=True,
            )

        # Copy to files_path
        dst = files_path / "usr" / "local" / "bin" / app_folder.name
        dst.mkdir(exist_ok=True, parents=True)
        shutil.copytree(app_folder, dst, ignore=ignore_app_files, dirs_exist_ok=True)

    # Step 3: Building base os image
    # SELinux likes to intefer here, try sudo setenforce 0 in this case
    print(
        "[visiolite] [Step 3] Building the operating system (this requires root, a sudo prompt will follow)"
    )

    dnf_cache_path.mkdir(exist_ok=True)

    tag = "localhost/visiolite:latest"
    process = subprocess.run(
        (
            "sudo",
            "podman",
            "build",
            "--net=host",
            "-v",
            str(dnf_cache_path) + ":/var/cache/libdnf5",
            "-t",
            tag,
            build_root,
        )
    )
    if process.returncode != 0:
        print("\nStep 3 failed: Building the operating system failed")
        return 1

    # Step 4: Build the ISO file
    print(
        "[visiolite] [Step 4] Making an ISO file out of the operating system... (this requires root)"
    )
    process = subprocess.run(
        (
            "sudo",
            "podman",
            "run",
            "--rm",
            "-it",
            "--net=host",
            "--privileged",
            "-v",
            "/var/lib/containers/storage:/var/lib/containers/storage",
            "-v",
            build_root + "/build:/output",
            "-v",
            build_root + "/build-config.toml:/config.toml:ro",
            "quay.io/centos-bootc/bootc-image-builder:latest",
            "--type",
            "iso",
            "--config",
            "/config.toml",
            tag,
        )
    )
    if process.returncode != 0:
        print("\nStep 4 failed: Building the ISO file failed")
        return 1

    print(
        "\nYour ISO file should now be located in build/bootiso. Take care and goodbye!"
    )


if __name__ == "__main__":
    exit(main())
