"""Merge queue check: the queued PR head must be the head its review recorded (POLICY §5).

Run it in a `merge_group` job. GitHub names the queue branch `gh-readonly-queue/<base>/pr-<N>-<SHA>`; that
SHA is the queue base, not the PR head, so only N is read from it. The script reads the PR head and body with
`gh api` and compares the head with the last 「리뷰한 head:」 line in the body (v2 review-report), or the v1
「리뷰한 head와 되돌리기:」 line.
A push to a queued PR removes it from the queue, so the head read here is the head that was queued.

This catches a head that moved after review. It is not a security boundary: anyone who can edit the PR body
can write any SHA there. Three kinds of PR pass without a review:
- Dependabot, by the queue commit's author email (no other account can claim that noreply address).
- repo-baseline sync PRs: the Author line names tools/sync_consumers.py, the base already has the manifest
  (migration PRs need review), and every changed path is the manifest or a path the base manifest records
  (POLICY §5 lets those go to the queue without review).
- Documentation-only PRs (POLICY §3): every changed path is a regular doc file (not instruction, agent,
  config, dependency manifest, symlink/submodule, or non-printable paths), the ## Review section does not
  report a grade other than 「자동 병합」 (or its old name 「문서」), and no 「리뷰한 head:」 value was recorded (empty,
  「해당 없음」 or 「없음」; any other value must be a valid 40-char SHA matching the queued head). With 「자동 병합」 only
  docs/, README, CHANGELOG and CONTRIBUTING files count (is_unreviewed_doc): that grade also covers other files.

An owner-merge PR (등급: 소유자 병합, before v2.15 어려움) whose queued head moved after review passes when the
reviewed head is an ancestor of the queued head and every commit between them has a 「재리뷰 예외: <sha> <까닭>」 line
in ## Review, read as baseline.py's EXCEPTION_RE and review-status read it (POLICY §5). The script cannot judge that a commit is docs-only
or a fix as reported; the owner, who merges these PRs, reads that diff.
The grade names from before repo-baseline v2.15 keep working: open PRs still carry them.

Usage (environment): QUEUE_REF, QUEUE_AUTHOR, BASE_SHA, GITHUB_REPOSITORY, GH_TOKEN.
"""

import fnmatch
import json
import os
import re
import subprocess
import sys

DEPENDABOT = "49699333+dependabot[bot]@users.noreply.github.com"
MANIFEST = ".github/repo-baseline.json"
SYNC_AUTHOR = "tools/sync_consumers.py"
DOC_SUFFIXES = (".md", ".mdx", ".rst", ".txt", ".adoc")
INSTRUCTIONS = {"AGENTS.MD", "CLAUDE.MD", "REVIEW.MD"}
NON_DOC_DIRS = {".claude", ".agents", ".codex", ".cursor", ".github", ".baseline", ".mise", "mise", "prompts", "skills"}
SPECIAL_MODES = {"120000", "160000"}
OWNER_GRADES = {"소유자 병합", "어려움"}
DOC_GRADES = {"", "자동 병합", "문서"}
# The same pattern as .baseline/baseline.py EXCEPTION_RE (review-report --exception writes these lines).
EXCEPTION_RE = re.compile(r"재리뷰 예외: `?([0-9a-f]{7,40})`? +(\S.*)")


def queued(ref):
    """The PR number from a merge queue ref (`refs/heads/` optional), or None."""
    match = re.fullmatch(r"(?:refs/heads/)?gh-readonly-queue/.+/pr-([0-9]+)-[0-9a-f]{40}", ref or "")
    return match.group(1) if match else None


def review_lines(body):
    """Matching review-head lines: v2 「리뷰한 head:」 if present, else v1 「리뷰한 head와 되돌리기:」."""
    body = (body or "").replace("\r\n", "\n")
    return re.findall(r"^리뷰한 head:(.*)$", body, re.M) or re.findall(r"^리뷰한 head와 되돌리기:(.*)$", body, re.M)


def reviewed_head(body):
    """The SHA on the last 「리뷰한 head:」 line, else the last v1 「리뷰한 head와 되돌리기:」 line, or None.

    v2 review-report keeps a trailing v1-only paragraph, so a stale v1 SHA can come after the new v2 field.
    """
    lines = review_lines(body)
    match = re.match(r"\s*`?([0-9a-f]{40})\b", lines[-1]) if lines else None
    return match.group(1) if match else None


