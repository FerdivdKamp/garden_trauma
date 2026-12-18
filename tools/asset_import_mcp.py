"""Inspect registered Garden Trauma tower and unit models over MCP stdio."""

import os
from pathlib import Path
from typing import Any, Literal

from asset_pipeline import DEFAULT_ROOT, export_destination
from export_models import load_models


AssetKind = Literal["tower", "unit"]
INVENTORY = Path("tools/model_exports.json")
LFS_HEADER = b"version https://git-lfs.github.com/spec/v1"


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


def create_server():
    from mcp.server.mcpserver import MCPServer
    from mcp.types import ToolAnnotations

    server = MCPServer("Garden Trauma Asset Imports")
    annotations = ToolAnnotations(read_only_hint=True, open_world_hint=False)
    for tool in (list_assets, get_asset_info, plan_import):
        server.tool(annotations=annotations, structured_output=True)(tool)
    return server


if __name__ == "__main__":
    create_server().run(transport="stdio")
