"""Reads the list of endpoints to watch from a YAML file."""

from pathlib import Path

import yaml
from pydantic import BaseModel, ConfigDict, Field, HttpUrl, field_validator


class Target(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(pattern=r"^[a-z0-9][a-z0-9-]*$")
    url: HttpUrl
    expected_status: int = Field(default=200, ge=100, le=599)
    timeout_seconds: float = Field(default=5, gt=0, le=60)


class Config(BaseModel):
    model_config = ConfigDict(extra="forbid")

    interval_seconds: float = Field(default=30, gt=0)
    targets: list[Target] = Field(min_length=1)

    @field_validator("targets")
    @classmethod
    def names_are_unique(cls, targets: list[Target]) -> list[Target]:
        names = [target.name for target in targets]
        if len(names) != len(set(names)):
            raise ValueError("target names must be unique")
        return targets


def load_config(path: str | Path) -> Config:
    data = yaml.safe_load(Path(path).read_text(encoding="utf-8"))
    return Config.model_validate(data)
