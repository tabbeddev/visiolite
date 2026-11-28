import tomllib
from pathlib import Path

with open("/tmp/a-files.toml", "rb") as f:
    toml = tomllib.load(f)

for pathstr in toml.get("delete", []):
    path = Path(pathstr)
    try:
        path.unlink()
        print("Deleting:", path)
    except FileNotFoundError:
        print("File not found:", path)
