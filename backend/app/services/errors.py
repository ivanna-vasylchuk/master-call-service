class ServiceError(Exception):
    """Помилка бізнес-логіки; контролери перетворюють її на HTTP-відповідь."""

    def __init__(self, message: str, status: int = 400):
        super().__init__(message)
        self.message = message
        self.status = status


def require(cond, message: str, status: int = 400):
    if not cond:
        raise ServiceError(message, status)
