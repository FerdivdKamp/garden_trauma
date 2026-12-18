"""Validate, import, and verify Garden Trauma tower and unit models over MCP stdio."""

from contextlib import contextmanager
import json
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory
from typing import Any, Literal

from asset_pipeline import DEFAULT_ROOT, blender_executable, export_asset, export_destination, run_blender
from export_models import load_models


AssetKind = Literal["tower", "unit"]
INVENTORY = Path("tools/model_exports.json")
LFS_HEADER = b"version https://git-lfs.github.com/spec/v1"
CHECK_SCRIPT = "res://tools/check_asset_models.gd"
PROJECT_CHECKS = {
    "tower": ("test_asset_material_import.gd", "test_tower_upgrades.gd", "test_water_rocket.gd"),
    "unit": ("test_asset_material_import.gd", "test_robot_walk.gd", "test_vehicle_units.gd"),
}


def project_path(relative: Path, folder: Path) -> Path:
    """Keep inventory paths inside their expected folder and reject redirects."""
    if relative.anchor or ".." in relative.parts or not relative.is_relative_to(folder):
        raise ValueError(f"Unsafe project path: {relative.as_posix()} (expected under {folder.as_posix()})")
    if os.name == "nt":
        # Reject device names and alternate data streams before touching the filesystem.
        is_reserved = getattr(os.path, "isreserved", Path.is_reserved)
        if any(":" in part or is_reserved(Path(part)) for part in relative.parts):
            raise ValueError(f"Reserved project path: {relative.as_posix()}")
    location = DEFAULT_ROOT / relative
    if location.resolve() != location:
        raise ValueError(f"Redirected project path: {relative.as_posix()}")
    return location


def file_status(path: Path) -> str:
    if not path.exists():
        return "missing"
    if not path.is_file():
        return "conflict"
    with path.open("rb") as file:
        if file.read(len(LFS_HEADER)) == LFS_HEADER:
            return "lfs_pointer"
    return "present"


def inspect_model(model: dict) -> dict:
    kind, asset_id, status = (model[key] for key in ("kind", "id", "status"))
    source_name = model.get("source")
    source_status = "unregistered"
    exports = []
    warnings = []
    errors = []
    if source_name is not None:
        if not isinstance(source_name, str) or not source_name:
            raise ValueError(f"Invalid Blender source for {kind}/{asset_id}")
        source = project_path(Path(source_name), Path("art/blender") / (kind + "s"))
        base_destination = export_destination(DEFAULT_ROOT, source, require_source=False)
        source_status = file_status(source)
        if source_status == "lfs_pointer":
            errors.append(f"{source_name} is a Git LFS pointer. Fetch the file with git lfs pull.")
        elif source_status != "present":
            errors.append(f"Expected a Blender source file at {source_name} ({source_status}).")
        for item in model["exports"]:
            destination = base_destination
            if item.get("output_name"):
                destination = export_destination(DEFAULT_ROOT, source, item["output_name"],
                                                 require_source=False)
            files = []
            for output in (destination, destination.with_suffix(".materials.json")):
                relative = output.relative_to(DEFAULT_ROOT)
                state = file_status(project_path(relative, Path("assets/models") / (kind + "s")))
                files.append({"path": relative.as_posix(), "status": state})
            exports.append({"collection": item.get("collection"), "output_name": destination.stem,
                            "files": files})
    if status != "active":
        warnings.append(f"{kind}/{asset_id} is {status} and has no active exports.")
    return {"kind": kind, "id": asset_id, "status": status, "source": source_name,
            "source_status": source_status, "note": model.get("note", ""), "exports": exports,
            "warnings": warnings, "errors": errors}


def read_inventory() -> list[dict]:
    path = project_path(INVENTORY, Path("tools"))
    return load_models(path, root=DEFAULT_ROOT, require_sources=False)


