from app import app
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

    return parser.parse_args()


if __name__ == "__main__":
    args = parse_args()
    exit(app(args.ignore_shortcuts, args.disable_bluetooth))
