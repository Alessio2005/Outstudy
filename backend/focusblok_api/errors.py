from fastapi import HTTPException


class ApiError(HTTPException):
    def __init__(
        self,
        status: int,
        code: str,
        message: str,
        field: str | None = None,
        headers: dict[str, str] | None = None,
    ):
        super().__init__(status_code=status, detail=message, headers=headers)
        self.code = code
        self.message = message
        self.field = field


def validation(message: str, field: str | None = None) -> ApiError:
    return ApiError(400, "validation_failed", message, field)


def not_found(message: str = "Niet gevonden.") -> ApiError:
    return ApiError(404, "not_found", message)
