"""Contract checks for the local asset discovery and dry-run tools."""

import importlib.util
import os
from pathlib import Path
import sys
import unittest
from unittest import mock


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import asset_import_mcp as asset_server


class AssetImportTests(unittest.TestCase):
    def test_inventory_exposes_tower_variants_and_unit_models(self):
        towers = asset_server.list_assets("tower")
        self.assertEqual(towers["status"], "ok")
        self.assertTrue(all(asset["kind"] == "tower" for asset in towers["assets"]))
        laser = next(asset for asset in towers["assets"] if asset["id"] == "laser_tower")
        self.assertEqual([item["collection"] for item in laser["exports"]],
                         [f"tower_laser_mk{level}" for level in range(1, 5)])
        robot = asset_server.get_asset_info("unit", "windup_robot")["asset"]
        self.assertIsNone(robot["exports"][0]["collection"])
        self.assertEqual(robot["exports"][0]["files"][0]["path"], "assets/models/units/robot.glb")

    def test_selected_variant_plan_reports_only_its_generated_files(self):
        paths = {
            "tools/model_exports.json",
            "art/blender/towers/laser_tower4.blend",
            "assets/models/towers/laser_tower_mk2.glb",
            "assets/models/towers/laser_tower_mk2.materials.json",
        }
        before = {path: (ROOT / path).stat().st_mtime_ns for path in paths}
        plan = asset_server.plan_import("tower", "laser_tower", "laser_tower_mk2")
        self.assertEqual(plan["status"], "planned")
        self.assertEqual(plan["exports"][0]["collection"], "tower_laser_mk2")
        self.assertEqual(plan["file_changes"], [
            {"path": "assets/models/towers/laser_tower_mk2.glb", "action": "replace"},
            {"path": "assets/models/towers/laser_tower_mk2.materials.json", "action": "replace"},
        ])
        self.assertEqual(plan["registry_changes"], [])
        self.assertEqual({path: (ROOT / path).stat().st_mtime_ns for path in paths}, before)

    def test_inactive_unknown_and_invalid_variant_plans_are_blocked(self):
        for kind, asset_id, output_name, message in (
            ("tower", "gumball", None, "candidate"),
            ("unit", "blue_sphere", None, "placeholder"),
            ("tower", "../laser_tower", None, "Unknown asset"),
            ("tower", "laser_tower", "../laser_tower_mk2", "Unknown output name"),
        ):
            with self.subTest(asset_id=asset_id, output_name=output_name):
                plan = asset_server.plan_import(kind, asset_id, output_name)
                self.assertEqual(plan["status"], "blocked")
                self.assertIn(message, plan["errors"][0])
                self.assertEqual(plan["file_changes"], [])

    def test_missing_source_and_output_conflicts(self):
        for statuses, expected in (
            (("missing", "present", "missing"), "Expected a Blender source"),
            (("lfs_pointer", "present", "missing"), "Git LFS pointer"),
            (("present", "conflict", "missing"), "Output conflict"),
        ):
            with self.subTest(statuses=statuses), mock.patch.object(
                asset_server, "file_status", side_effect=statuses,
            ):
                plan = asset_server.plan_import("unit", "windup_robot")
                self.assertEqual(plan["status"], "blocked")
                self.assertIn(expected, plan["errors"][0])
                self.assertEqual(plan["file_changes"], [])

        with mock.patch.object(asset_server, "file_status", side_effect=("present", "missing", "missing")):
            plan = asset_server.plan_import("unit", "windup_robot")
        self.assertEqual([change["action"] for change in plan["file_changes"]], ["create", "create"])

    def test_registry_source_cannot_escape_its_category(self):
        entry = {"kind": "unit", "id": "test", "status": "candidate",
                 "source": "art/blender/units/../../../tools/model_exports.json", "exports": []}
        with mock.patch.object(asset_server, "read_inventory", return_value=[entry]):
            info = asset_server.get_asset_info("unit", "test")
        self.assertEqual(info["status"], "error")
        self.assertIn("Unsafe project path", info["errors"][0])


@unittest.skipUnless(importlib.util.find_spec("mcp"), "Install asset_import_mcp_requirements.txt for stdio tests")
class AssetImportStdioTests(unittest.IsolatedAsyncioTestCase):
    async def test_stdio_tools_are_discoverable_and_return_structured_results(self):
        from mcp import Client, StdioServerParameters

        params = StdioServerParameters(
            command=sys.executable,
            args=["-B", str(ROOT / "tools" / "asset_import_mcp.py")],
            cwd=ROOT.parent,
            env={"PYTHONPATH": os.environ["PYTHONPATH"]} if "PYTHONPATH" in os.environ else None,
        )
        async with Client(params, mode="legacy") as client:
            tools = {tool.name: tool for tool in (await client.list_tools()).tools}
            self.assertEqual(set(tools), {"list_assets", "get_asset_info", "plan_import"})
            self.assertTrue(all(tool.annotations.read_only_hint for tool in tools.values()))
            self.assertEqual(tools["plan_import"].input_schema["properties"]["kind"]["enum"], ["tower", "unit"])
            result = await client.call_tool(
                "plan_import", {"kind": "tower", "asset_id": "laser_tower", "output_name": "laser_tower_mk2"},
            )
            self.assertFalse(result.is_error)
            self.assertEqual(result.structured_content["status"], "planned")
            result = await client.call_tool("plan_import", {"kind": "tower", "asset_id": "gumball"})
            self.assertEqual(result.structured_content["status"], "blocked")
