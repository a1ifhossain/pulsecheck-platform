import pytest
from pydantic import ValidationError

from pulsecheck.config import Config, load_config


def test_load_config_applies_defaults(tmp_path):
    path = tmp_path / "targets.yaml"
    path.write_text("targets:\n  - name: site\n    url: https://example.com\n")
    config = load_config(path)
    assert config.interval_seconds == 30
    assert config.targets[0].expected_status == 200


@pytest.mark.parametrize(
    "targets",
    [
        [],
        [{"name": "site", "url": "not-a-url"}],
        [{"name": "Bad Name", "url": "https://example.com"}],
        [{"name": "site", "url": "https://example.com", "typo": 1}],
        [{"name": "same", "url": "https://a.test"}, {"name": "same", "url": "https://b.test"}],
    ],
    ids=["empty", "bad-url", "bad-name", "unknown-field", "duplicate-name"],
)
def test_invalid_config_is_rejected(targets):
    with pytest.raises(ValidationError):
        Config.model_validate({"targets": targets})
