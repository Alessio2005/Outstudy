"""Schrijft docs/openapi.json. Gebruik: python -m focusblok_api.export_openapi [--check]"""

import json
import sys
from pathlib import Path

from .main import create_app
from .schemas import ErrorResponse

TARGET = Path(__file__).resolve().parent.parent / "docs" / "openapi.json"


def build() -> str:
    app = create_app()
    spec = app.openapi()
    spec["servers"] = [
        {"url": "https://api.focusblok.example", "description": "Productie (domein volgt)"},
        {"url": "http://localhost:8000", "description": "Lokaal"},
    ]
    spec.setdefault("components", {}).setdefault("securitySchemes", {})["bearer"] = {
        "type": "http",
        "scheme": "bearer",
        "description": "Opaak access token, 15 minuten geldig",
    }
    spec["components"]["schemas"]["ErrorResponse"] = ErrorResponse.model_json_schema(
        by_alias=True, ref_template="#/components/schemas/{model}"
    )
    for path, ops in spec["paths"].items():
        for op in ops.values():
            if not (path.startswith("/v1/auth/") and not path.endswith(("logout-all", "email/resend"))):
                op["security"] = [{"bearer": []}]
            resp = op.setdefault("responses", {})
            resp.pop("422", None)
            for code, desc in (
                ("400", "Ongeldige invoer"),
                ("401", "Niet ingelogd of token verlopen"),
                ("429", "Te veel verzoeken (Retry-After)"),
            ):
                resp.setdefault(
                    code,
                    {
                        "description": desc,
                        "content": {
                            "application/json": {"schema": {"$ref": "#/components/schemas/ErrorResponse"}}
                        },
                    },
                )
    for name in ("HTTPValidationError", "ValidationError"):
        spec["components"]["schemas"].pop(name, None)
    return json.dumps(spec, indent=2, ensure_ascii=False, sort_keys=False) + "\n"


if __name__ == "__main__":
    out = build()
    if "--check" in sys.argv:
        if not TARGET.exists() or TARGET.read_text() != out:
            sys.exit("docs/openapi.json is verouderd: draai python -m focusblok_api.export_openapi")
        print("openapi.json is actueel")
    else:
        TARGET.write_text(out)
        print(f"geschreven: {TARGET}")
