"""CLI management command for Mumbai Circular Exchange demo data.

Usage:
  python -m scripts.seed_mumbai_demo --action seed
  python -m scripts.seed_mumbai_demo --action reset
  python -m scripts.seed_mumbai_demo --action status
"""

import argparse
import os
import sys

from app.core.config import settings
from app.services.circular_demo_seed import (
    DEMO_ARTISANS,
    DEMO_BUYER_ID,
    DEMO_BUYER_NAME,
    get_demo_status,
    reset_mumbai_demo_data,
    seed_mumbai_demo_data,
)


def main() -> int:
    parser = argparse.ArgumentParser(description="Manage Circular Exchange Mumbai Demo Data")
    parser.add_argument(
        "--action",
        choices=["seed", "reset", "status"],
        default="seed",
        help="Action to perform",
    )
    parser.add_argument(
        "--force-prod",
        action="store_true",
        help="Allow seeding even when DEBUG=False",
    )
    args = parser.parse_args()

    if args.action == "seed" and not settings.DEBUG and not args.force_prod:
        print("Refusing to auto-seed when DEBUG=False. Pass --force-prod to override.")
        return 1

    if args.action == "seed":
        res = seed_mumbai_demo_data()
        print("Seeded Mumbai demo data:", res)
        print("Demo buyer ID:", DEMO_BUYER_ID, f"({DEMO_BUYER_NAME})")
        print("Demo artisans:", len(DEMO_ARTISANS))
    elif args.action == "reset":
        res = reset_mumbai_demo_data()
        print("Reset Mumbai demo data (removed counts):", res)
    else:
        print("Demo data status:", get_demo_status())

    return 0


if __name__ == "__main__":
    os.environ.setdefault("PYTHONPATH", ".")
    sys.exit(main())
