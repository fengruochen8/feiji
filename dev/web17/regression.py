"""Headless V1.9.0 regression runner.

Runs combat, host and pilot suites in isolated profiles and writes one log
per suite under artifacts/v190/regression. Never uses the player's save.
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GODOT = ROOT / "tools" / "godot" / "Godot_v4.5.1-stable_win64_console.exe"
GAME = ROOT / "game"
OUT = ROOT / "artifacts" / "v190" / "regression"
SUITES = [
    "boss_test.gd", "campaign_test.gd", "combat_test.gd", "difficulty_route.gd",
    "difficulty_test.gd", "encounter.gd", "flight_test.gd", "locale_test.gd",
    "pace_advanced.gd", "pace_cannon.gd", "pace_smoke.gd", "ply_test.gd",
    "upgrade_pace.gd", "upgrade_test.gd", "workshop_test.gd",
]
EXPECTED_LEGACY_PASSES = 351
PLAYABLES_SUITE = "playables_test.gd"
PILOT_SUITES = ["pilots_test.gd", "pilot_deck_test.gd"]
CAREER_SUITES = ["career_test.gd", "career_deck_test.gd"]
CONTROL_SUITES = ["bindings_test.gd", "mouse_test.gd"]
EXPERIENCE_SUITES = ["experience_test.gd", "settlement_test.gd"]


def run_suite(name):
    logfile = OUT / 'current.log'
    logfile.touch()
    command = [str(GODOT), "--headless", "--audio-driver", "Dummy", "--path", str(GAME),
               "--log-file", str(logfile), "--script", str(Path("..") / "dev" / name)]
    result = subprocess.run(command, cwd=GAME, capture_output=True, timeout=180)
    log = (result.stdout+result.stderr).decode("utf-8","replace").replace("\r\n","\n")
    (OUT / (Path(name).stem+'.log')).write_text(log,encoding="utf-8")
    passed = len(re.findall(r"^PASS ",log,re.M))
    failed = len(re.findall(r"^(?:FAIL |SCRIPT ERROR|ERROR:)",log,re.M))
    print(f"{name}: exit={result.returncode} pass={passed} fail={failed}")
    return passed, result.returncode==0 and not failed

def main() -> int:
    if not GODOT.is_file():
        raise SystemExit(f"Godot console binary not found: {GODOT}")
    OUT.mkdir(parents=True, exist_ok=True)
    total_passes = 0
    failures: list[str] = []
    for suite in SUITES:
        passed, ok = run_suite(suite)
        total_passes += passed
        if not ok: failures.append(suite)
    playables_passes, ok = run_suite(PLAYABLES_SUITE)
    if not ok or playables_passes < 16: failures.append(PLAYABLES_SUITE)
    pilot_passes = 0
    for suite in PILOT_SUITES:
        passed, ok = run_suite(suite)
        pilot_passes += passed
        if not ok or passed == 0: failures.append(suite)
    career_passes = 0
    for suite in CAREER_SUITES:
        passed, ok = run_suite(suite)
        career_passes += passed
        if not ok or passed == 0: failures.append(suite)
    experience_passes = 0
    for suite in EXPERIENCE_SUITES:
        passed, ok = run_suite(suite)
        experience_passes += passed
        if not ok or passed == 0: failures.append(suite)
    control_passes = 0
    for suite in CONTROL_SUITES:
        passed, ok = run_suite(suite)
        control_passes += passed
        if not ok or passed == 0: failures.append(suite)
    summary = (
        f"suites={len(SUITES)+1+len(PILOT_SUITES)+len(CAREER_SUITES)+len(EXPERIENCE_SUITES)+len(CONTROL_SUITES)}\nlegacy_passes={total_passes}\n"
        f"expected_legacy_passes={EXPECTED_LEGACY_PASSES}\nplayables_passes={playables_passes}\n"
        f"pilot_passes={pilot_passes}\ncareer_passes={career_passes}\n"
        f"experience_passes={experience_passes}\ncontrol_passes={control_passes}\nfailed_suites={','.join(failures) or 'none'}\n"
    )
    (OUT / "summary.txt").write_text(summary, encoding="utf-8")
    print(summary, end="")
    return 0 if not failures and total_passes == EXPECTED_LEGACY_PASSES else 1


if __name__ == "__main__":
    sys.exit(main())
