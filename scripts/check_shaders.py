"""Compile every study and exercise representative draws in headless Chrome."""
import argparse
import html
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
CLAY = "sculpt/lib/11_claystrips.glsl"
HEADER = "#version 300 es\nprecision highp float;\nprecision highp int;\n"
PROBES = {
    CLAY: """
        ClayStripsSpec s = clayStripsSpec();
        s.FIELD_NAME = 1.6;
        vec3 p = vec3(gl_FragCoord.xy * .18, 0.);
        ClayStrips strip = clayStrips(p, vec3(1,0,0), vec3(0,0,1), s);
        color = vec4(vec3(clamp(strip.h * 8., 0., 1.)), 1.);
    """,
    "materials/lib/06_thinfilm.glsl": """
        color = vec4(soapFilmReflectance(200. + gl_FragCoord.x * 12., .8, 1.33), 1.);
    """,
}
DRAW = set(PROBES) | {
    "fibres/lib/01_milkweed_seed.glsl", "leaves/lib/01_ginkgo.glsl",
    "terrain/lib/01_glacial_trough.glsl", "fur/lib/01_zebra_flank.glsl",
}


def fragment(path, portable):
    name = path.relative_to(ROOT).as_posix()
    if path.parents[1].name not in {"materials", "sculpt"}:
        return path.read_text()
    prefix = HEADER
    if name == CLAY and portable:
        prefix += "#define CLAY_STRIPS_LENGTH_FIELD stripLength\n"
    modules = [path.parent / "00_common.glsl", path.parent / "00_fibre.glsl"]
    if name in {"sculpt/lib/13_chiseledge.glsl", "sculpt/lib/18_peellayer.glsl"}:
        modules.append(path.parent / "12_facetnoise.glsl")
    body = PROBES.get(name, "color = vec4(1.);")
    # Exercise a real caller spelling, independently of the module's macro.
    body = body.replace("FIELD_NAME", "stripLength" if portable else "length")
    return (prefix + "\n".join(p.read_text() for p in [*modules, path])
            + "\nout vec4 color;\nvoid main() {\n" + body + "\n}\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--chrome", help="path to Chrome or Chromium")
    args = parser.parse_args()
    chrome = args.chrome or shutil.which("google-chrome") or shutil.which("chromium")
    if not chrome and sys.platform == "darwin":
        chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
    validator = shutil.which("glslangValidator")
    if not validator or not chrome or not Path(chrome).is_file():
        parser.exit(2, "Install glslangValidator and Chrome, or pass --chrome PATH.\n")

    programs = {}
    failures = []
    for path in sorted(ROOT.glob("*/lib/*.glsl")):
        if path.name.startswith("00_"):
            continue
        name = path.relative_to(ROOT).as_posix()
        src = fragment(path, portable=True)
        check = subprocess.run([validator, "--stdin", "-S", "frag"], input=src,
                               capture_output=True, text=True)
        if check.returncode:
            failures.append(f"glslang {name}\n{check.stdout}{check.stderr}")
        programs[name] = fragment(path, portable=False) if name == CLAY else src
    print(f"glslang: {len(programs) - len(failures)}/{len(programs)} studies compiled.")
    programs["portable Clay Strips"] = fragment(ROOT / CLAY, portable=True)
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        page = directory / "check.html"
        shutil.copyfile(ROOT / "scripts/check_webgl.html", page)
        (directory / "inputs.js").write_text(
            "const programs = " + json.dumps(programs) + ";\nconst draws = new Set("
            + json.dumps(sorted(DRAW | {"portable Clay Strips"})) + ");")
        proc = subprocess.run([chrome, "--headless", "--no-first-run", "--disable-extensions",
                               "--disable-background-networking", f"--user-data-dir={directory / 'profile'}",
                               "--dump-dom", page.as_uri()], capture_output=True, text=True, timeout=180)
        match = re.search(r'<pre id="result">([^<]+)</pre>', proc.stdout)
        if proc.returncode or not match:
            failures.append("Chrome did not finish the checks.\n" + proc.stderr[-1500:])
        else:
            report = json.loads(html.unescape(match[1]))
            print(f"WebGL2: {report['linked']}/{len(programs)} programs linked; "
                  f"{report['drawn']}/{len(DRAW) + 1} nonuniform draws.")
            failures.extend(report["errors"])
    if failures:
        sys.exit("\n".join(failures))


if __name__ == "__main__":
    main()