# What authors write when a documentation PR needs no review. PR 1079 was removed from the queue for 「해당 없음」.
NOT_APPLICABLE = {"", "해당 없음", "없음", "`해당 없음`", "`없음`"}


def has_recorded_review(body):
    """True if any v2 or v1 review-head line has a value other than 「해당 없음」 or 「없음」 (whole value only)."""
    body = (body or "").replace("\r\n", "\n")
    lines = re.findall(r"^리뷰한 head:(.*)$", body, re.M) + re.findall(r"^리뷰한 head와 되돌리기:(.*)$", body, re.M)
    return any(line.strip() not in NOT_APPLICABLE for line in lines)


def managed_paths(manifest_text):
    """Paths a sync PR may change: the manifest, its copied files, and its block targets."""
    if not manifest_text:
        return set()
    manifest = json.loads(manifest_text)
    paths = {MANIFEST, *manifest.get("files", {})}
    paths.update(block["target"] for block in manifest.get("blocks", {}).values() if "target" in block)
    return paths


def is_sync(body, changed, manifest_text):
    author = next((line for line in (body or "").splitlines() if line.startswith("Author:")), "")
    allowed = managed_paths(manifest_text)
    return SYNC_AUTHOR in author and bool(changed) and set(changed) <= allowed


def is_doc_path(path):
    """True only for regular documentation files outside instruction, agent, manifest, and config paths."""
    if not path or not path.isprintable():
        return False
    parts = path.split("/")
    name = parts[-1]
    if not name.endswith(DOC_SUFFIXES):
        return False
    if name.upper() in INSTRUCTIONS or name == "SKILL.md" or fnmatch.fnmatchcase(name, "requirements*.txt"):
        return False
    if any(part in NON_DOC_DIRS or part.startswith(".env") for part in parts):
        return False
    return not path.startswith("docs/agents/")


def is_unreviewed_doc(path):
    """POLICY §3's document list, narrower than is_doc_path: 자동 병합 also covers other files, and those need code-review."""
    *folders, name = path.casefold().split("/")
    return (is_doc_path(path) and name.endswith((".md", ".rst", ".adoc"))
            and (folders[:1] == ["docs"] or name.startswith(("readme", "changelog", "contributing"))))


def is_doc_only(changed):
    return bool(changed) and all(is_doc_path(path) for path in changed)


def review_section(body):
    """The single `## Review` section body, whole body if absent, or None if duplicated."""
    normalized = (body or "").replace("\r\n", "\n")
    headings = list(re.finditer(r"^## Review[ \t]*$", normalized, re.M))
    if not headings:
        return normalized
    if len(headings) > 1:
        return None
    rest = normalized[headings[0].end():]
    next_heading = re.search(r"^## ", rest, re.M)
    return rest[:next_heading.start()] if next_heading else rest


def reported_grade(body):
    """The single 「등급:」 value in `## Review`, or '소유자 병합' if ambiguous."""
    section = review_section(body)
    if section is None:
        return "소유자 병합"
    grades = re.findall(r"^등급:(.*)$", section, re.M)
    if len(grades) > 1:
        return "소유자 병합"
    return grades[0].strip().strip("`") if grades else ""


def excepted_commits(body):
    """The SHAs (as written) on the `재리뷰 예외:` lines of the single ## Review section."""
    section = review_section(body)
    if section is None or not re.search(r"^## Review[ \t]*$", (body or "").replace("\r\n", "\n"), re.M):
        return []  # review_section falls back to the whole body; baseline.py reads exceptions only under ## Review
    return [m[1] for line in section.split("\n") if (m := EXCEPTION_RE.fullmatch(line.strip()))]


def missing_exceptions(commits, written):
    """Commits not named by a written SHA; a written SHA names a commit only if it matches exactly one of them."""
    named = set()
    for key in written:
        hits = [sha for sha in commits if sha.startswith(key)]
        if len(hits) == 1:
            named.add(hits[0])
    return [sha for sha in commits if sha not in named]


