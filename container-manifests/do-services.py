import tomllib, subprocess

with open("/tmp/a-packages.toml", "rb") as f:
    toml = tomllib.load(f)

subprocess.run(["systemctl", "enable"] + toml["services"], check=True)
