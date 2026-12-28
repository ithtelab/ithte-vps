#!/usr/bin/env python3
"""按归档摘要匹配本地官方包，只读核对所有版本，不联网、不解压到磁盘。"""

import argparse
import csv
import hashlib
from pathlib import Path
import tarfile

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "catalog/cloudmonitor.tsv"
FILES = (
    "VERSION", "bin/argusagent", "bin/dmidecode", "cloudmonitor.usr",
    "cloudmonitor.service.usr", "cloudmonitorCtl.sh",
    "local_data/conf/agent.properties", "local_data/conf/lokiTask.json",
    "local_data/conf/moduleTask.json", "local_data/conf/receiveTask.json",
    "local_data/conf/scriptTask.json",
)
DIRS = {"cloudmonitor", "cloudmonitor/bin", "cloudmonitor/module",
        "cloudmonitor/local_data", "cloudmonitor/local_data/conf"}


def digest(stream):
    value = hashlib.sha256()
    for chunk in iter(lambda: stream.read(1024 * 1024), b""):
        value.update(chunk)
    return value.hexdigest()


def verify(stream, row):
    version, arch, manifest, unit, archive, url = row
    suffix = {"linux-amd64": "linux64", "linux-arm64": "arm64"}[arch]
    if url != f"https://cms-download.aliyun.com/Argus/{version}/cloudmonitor_{suffix}.tar.gz":
        raise ValueError("地址与版本或架构不一致")
    expected = DIRS | {"cloudmonitor/" + name for name in (*FILES, "agent.status")}
    with tarfile.open(fileobj=stream, mode="r:gz") as package:
        members = package.getmembers()
        if len(members) != len(expected) or {m.name for m in members} != expected:
            raise ValueError("目录结构或文件数量有变化")
        for item in members:
            if not (item.isdir() if item.name in DIRS else item.isreg()):
                raise ValueError("文件类型有变化")
            if item.uid or item.gid or item.mode & 0o6000:
                raise ValueError("所属用户或权限有变化")
            if item.name == "cloudmonitor/agent.status":
                if item.mode & 0o111 or item.size:
                    raise ValueError("运行状态文件不是不可执行的空文件")
            elif item.mode & 0o022:
                raise ValueError("出现非独占写权限")

        def read_file(name):
            return package.extractfile("cloudmonitor/" + name)

        info = read_file("VERSION").readline().decode("ascii").split()
        if info[2] != version or info[-1] != arch:
            raise ValueError("包内版本字段不一致")
        listing = "".join(f"{digest(read_file(name))}  {name}\n" for name in FILES)
        if hashlib.sha256(listing.encode("ascii")).hexdigest() != manifest:
            raise ValueError("固定文件摘要不匹配")
        service = read_file("cloudmonitor.service.usr").read()
        service = service.replace(b"BASE_PATH", b"/usr/local/cloudmonitor")
        if hashlib.sha256(service).hexdigest() != unit:
            raise ValueError("服务文件摘要不匹配")
    print(f"OK  {version}  {arch}  {archive[:12]}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path, help="清单内全部原始 tar.gz 包，可使用任意本地文件名")
    args = parser.parse_args()
    with CATALOG.open(encoding="utf-8", newline="") as source:
        entries = {}
        for row in csv.reader(source, delimiter="\t"):
            if not row or row[0].startswith("#"):
                continue
            if len(row) != 6 or row[4] in entries:
                parser.error("归档清单字段数不正确或重复")
            entries[row[4]] = row
    for path in args.archives:
        if path.is_symlink() or not path.is_file():
            parser.error(f"仅接受本地普通文件 {path.name}")
        with path.open("rb") as stream:
            row = entries.pop(digest(stream), None)
            if row is None:
                parser.error(f"未收录或重复的归档 {path.name}")
            stream.seek(0)
            try:
                verify(stream, row)
            except (ValueError, tarfile.TarError, OSError, KeyError, IndexError) as exc:
                parser.error(f"{path.name} 核对失败，{exc}")
    if entries:
        parser.error("缺少 " + ", ".join(" ".join(r[:2]) for r in entries.values()))


if __name__ == "__main__":
    main()
