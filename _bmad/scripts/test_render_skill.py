from __future__ import annotations

import shutil
import unittest
import uuid
from pathlib import Path

import render_skill


class RenderSkillPublishTest(unittest.TestCase):
    def test_publish_writes_and_verifies_generation(self) -> None:
        root = Path(__file__).parent / f".render-test-{uuid.uuid4().hex}"
        destination = root / "generation"
        outputs = {"workflow.md": b"rendered workflow\n"}
        manifest = {
            "outputs": {
                "workflow.md": render_skill._hash_bytes(outputs["workflow.md"]),
            }
        }

        try:
            render_skill._publish(destination, outputs, manifest)

            self.assertEqual(
                (destination / "workflow.md").read_bytes(),
                outputs["workflow.md"],
            )
            render_skill._verify_existing(destination, manifest)
        finally:
            shutil.rmtree(root, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