def list_assets(kind: AssetKind | None = None) -> dict[str, Any]:
    """List registered tower and unit models, collections, and local file status."""
    assets = []
    errors = []
    try:
        for model in read_inventory():
            if kind is None or model["kind"] == kind:
                assets.append(inspect_model(model))
    except (OSError, ValueError, RuntimeError) as exc:
        errors.append(str(exc))
    return {"status": "error" if errors else "ok", "assets": assets, "errors": errors}


def get_asset_info(kind: AssetKind, asset_id: str) -> dict[str, Any]:
    """Inspect one registered model by kind and gameplay definition ID."""
    try:
        for model in read_inventory():
            if (model["kind"], model["id"]) == (kind, asset_id):
                return {"status": "ok", "asset": inspect_model(model), "errors": []}
    except (OSError, ValueError, RuntimeError) as exc:
        return {"status": "error", "asset": None, "errors": [str(exc)]}
    return {"status": "error", "asset": None,
            "errors": [f"Unknown asset {kind}/{asset_id}. Use list_assets to find registered IDs."]}


def plan_import(kind: AssetKind, asset_id: str, output_name: str | None = None) -> dict[str, Any]:
    """Preview file changes for registered active exports. Select a variant by output name."""
    info = get_asset_info(kind, asset_id)
    asset = info["asset"]
    errors = info["errors"].copy()
    warnings = []
    exports = []
    changes = []
    if asset:
        errors.extend(asset["errors"])
        warnings.extend(asset["warnings"])
        exports = [item for item in asset["exports"]
                   if output_name is None or item["output_name"] == output_name]
        if asset["status"] != "active":
            errors.append(f"Choose an active asset. {kind}/{asset_id} is {asset['status']}.")
        elif not exports:
            errors.append(f"Unknown output name {output_name!r}. Use get_asset_info to find valid outputs.")
        for item in exports:
            for file in item["files"]:
                path, state = file["path"], file["status"]
                if state in ("present", "missing"):
                    changes.append({"path": path, "action": "replace" if state == "present" else "create"})
                else:
                    errors.append(f"Output conflict at {path} ({state}). Restore a regular file before export.")
    return {"status": "blocked" if errors else "planned", "asset": asset, "exports": exports,
            "file_changes": changes if not errors else [], "registry_changes": [],
            "warnings": warnings, "errors": errors}


def record_output(result: dict, label: str, output: str) -> None:
    result["diagnostics"].append({"step": label, "output": output})
    for line in output.splitlines():
        if line.startswith(("[WARN]", "WARNING:")):
            result["warnings"].append(line)


def asset_operation(kind: AssetKind, asset_id: str, output_name: str | None) -> dict:
    result = plan_import(kind, asset_id, output_name)
    result.update(diagnostics=[], changed_paths=[])
    return result


def validate_asset(kind: AssetKind, asset_id: str, output_name: str | None = None) -> dict[str, Any]:
    """Run Blender checks on the selected registered collections without exporting."""
    result = asset_operation(kind, asset_id, output_name)
    if result["errors"]:
        return result
    try:
        executable = blender_executable(os.environ.get("GARDEN_BLENDER_EXE"))
        source = DEFAULT_ROOT / result["asset"]["source"]
        for item in result["exports"]:
            args = ["validate", "--asset-kind", kind]
            if item["collection"]:
                args.extend(("--collection", item["collection"]))
            code, output = run_blender(source, executable, *args)
            record_output(result, item["output_name"], output)
            if code:
                details = [line for line in output.splitlines() if line.startswith("[ERROR]")]
                result["errors"].append(f"{item['output_name']}: Blender validation failed (exit {code}). "
                                        + " ".join(details or output.splitlines()[-4:]))
    except (OSError, ValueError, RuntimeError) as exc:
        result["errors"].append(str(exc))
    result["status"] = "blocked" if result["errors"] else "validated"
    return result


@contextmanager
def import_workspace():
    cache = project_path(Path(".godot"), Path(".godot"))
    cache.mkdir(exist_ok=True)
    lock = cache / "garden-assets.lock"
    try:
        lock.mkdir()
    except FileExistsError as exc:
        raise RuntimeError("An asset import or verification already holds .godot/garden-assets.lock.") from exc
    try:
        yield cache
    finally:
        lock.rmdir()


