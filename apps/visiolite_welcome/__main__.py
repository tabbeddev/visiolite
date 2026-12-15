import os
from app import app
from socketBackend import SOCKET_PATH
import argparse


def parse_args():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "-B",
        "--disable-bluetooth",
        help="Force disable bluetooth management",
        action="store_true",
        default=False,
    )
    parser.add_argument(
        "-s",
        "--ignore-shortcuts",
        help="Disable home shortcut deactivation",
        action="store_true",
        default=False,
    )
    parser.add_argument(
        "-i",
        "--ignore-settings",
        help="Don't write to any plasma settings file",
        action="store_true",
        default=False,
    )

    return parser.parse_args()


if __name__ == "__main__":
    args = parse_args()

    if not os.path.exists(SOCKET_PATH) and not args.ignore_settings:
        print("Socket does not exist. Asuming the first time setup has already ran")
        exit()

    exit(app(args.ignore_shortcuts, args.disable_bluetooth, args.ignore_settings))
