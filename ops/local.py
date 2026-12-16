from pathlib import Path
import secrets

with Path(".env").open("x", encoding="utf8") as f:
    for line in Path(".env.example").read_text().splitlines():
        print(line + ("Aa7!" + secrets.token_hex(24) if line.endswith("=") else ""), file=f)