def verdict(ref, head, author_email, body, changed, manifest_text, has_linked=False, after_review=None):
    """None when the queued head may merge, else the reason it may not.

    manifest_text is the base commit's manifest, so a migration PR (no manifest in base) is not a sync PR.
    after_review(reviewed, head) returns (commit SHAs after the reviewed head, None) or (None, why not).
    """
    number = queued(ref)
    if not number:
        return f"머지 큐 브랜치 이름을 읽지 못했습니다: {ref!r}"
    if author_email == DEPENDABOT:
        return None
    if is_sync(body, changed, manifest_text):
        return None
    review = reviewed_head(body)
    grade = reported_grade(body)
    if not has_linked and not has_recorded_review(body) and is_doc_only(changed) and grade in DOC_GRADES:
        if grade != "자동 병합" or all(is_unreviewed_doc(path) for path in changed):
            return None
    if not review:
        return f"PR #{number} 본문 Review 칸에 「리뷰한 head:」 SHA가 없습니다."
    if review != head and grade in OWNER_GRADES and after_review:
        commits, why = after_review(review, head)
        if why:
            return f"PR #{number}의 재리뷰 예외를 확인하지 못했습니다: {why}"
        missing = missing_exceptions(commits, excepted_commits(body))
        if missing:
            return (f"PR #{number}의 리뷰한 head {review[:12]} 뒤 커밋 {', '.join(s[:7] for s in missing)}에 "
                    "「재리뷰 예외:」 줄이 없습니다. 새 head를 다시 리뷰하거나 `review-report --exception`으로 적습니다.")
        return None
    if review != head:
        return (f"PR #{number}을 큐에 넣은 head {head[:12]}가 리뷰한 head {review[:12]}와 다릅니다. "
                "새 head를 다른 컨텍스트가 다시 리뷰하고 그 SHA로 큐에 넣습니다.")
    return None


def git_changed(base, target="HEAD"):
    """Return (changed_paths, has_linked) between base and target without C-quoting or rename folding."""
    raw = subprocess.check_output(["git", "diff", "--no-renames", "--raw", "-z", base, target], text=True)
    fields = raw.split("\0")[:-1]
    changed = []
    has_linked = False
    for index in range(0, len(fields), 2):
        modes = fields[index].lstrip(":").split()
        path = fields[index + 1]
        changed.append(path)
        if len(modes) >= 2 and (modes[0] in SPECIAL_MODES or modes[1] in SPECIAL_MODES):
            has_linked = True
    if not has_linked and changed:
        linked = set()
        for ref in (base, target):
            tree = subprocess.check_output(["git", "ls-tree", "-r", "-z", ref], text=True).split("\0")[:-1]
            for entry in tree:
                meta, _, tree_path = entry.partition("\t")
                mode = meta.split()[0] if meta else ""
                if mode in SPECIAL_MODES:
                    linked.add(tree_path)
        if any("/".join(p.split("/")[:i + 1]) in linked for p in changed for i in range(p.count("/") + 1)):
            has_linked = True
    return changed, has_linked


def compare(repo):
    """after_review for verdict: the GitHub compare API, as baseline.py review-status reads it."""
    def after_review(reviewed, head):
        compared = json.loads(subprocess.check_output(
            ["gh", "api", f"repos/{repo}/compare/{reviewed}...{head}",
             "--jq", "{status, total_commits, commits: [.commits[].sha]}"], text=True))
        if compared.get("status") != "ahead":
            return None, f"리뷰한 head가 큐에 넣은 head의 조상이 아닙니다({compared.get('status')})"
        commits = compared.get("commits") or []
        if not commits:
            return None, "리뷰한 head 뒤 커밋 목록이 비어 있습니다"
        if compared.get("total_commits", len(commits)) > len(commits):  # compare lists at most 250 commits
            return None, f"리뷰한 head 뒤 커밋 {compared['total_commits']}개를 다 읽지 못했습니다"
        return commits, None
    return after_review


def main():
    ref = os.environ.get("QUEUE_REF", "")
    number = queued(ref)
    head = body = manifest = ""
    changed = []
    has_linked = False
    if number:
        pr = json.loads(subprocess.check_output(
            ["gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/pulls/{number}",
             "--jq", "{head: .head.sha, body: (.body // \"\")}"], text=True))
        head, body = pr["head"], pr["body"]
        base = os.environ["BASE_SHA"]
        changed, has_linked = git_changed(base, "HEAD")
        shown = subprocess.run(["git", "show", f"{base}:{MANIFEST}"], capture_output=True, text=True)
        manifest = shown.stdout if shown.returncode == 0 else ""
    reason = verdict(ref, head, os.environ.get("QUEUE_AUTHOR", ""), body, changed, manifest, has_linked=has_linked,
                     after_review=compare(os.environ.get("GITHUB_REPOSITORY", "")))
    if reason:
        print(f"::error::{reason}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
