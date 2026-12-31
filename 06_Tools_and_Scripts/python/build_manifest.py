#!/usr/bin/env python3
"""Build/firmware manifest and freshness helper.

Subcommands:
  fw-write     validate firmware outputs and write firmware_manifest.json
  fw-check     verify firmware outputs/sources match firmware_manifest.json
  build-write  write build_manifest.json after a successful compile
  build-check  verify build inputs/options/tool/firmware match build_manifest.json

The manifest never records credentials or license settings.
"""
import argparse
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import time

SCHEMA_VERSION = 1
ROOT_TOKEN = "${PROJECT_ROOT}"
HEADER_EXTS = (".svh", ".vh", ".h", ".inc")
DEFAULT_FW_SOURCES = [
    "sw/src/crt0.s",
    "sw/src/core_init.h",
    "sw/src/core_lsu.s",
    "sw/src/linker.lcf",
    "sw/test_min.c",
]


def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def stable_hash(obj):
    blob = json.dumps(obj, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return sha256_bytes(blob)


def norm_path(path, project_root):
    ap = os.path.abspath(path)
    root = os.path.abspath(project_root)
    if ap == root:
        return ROOT_TOKEN
    if ap.startswith(root + os.sep):
        return ROOT_TOKEN + "/" + ap[len(root) + 1:].replace(os.sep, "/")
    return ap.replace(os.sep, "/")


def expand_vars(text, project_root):
    text = text.replace("${PROJECT_ROOT}", project_root)
    return os.path.expandvars(text)


def strip_comment(line):
    return re.sub(r"(^|\s)//.*$", "", line).strip()


def run_text(cmd, timeout=20):
    try:
        proc = subprocess.Popen(
            cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            universal_newlines=True)
        try:
            out, _ = proc.communicate(timeout=timeout)
        except Exception:
            proc.kill()
            out, _ = proc.communicate()
            return None, out or ""
        return proc.returncode, out or ""
    except OSError as exc:
        return None, str(exc)


def get_vcs_info(vcs_path):
    info = {"path": vcs_path, "version": "unknown", "build_date": ""}
    vcs_exe = vcs_path
    if not os.path.isabs(vcs_exe):
        for d in os.environ.get("PATH", "").split(os.pathsep):
            cand = os.path.join(d, vcs_exe)
            if os.path.isfile(cand):
                vcs_exe = cand
                break
    if not os.path.isfile(vcs_exe) or not os.access(vcs_exe, os.X_OK):
        return info
    rc, out = run_text([vcs_exe, "-ID"], timeout=20)
    for line in out.splitlines():
        if line.startswith("Compiler version") and "=" in line:
            info["version"] = line.split("=", 1)[1].strip()
        elif line.startswith("VCS Build Date"):
            info["build_date"] = line.split("=", 1)[1].strip()
    return info


def collect_filelist(fl_path, project_root, sources, filelists, incdirs,
                     macros, seen, errors):
    fl_abs = os.path.abspath(expand_vars(fl_path, project_root))
    if fl_abs in seen:
        return
    seen.add(fl_abs)
    if not os.path.isfile(fl_abs):
        errors.append("missing filelist: %s" % fl_abs)
        return
    filelists.add(norm_path(fl_abs, project_root))
    sources[norm_path(fl_abs, project_root)] = fl_abs
    base = os.path.dirname(fl_abs)
    with open(fl_abs, errors="ignore") as fh:
        for raw in fh:
            line = strip_comment(raw)
            if not line:
                continue
            if line.startswith("+incdir+"):
                for d in line[len("+incdir+"):].split("+"):
                    d = expand_vars(d.strip(), project_root)
                    if not d:
                        continue
                    if not os.path.isabs(d):
                        d = os.path.normpath(os.path.join(base, d))
                    incdirs.add(os.path.abspath(d))
            elif line.startswith("+define+"):
                for item in line[len("+define+"):].split("+"):
                    if item:
                        macros.add(item)
            elif line.startswith("-f ") or line.startswith("-F "):
                sub = expand_vars(line[2:].strip(), project_root)
                if not os.path.isabs(sub):
                    sub = os.path.normpath(os.path.join(base, sub))
                collect_filelist(sub, project_root, sources, filelists,
                                 incdirs, macros, seen, errors)
            elif line.startswith("-") or line.startswith("+"):
                continue
            else:
                for token in line.split():
                    token = expand_vars(token, project_root)
                    if not os.path.isabs(token):
                        token = os.path.normpath(os.path.join(base, token))
                    ap = os.path.abspath(token)
                    if not os.path.isfile(ap):
                        errors.append("missing source in filelist: %s" % ap)
                    sources[norm_path(ap, project_root)] = ap


def collect_build_state(args):
    project_root = os.path.abspath(args.project_root)
    sources = {}
    filelists = set()
    incdirs = set()
    macros = set()
    errors = []
    seen = set()

    collect_filelist(args.filelist, project_root, sources, filelists,
                     incdirs, macros, seen, errors)
    for extra in args.source:
        ap = os.path.abspath(expand_vars(extra, project_root))
        if not os.path.isfile(ap):
            errors.append("missing extra source: %s" % ap)
        sources[norm_path(ap, project_root)] = ap

    for incdir in sorted(incdirs):
        if not os.path.isdir(incdir):
            errors.append("missing include dir: %s" % incdir)
            continue
        for root, dirs, files in os.walk(incdir):
            dirs[:] = sorted(d for d in dirs
                             if d not in (".git", "work", "csrc"))
            for name in sorted(files):
                if name.endswith(HEADER_EXTS):
                    ap = os.path.join(root, name)
                    sources[norm_path(ap, project_root)] = ap

    vcs_args = []
    if args.vcs_args_string:
        vcs_args.extend(shlex.split(args.vcs_args_string))
    vcs_args.extend(args.vcs_arg or [])
    norm_args = []
    for arg in vcs_args:
        arg = arg.replace(project_root, ROOT_TOKEN)
        norm_args.append(arg)
        if arg.startswith("+define+"):
            for item in arg[len("+define+"):].split("+"):
                if item:
                    macros.add(item)
    for item in (args.macro or []):
        macros.add(item)

    files_hash = {}
    for rel in sorted(sources):
        ap = sources[rel]
        if not os.path.isfile(ap):
            errors.append("missing input file: %s" % ap)
        else:
            files_hash[rel] = sha256_file(ap)

    fw_manifest = os.path.join(os.path.abspath(args.firmware_dir),
                               "firmware_manifest.json")
    fw_info = {"manifest": norm_path(fw_manifest, project_root),
               "firmware_id": None, "present": False}
    if os.path.isfile(fw_manifest):
        try:
            with open(fw_manifest) as fh:
                fw_data = json.load(fh)
            fw_info["firmware_id"] = fw_data.get("firmware_id")
            fw_info["present"] = True
        except Exception as exc:
            errors.append("cannot read firmware manifest: %s" % exc)

    vcs_info = get_vcs_info(args.vcs)
    payload = {
        "schema_version": SCHEMA_VERSION,
        "vcs_version": vcs_info["version"],
        "vcs_build_date": vcs_info["build_date"],
        "vcs_args": norm_args,
        "macros": sorted(macros),
        "cov": int(args.cov),
        "filelists": sorted(filelists),
        "include_dirs": sorted(norm_path(d, project_root) for d in incdirs),
        "files": files_hash,
        "firmware_id": fw_info.get("firmware_id"),
    }
    return payload, vcs_info, fw_info, errors


def write_json_atomic(path, data):
    directory = os.path.dirname(os.path.abspath(path))
    if directory and not os.path.isdir(directory):
        os.makedirs(directory)
    tmp = path + ".tmp.%d" % os.getpid()
    with open(tmp, "w") as fh:
        json.dump(data, fh, indent=2, sort_keys=True)
        fh.write("\n")
    os.replace(tmp, path)


def cmd_build_write(args):
    payload, vcs_info, fw_info, errors = collect_build_state(args)
    if errors:
        for e in errors:
            print("[build-manifest] ERROR: %s" % e, file=sys.stderr)
        return 1
    simv = os.path.join(os.path.abspath(args.work_dir), args.simv_name)
    if not os.path.isfile(simv) or not os.access(simv, os.X_OK):
        print("[build-manifest] ERROR: %s missing or not executable" % simv,
              file=sys.stderr)
        return 1
    build_id = stable_hash(payload)
    manifest = {
        "schema_version": SCHEMA_VERSION,
        "created_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "build_id": build_id,
        "vcs": vcs_info,
        "vcs_args": payload["vcs_args"],
        "macros": payload["macros"],
        "cov": payload["cov"],
        "filelists": payload["filelists"],
        "include_dirs": payload["include_dirs"],
        "inputs": {
            "file_count": len(payload["files"]),
            "files": payload["files"],
        },
        "firmware": fw_info,
    }
    write_json_atomic(args.manifest, manifest)
    print(build_id)
    return 0


def cmd_build_check(args):
    payload, vcs_info, fw_info, errors = collect_build_state(args)
    if errors:
        for e in errors:
            print("[build-check] STALE: %s" % e)
        return 1
    if not os.path.isfile(args.manifest):
        print("[build-check] STALE: manifest missing: %s" % args.manifest)
        return 1
    try:
        with open(args.manifest) as fh:
            manifest = json.load(fh)
    except Exception as exc:
        print("[build-check] STALE: cannot read manifest: %s" % exc)
        return 1
    expected_id = stable_hash(payload)
    if manifest.get("build_id") != expected_id:
        print("[build-check] STALE: inputs/options/tool/firmware changed "
              "(manifest=%s current=%s)" %
              (manifest.get("build_id"), expected_id))
        return 1
    simv = os.path.join(os.path.abspath(args.work_dir), args.simv_name)
    if not os.path.isfile(simv) or not os.access(simv, os.X_OK):
        print("[build-check] STALE: %s missing or not executable" % simv)
        return 1
    print("[build-check] FRESH build_id=%s" % expected_id)
    return 0


def validate_elf(path):
    if not os.path.isfile(path) or os.path.getsize(path) == 0:
        return "missing or empty ELF: %s" % path
    with open(path, "rb") as fh:
        if fh.read(4) != b"\x7fELF":
            return "invalid ELF magic: %s" % path
    return None


def validate_pat(path):
    if not os.path.isfile(path) or os.path.getsize(path) == 0:
        return "missing or empty pat: %s" % path
    line_re = re.compile(r"^@[0-9a-fA-F]+\s+([0-9a-fA-F]{8}\s*)+$")
    n = 0
    with open(path, errors="ignore") as fh:
        for line in fh:
            s = line.strip()
            if not s:
                continue
            if not line_re.match(s):
                return "invalid pat line in %s: %s" % (path, s[:60])
            n += 1
    if n == 0:
        return "pat contains no data: %s" % path
    return None


def get_cc_version(cc):
    rc, out = run_text([cc, "--version"], timeout=15)
    if rc != 0 or not out.strip():
        return None
    return out.splitlines()[0].strip()


def resolve_under(base, path):
    if os.path.isabs(path):
        return os.path.abspath(path)
    return os.path.abspath(os.path.join(base, path))


def file_record(path, base_for_display):
    return {
        "file": os.path.relpath(path, base_for_display).replace(os.sep, "/"),
        "size": os.path.getsize(path),
        "sha256": sha256_file(path),
    }


def cmd_fw_write(args):
    project_root = os.path.abspath(args.project_root)
    build_dir = os.path.abspath(args.build_dir)
    elf = resolve_under(build_dir, args.elf)
    inst = resolve_under(build_dir, args.inst)
    data = resolve_under(build_dir, args.data)
    errors = []
    for check in (validate_elf(elf), validate_pat(inst), validate_pat(data)):
        if check:
            errors.append(check)
    sources_arg = args.source or DEFAULT_FW_SOURCES
    source_hashes = {}
    for s in sources_arg:
        ap = s if os.path.isabs(s) else os.path.abspath(
            os.path.join(project_root, s))
        if not os.path.isfile(ap):
            errors.append("missing firmware source: %s" % ap)
        else:
            source_hashes[norm_path(ap, project_root)] = sha256_file(ap)
    cc_version = get_cc_version(args.cc)
    if cc_version is None:
        errors.append("cannot get compiler version from: %s" % args.cc)
    if errors:
        for e in errors:
            print("[fw-manifest] ERROR: %s" % e, file=sys.stderr)
        return 1
    outputs = {
        "elf": file_record(elf, build_dir),
        "inst_pat": file_record(inst, build_dir),
        "data_pat": file_record(data, build_dir),
    }
    flags = {
        "cflags": args.cflags,
        "linkflags": args.linkflags,
        "libs": args.libs,
    }
    tool = {"cc": args.cc, "version": cc_version}
    payload = {
        "schema_version": SCHEMA_VERSION,
        "tool": tool,
        "flags": flags,
        "sources": source_hashes,
        "outputs": outputs,
    }
    firmware_id = stable_hash(payload)
    manifest = dict(payload)
    manifest["firmware_id"] = firmware_id
    manifest["created_at"] = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    manifest["validated"] = True
    manifest_path = args.manifest or os.path.join(
        build_dir, "firmware_manifest.json")
    write_json_atomic(manifest_path, manifest)
    print(firmware_id)
    return 0


def cmd_fw_check(args):
    project_root = os.path.abspath(args.project_root)
    build_dir = os.path.abspath(args.build_dir)
    manifest_path = args.manifest or os.path.join(
        build_dir, "firmware_manifest.json")
    if not os.path.isfile(manifest_path):
        print("[fw-check] STALE: firmware manifest missing: %s" % manifest_path)
        return 1
    try:
        with open(manifest_path) as fh:
            manifest = json.load(fh)
    except Exception as exc:
        print("[fw-check] STALE: cannot read firmware manifest: %s" % exc)
        return 1
    errors = []
    outputs = manifest.get("outputs", {})
    for key in ("elf", "inst_pat", "data_pat"):
        rec = outputs.get(key)
        if not rec:
            errors.append("manifest missing output record: %s" % key)
            continue
        ap = resolve_under(build_dir, rec.get("file", ""))
        if not os.path.isfile(ap):
            errors.append("missing output: %s" % ap)
            continue
        if sha256_file(ap) != rec.get("sha256"):
            errors.append("output hash mismatch: %s" % ap)
    if not errors:
        for check in (validate_elf(resolve_under(build_dir, outputs["elf"]["file"])),
                      validate_pat(resolve_under(build_dir, outputs["inst_pat"]["file"])),
                      validate_pat(resolve_under(build_dir, outputs["data_pat"]["file"]))):
            if check:
                errors.append(check)
    recorded_sources = manifest.get("sources", {})
    for rel, old_hash in recorded_sources.items():
        ap = rel.replace(ROOT_TOKEN, project_root)
        if not os.path.isfile(ap):
            errors.append("missing recorded source: %s" % rel)
        elif sha256_file(ap) != old_hash:
            errors.append("source hash mismatch: %s" % rel)
    tool = manifest.get("tool", {})
    cc_version = get_cc_version(tool.get("cc", "")) if tool.get("cc") else None
    if cc_version is None:
        errors.append("cannot check compiler version: %s" % tool.get("cc"))
    elif cc_version != tool.get("version"):
        errors.append("compiler version changed: %s -> %s" %
                      (tool.get("version"), cc_version))
    if errors:
        for e in errors:
            print("[fw-check] STALE: %s" % e)
        return 1
    print("[fw-check] FRESH firmware_id=%s" % manifest.get("firmware_id"))
    return 0


def build_parser():
    ap = argparse.ArgumentParser(description=__doc__)
    sub = ap.add_subparsers(dest="cmd")

    def add_build_common(p):
        p.add_argument("--project-root", required=True)
        p.add_argument("--work-dir", required=True)
        p.add_argument("--filelist", required=True)
        p.add_argument("--source", action="append", default=[])
        p.add_argument("--vcs", required=True)
        p.add_argument("--vcs-arg", action="append", default=[])
        p.add_argument("--vcs-args-string", default="")
        p.add_argument("--macro", action="append", default=[])
        p.add_argument("--cov", default="0")
        p.add_argument("--firmware-dir", required=True)
        p.add_argument("--manifest", required=True)
        p.add_argument("--simv-name", default="simv_uvm")

    p = sub.add_parser("build-write")
    add_build_common(p)
    p.set_defaults(func=cmd_build_write)
    p = sub.add_parser("build-check")
    add_build_common(p)
    p.set_defaults(func=cmd_build_check)

    p = sub.add_parser("fw-write")
    p.add_argument("--project-root", required=True)
    p.add_argument("--build-dir", required=True)
    p.add_argument("--elf", default="test_min.elf")
    p.add_argument("--inst", default="inst.pat")
    p.add_argument("--data", default="data.pat")
    p.add_argument("--cc", required=True)
    p.add_argument("--cflags", default="")
    p.add_argument("--linkflags", default="")
    p.add_argument("--libs", default="")
    p.add_argument("--source", action="append", default=[])
    p.add_argument("--manifest", default="")
    p.set_defaults(func=cmd_fw_write)

    p = sub.add_parser("fw-check")
    p.add_argument("--project-root", required=True)
    p.add_argument("--build-dir", required=True)
    p.add_argument("--manifest", default="")
    p.set_defaults(func=cmd_fw_check)
    return ap


def main():
    ap = build_parser()
    args = ap.parse_args()
    if not getattr(args, "func", None):
        ap.print_help()
        return 1
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
