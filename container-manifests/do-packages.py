import tomllib, subprocess

with open("/tmp/a-packages.toml", "rb") as f:
    toml = tomllib.load(f)

subprocess.run(["dnf", "install", "-y"] + toml["dnf"]["preinstall"], check=True)
subprocess.run(["dnf", "install", "-y"] + toml["dnf"]["install"], check=True)

if toml["dnf"]["remove"]:
    subprocess.run(["dnf", "remove", "-y"] + toml["dnf"]["remove"], check=True)

for name, url in toml["flatpak"].get("remotes", {}).items():
    subprocess.run(
        ["flatpak", "remote-add", "--system", "--if-not-exists", name, url], check=True
    )

if toml["flatpak"]["install"]:
    subprocess.run(
        ["flatpak", "install", "--system", "-y"] + toml["flatpak"]["install"],
        check=True,
    )