def publish_files(result: dict, staging: Path) -> None:
    """Back up generated outputs so a failed replacement can restore the whole selection."""
    pending = []
    for index, change in enumerate(result["file_changes"]):
        relative = Path(change["path"])
        target = project_path(relative, Path("assets/models") / (result["asset"]["kind"] + "s"))
        current = file_status(target)
        expected = "present" if change["action"] == "replace" else "missing"
        if current != expected:
            raise RuntimeError(f"Ran into a changed destination at {relative.as_posix()}. Plan again.")
        staged = staging / target.name
        backup = None
        if current == "present":
            if staged.read_bytes() == target.read_bytes():
                continue
            backup = staging / f"backup-{index}"
            shutil.copy2(target, backup)
        target.parent.mkdir(parents=True, exist_ok=True)
        pending.append((staged, target, backup, relative.as_posix()))

    published = []
    try:
        # Publish manifests first so Godot's file watcher can read the matching sidecar.
        for staged, target, backup, relative in sorted(pending, key=lambda item: item[1].suffix == ".glb"):
            staged.replace(target)
            published.append((target, backup, relative))
    except OSError:
        for target, backup, relative in reversed(published):
            try:
                if backup is None:
                    target.unlink()
                else:
                    backup.replace(target)
            except OSError as exc:
                result["changed_paths"].append(relative)
                recovery = ""
                if backup is not None:
                    recovery_path = staging.parent / f"{staging.name}-{backup.name}"
                    try:
                        backup.replace(recovery_path)
                        recovery = f" Previous file saved at {recovery_path}."
                    except OSError as recovery_error:
                        recovery = f" Could not retain a backup: {recovery_error}"
                result["errors"].append(f"Could not roll back {relative}: {exc}.{recovery}")
        raise
    result["changed_paths"].extend(relative for _, _, relative in published)


def godot_executable() -> str:
    configured = os.environ.get("GARDEN_GODOT_EXE")
    if configured and Path(configured).is_file():
        return str(Path(configured).resolve())
    executable = shutil.which(configured or "godot")
    if executable is None:
        raise ValueError("Godot executable not found. Set GARDEN_GODOT_EXE or add godot to PATH.")
    return executable


def check_manifest(path: Path) -> None:
    manifest = json.loads(path.read_text(encoding="utf-8"))
    if (not isinstance(manifest, dict) or manifest.get("schema_version") != 1
            or not isinstance(manifest.get("materials"), list)):
        raise ValueError(f"{path.name} is not a version 1 material manifest.")


def run_godot(result: dict, executable: str, label: str, *args: str,
              project_dir: Path | None = None) -> None:
    process = subprocess.run(
        [executable, "--headless", "--path", str(project_dir or DEFAULT_ROOT), *args],
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300, check=False,
    )
    output = "\n".join(part for part in (process.stdout.strip(), process.stderr.strip()) if part)
    record_output(result, label, output)
    errors = []
    addon_message = "ERROR: Plugin is not attached to debugger."
    for line in map(str.strip, output.splitlines()):
        if not line.startswith(("ERROR:", "SCRIPT ERROR:", "Parse Error:")):
            continue
        # SceneTree scripts can finish their checks and still report resource cleanup at shutdown.
        cleanup = line.startswith("ERROR: ") and " resources still in use at exit " in line
        if not process.returncode and (cleanup or ("--import" in args and line == addon_message)):
            result["warnings"].append(line.removeprefix("ERROR: "))
        else:
            errors.append(line)
    if process.returncode or errors:
        raise RuntimeError(f"{label} failed (exit {process.returncode}): "
                           + " ".join(errors[:5] or output.splitlines()[-5:]))


