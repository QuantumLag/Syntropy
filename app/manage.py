"""
Maintenance on the server itself.

    python -m app.manage reset-password <username>   when an admin is locked out
    python -m app.manage backup [folder]             database and files in one zip
    python -m app.manage restore <file>              stop the server first
"""

import argparse
import getpass
import sys
from pathlib import Path

from app.services import backup, firebase_service, passwords, staff


def main(argv: list[str] | None = None) -> None:
    p = argparse.ArgumentParser(prog="python -m app.manage", description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command", required=True)
    sub.add_parser("reset-password").add_argument("username")
    sub.add_parser("backup").add_argument("folder", nargs="?", default=".", type=Path)
    r = sub.add_parser("restore")
    r.add_argument("file", type=Path)
    r.add_argument("--yes", action="store_true", help="don't ask for confirmation")
    a = p.parse_args(argv)

    if a.command == "reset-password":
        s = staff.by_username(a.username.lower())
        if s is None:
            sys.exit(f"No coordinator is called {a.username}.")
        new = getpass.getpass("New password: ")
        if new != getpass.getpass("Again: "):
            sys.exit("Those don't match. Nothing was changed.")
        try:
            passwords.check_strength(new, s["username"])
        except Exception as e:
            sys.exit(getattr(e, "detail", str(e)))
        staff.set_password(s, new)
        print(f"Password changed for {s['name']}. They are signed out everywhere.")
    elif a.command == "backup":
        if not backup.supported():
            sys.exit("Your data is in Firestore. Use Google Cloud's own backups for it.")
        a.folder.mkdir(parents=True, exist_ok=True)
        print(f"Saved {backup.write_zip(a.folder / backup.zip_name())}")
    elif a.command == "restore":
        if not a.file.is_file():
            sys.exit(f"{a.file} doesn't exist.")
        if firebase_service._key_path().exists():
            sys.exit("Your data is in Firestore, which this can't restore.")
        if not a.yes and input("This replaces all real data (the current copy is kept). Is the server stopped? "
                               "Type yes: ").strip().lower() != "yes":
            sys.exit("Nothing was changed.")
        backup.restore(a.file)
        print("Restored. You can start the server again.")


if __name__ == "__main__":
    main()
