"""Keep native edit boxes in sole control of their typing caret."""
import os
from pathlib import Path


def check_caret():
    root = Path(os.environ["SUNDER_ADDON_ROOT"])
    toc = (root / "Sunder.toc").read_text(encoding="utf-8-sig")
    # The previous fixture drove the gold cursor follower at synthetic
    # coordinates. Even plausible coordinates can overlap the last glyph in
    # the real client. No chat editor should paint on cursor movement.
    assert "EditBoxCaret.lua" not in toc, "decorative cursor still loads"
    for path in (root / "Sunder" / "Components").glob("EditBox*.lua"):
        source = path.read_text(encoding="utf-8-sig")
        for marker in ("OnCursorChanged", "sunderCaretAccent", "UpdateCaretAccent", "StopCaretAccent"):
            assert marker not in source, f"{path.name} draws an extra caret via {marker}"
    # Actual cursor movement, text insertion and focus use the native body
    # in tests/simulator/suite/14_guild_information.lua and 19_trade_whispers.lua.
