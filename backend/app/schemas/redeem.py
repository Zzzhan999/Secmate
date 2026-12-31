from pydantic import BaseModel, Field, field_validator


class RedeemRequest(BaseModel):
    """兑换码请求。前端传入的码统一去空格并转大写，与库内 code 存储格式对齐。"""

    code: str = Field(min_length=4, max_length=64)

    @field_validator("code")
    @classmethod
    def _normalize(cls, value: str) -> str:
        code = value.strip().upper()
        if not code:
            raise ValueError("兑换码不能为空")
        return code
