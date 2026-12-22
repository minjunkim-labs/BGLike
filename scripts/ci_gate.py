"""Fail the aggregate check unless required jobs finish as selected."""

import os


def job_matches(required, result):
    return (required == "true" and result == "success") or (required == "false" and result == "skipped")


def ci_passed(policy_result, scope_result, game_required, smoke_result, export_required, export_result):
    # scope writes its answers before its whitespace check, so a failed scope can still say game=false.
    return (policy_result == "success" and scope_result == "success"
            and job_matches(game_required, smoke_result) and job_matches(export_required, export_result))


def main():
    passed = ci_passed(*(os.environ.get(name) for name in (
        "POLICY_RESULT", "SCOPE_RESULT", "GAME_REQUIRED", "SMOKE_RESULT", "EXPORT_REQUIRED", "EXPORT_RESULT")))
    print("CI passed." if passed else
          "CI failed: policy and scope must succeed, and smoke and export must match the selected scope.")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
