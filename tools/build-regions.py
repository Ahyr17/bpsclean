"""Build a historical crosswalk from two regulation annexes. See release-audit.md."""
import csv
import hashlib
import re
import subprocess
import sys
from pathlib import Path

DIGESTS = {
    "bps": "981142baffdf44ebef312281173a1e780a1717ae1e82d0aafc9ff5713982748f",
    "kem": "c8482835fcf71b808985f6e580d088c1e921a6e67f1a871f444bccfd1b415882",
}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def pages(folder, name):
    pdf = folder / (name + ".pdf")
    require(hashlib.sha256(pdf.read_bytes()).hexdigest() == DIGESTS[name],
            "Unexpected source document: " + name)
    cmd = 'writeLines(pdftools::pdf_text(commandArgs(TRUE)[1]), sep="\\f")'
    data = subprocess.check_output(["Rscript", "--vanilla", "-e", cmd, str(pdf)])
    return data.decode("utf-8").replace("\r", "").split("\f")


def add(table, code, value):
    require(table.setdefault(code, value) == value, "Conflicting entry: " + str(code))


def normalize(s):
    return re.sub("[^A-Z]", "", s.replace("ADM. ", "").replace("KEP. ", "KEPULAUAN ")
                  .replace("DI YOGYAKARTA", "DAERAH ISTIMEWA YOGYAKARTA"))


def build(bps, kem):
    provinces, districts, areas = {}, {}, {}
    # Table headers carry the province code, including 62 for Kalimantan Tengah.
    header = re.compile(r"Provinsi\s*:\s*\[\s*(\d\d)\]\s*(.*?)\s*Kabupaten\s*:"
                        r"\s*\[(\d{4})\] *(.+?)\n[ \t]*\n", re.S)
    for page in bps:
        m = header.search(page)
        if not m:
            continue
        prov, province, code, name = m.groups()
        require(code.startswith(prov), code)
        add(provinces, prov, " ".join(province.split()))
        name = " ".join(name.split())
        if all(len(word) == 1 for word in name.split()):
            name = name.replace(" ", "")
        add(districts, code, name)
        areas.setdefault(code, []).append(page)

    admin, targets = {}, {}
    for code, name in re.findall(r"^\s*\d+\s+(\d\d)\s+([A-Z .]+?)\s+\d", kem[5], re.M):
        add(admin, normalize(name), code)
    require(len(admin) == len(provinces) == 34, "Province count")
    require(len(districts) == 514, "BPS district count")
    row = re.compile(r"^\s*\d+\s+(\d\d\.\d\d)\s+(KAB\.?|KOTA)\s+([A-Z].+?)\s+\d", re.M)
    for page in kem:
        for code, kind, name in row.findall(page):
            add(targets, (code[:2], kind == "KOTA", normalize(name)), code)
    require(len(targets) == 514, "Administrative district count")

    # Explicit spelling differences, each corroborated by a shared subdistrict.
    aliases = {
        "TOBA": ("TOBA SAMOSIR", "BALIGE"),
        "PADANGSIDIMPUAN": ("PADANG SIDEMPUAN", "PADANGSIDIMPUAN TENGGARA"),
        "SIAU TAGULANDANG BIARO": ("KEP. SIAU TAGULANDANG BIARO", "SIAU BARAT"),
        "PANGKAJENE DAN KEPULAUAN": ("PANGKAJENE KEPULAUAN", "LIUKANG TANGAYA"),
        "POHUWATO": ("PAHUWATO", "POPAYATO"),
    }
    result = [(c, admin[normalize(n)], n, "province", c)
              for c, n in sorted(provinces.items())]
    # BPS annex, coding rules on PDF page 1058. City suffixes start at 71.
    for code, name in sorted(districts.items()):
        prov = code[:2]
        city = int(code[2:]) >= 71
        equivalent, witness = aliases.get(name, (name, None))
        parent = admin[normalize(provinces[prov])]
        dest = targets[parent, city, normalize(equivalent)]
        if witness:
            require(any("KECAMATAN " + witness in p for p in areas[code]), name)
            pat = re.compile(r"^\s*" + re.escape(dest) + r"\.\d\d\s+\d+\s+" +
                             re.escape(witness) + r"\b", re.I | re.M)
            require(any(pat.search(p) for p in kem if dest in p), equivalent)
        result.append((code, dest, name, "kota" if city else "kabupaten", prov))
    require(len({r[1] for r in result}) == 548, "Duplicate administrative codes")
    require(sum(r[3] == "kota" for r in result) == 98, "City count")
    return result


if __name__ == "__main__":
    folder = Path(sys.argv[1]).resolve()
    rows = build(pages(folder, "bps"), pages(folder, "kem"))
    with (folder / "regions34.csv").open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["bps", "kemendagri", "name", "type", "province"])
        writer.writerows(rows)
    print("Generated", len(rows), "historical records")