def import_models(kind: AssetKind, asset_id: str, output_name: str | None, mode: str) -> dict:
    result = asset_operation(kind, asset_id, output_name)
    if result["errors"]:
        return result
    try:
        with import_workspace() as cache:
            # Replan under the lock so simultaneous MCP calls cannot use stale file status.
            result = asset_operation(kind, asset_id, output_name)
            if result["errors"]:
                return result
            if mode == "create" and any(item["action"] == "replace" for item in result["file_changes"]):
                raise ValueError("Create mode requires unused output paths. Select an output or use reimport.")
            if mode == "reimport" and not any(item["action"] == "replace" for item in result["file_changes"]):
                raise ValueError("No outputs exist for this selection. Use create for a first import.")
            blender = blender_executable(os.environ.get("GARDEN_BLENDER_EXE"))
            godot = godot_executable()
            source = DEFAULT_ROOT / result["asset"]["source"]
            with TemporaryDirectory(prefix="asset-import-", dir=cache) as directory:
                staging = Path(directory)
                # The raw GLB check must also work before the main project's assets have been imported.
                (staging / "project.godot").write_text("config_version=5\n", encoding="utf-8")
                shutil.copyfile(DEFAULT_ROOT / "tools/check_asset_models.gd", staging / "check_asset_models.gd")
                glbs = []
                for item in result["exports"]:
                    glb, output = export_asset(DEFAULT_ROOT, source, blender, item["collection"],
                                               item["output_name"], staging_dir=staging)
                    record_output(result, item["output_name"], output)
                    check_manifest(glb.with_suffix(".materials.json"))
                    glbs.append(str(glb))
                run_godot(result, godot, "Check staged GLBs", "--script", "res://check_asset_models.gd",
                          "--", "staged", *glbs, project_dir=staging)
                publish_files(result, staging)
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        result["errors"].append(str(exc))
    result["status"] = "blocked" if result["errors"] else "imported"
    return result


def import_tower(asset_id: str, mode: Literal["create", "reimport"], output_name: str | None = None) -> dict[str, Any]:
    """Export a registered active tower through Blender and publish validated GLB/manifest pairs."""
    return import_models("tower", asset_id, output_name, mode)


def import_unit(asset_id: str, mode: Literal["create", "reimport"], output_name: str | None = None) -> dict[str, Any]:
    """Export a registered active enemy through Blender and publish validated GLB/manifest pairs."""
    return import_models("unit", asset_id, output_name, mode)


def verify_import(kind: AssetKind, asset_id: str, output_name: str | None = None) -> dict[str, Any]:
    """Run headless Godot import, load the selected models, and run related project checks."""
    result = asset_operation(kind, asset_id, output_name)
    if result["errors"]:
        return result
    try:
        with import_workspace():
            result = asset_operation(kind, asset_id, output_name)
            if result["errors"]:
                return result
            glbs = []
            for change in result["file_changes"]:
                if change["action"] == "create":
                    raise ValueError(f"{change['path']} is missing. Import the asset first.")
                path = change["path"]
                if path.endswith(".glb"):
                    glbs.append("res://" + path)
                else:
                    check_manifest(DEFAULT_ROOT / path)
            godot = godot_executable()
            run_godot(result, godot, "Godot editor import", "--quiet", "--import")
            run_godot(result, godot, "Load imported models", "--script", CHECK_SCRIPT, "--", "imported", *glbs)
            for script in PROJECT_CHECKS[kind]:
                run_godot(result, godot, script, "--script", f"res://tests/{script}")
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        result["errors"].append(str(exc))
    result["status"] = "blocked" if result["errors"] else "verified"
    return result


def create_server():
    from mcp.server.mcpserver import MCPServer
    from mcp.types import ToolAnnotations

    server = MCPServer("Garden Trauma Asset Imports")
    annotations = ToolAnnotations(read_only_hint=True, open_world_hint=False)
    for tool in (list_assets, get_asset_info, plan_import, validate_asset):
        server.tool(annotations=annotations, structured_output=True)(tool)
    for tool in (import_tower, import_unit, verify_import):
        server.tool(annotations=ToolAnnotations(read_only_hint=False, open_world_hint=False),
                    structured_output=True)(tool)
    return server


if __name__ == "__main__":
    create_server().run(transport="stdio")
