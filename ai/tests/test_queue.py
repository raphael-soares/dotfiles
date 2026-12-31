import sys

sys.dont_write_bytecode = True

import importlib.machinery
import importlib.util
import unittest
from pathlib import Path

BIN_PATH = Path(__file__).resolve().parent.parent / ".local" / "bin" / "queue"
loader = importlib.machinery.SourceFileLoader("queue_cli", str(BIN_PATH))
spec = importlib.util.spec_from_loader("queue_cli", loader)
queue = importlib.util.module_from_spec(spec)
loader.exec_module(queue)


def issue(number, title="x", milestone=None):
    return {"number": number, "title": title, "milestone": {"title": milestone} if milestone else None}


def numbers(issues):
    return [i["number"] for i in queue.sort_queue(issues)]


class QueueOrder(unittest.TestCase):
    def test_milestone_by_title_and_no_milestone_last(self):
        issues = [issue(1), issue(2, milestone="01. B"), issue(3, milestone="00. A")]
        self.assertEqual(numbers(issues), [3, 2, 1])

    def test_prefixo_lido_como_numbers(self):
        issues = [
            issue(1, "[18.10] ten", "M"),
            issue(2, "[18.2] two", "M"),
            issue(3, "[9.1] nine", "M"),
        ]
        self.assertEqual(numbers(issues), [3, 2, 1])

    def test_no_prefix_comes_after_prefixed_and_by_number(self):
        issues = [issue(9, "no prefix", "M"), issue(5, "another none", "M"), issue(20, "[1.1] with", "M")]
        self.assertEqual(numbers(issues), [20, 5, 9])

    def test_milestone_beats_prefix(self):
        issues = [issue(1, "[1.1] a", "01. B"), issue(2, "[99.9] z", "00. A")]
        self.assertEqual(numbers(issues), [2, 1])

    def test_full_tie_breaks_by_number(self):
        self.assertEqual(numbers([issue(8, "[1.1] a", "M"), issue(3, "[1.1] b", "M")]), [3, 8])


class ReposLine(unittest.TestCase):
    def test_extracts_names(self):
        self.assertEqual(queue.repos_of_issue("## Problem\nx\n\nRepos: api, frontend\n"), ["api", "frontend"])

    def test_single_name_and_pipe(self):
        self.assertEqual(queue.repos_of_issue("Repos: api"), ["api"])
        self.assertEqual(queue.repos_of_issue("Repos: api | frontend"), ["api", "frontend"])

    def test_absent(self):
        self.assertIsNone(queue.repos_of_issue("no line"))
        self.assertIsNone(queue.repos_of_issue(None))

    def test_validation(self):
        repos = {"api": 1, "frontend": 2}
        self.assertIsNone(queue.invalid_repos_reason(["api"], repos))
        self.assertIn("backend", queue.invalid_repos_reason(["api", "backend"], repos))
        self.assertIn("Repos:", queue.invalid_repos_reason(None, repos))


class DecisionAfterWait(unittest.TestCase):
    def test_green(self):
        self.assertEqual(queue.decide_ci(0, 0, 0), queue.GREEN)

    def test_red_fixes_up_to_the_limit_then_owner(self):
        self.assertEqual(queue.decide_ci(1, 0, 0), queue.FIX)
        self.assertEqual(queue.decide_ci(1, queue.RED_ROUNDS - 1, 0), queue.FIX)
        self.assertEqual(queue.decide_ci(1, queue.RED_ROUNDS, 0), queue.OWNER)

    def test_infra_retries_once(self):
        self.assertEqual(queue.decide_ci(2, 0, 0), queue.RETRY)
        self.assertEqual(queue.decide_ci(2, 0, 1), queue.OWNER)

    def test_closed_reevaluates(self):
        self.assertEqual(queue.decide_ci(5, 0, 0), queue.REEVALUATE)

    def test_other_codes_go_to_the_owner(self):
        for code in (3, 4, 6, 7, 64, 124):
            self.assertEqual(queue.decide_ci(code, 0, 0), queue.OWNER, code)


class OwnerReplied(unittest.TestCase):
    def comments(self, *bodies):
        return [{"body": c} for c in bodies]

    def test_replied_when_last_is_not_from_the_queue(self):
        cs = self.comments(queue.MARKER_OWNER + "\nreason", "go ahead")
        self.assertTrue(queue.owner_replied(["me"], "me", cs))

    def test_not_replied_when_last_is_a_queue_marker(self):
        self.assertFalse(queue.owner_replied(["me"], "me", self.comments("ok", queue.MARKER_OWNER + "\nreason")))
        self.assertFalse(queue.owner_replied(["me"], "me", self.comments("ok", queue.MARKER_QUESTION + "\n?")))

    def test_no_owner_assignee_or_no_comment_does_not_resume(self):
        self.assertFalse(queue.owner_replied([], "me", self.comments("hi")))
        self.assertFalse(queue.owner_replied(["other"], "me", self.comments("hi")))
        self.assertFalse(queue.owner_replied(["me"], "me", []))

    def test_marker_with_leading_space_is_still_from_the_queue(self):
        self.assertFalse(queue.owner_replied(["me"], "me", self.comments("\n  <!-- queue:owner -->\nx")))

    def test_session_asked_owner(self):
        self.assertTrue(queue.session_asked_owner(self.comments("a", queue.MARKER_QUESTION + "\nposso?")))
        self.assertFalse(queue.session_asked_owner(self.comments(queue.MARKER_QUESTION, "answer")))
        self.assertFalse(queue.session_asked_owner([]))


class Merge(unittest.TestCase):
    def pr(self, state="OPEN"):
        return {"state": state}

    def test_all_merged_requires_at_least_one(self):
        self.assertFalse(queue.all_merged([]))
        self.assertTrue(queue.all_merged([self.pr("MERGED"), self.pr("MERGED")]))
        self.assertFalse(queue.all_merged([self.pr("MERGED"), self.pr("OPEN")]))
        self.assertFalse(queue.all_merged([self.pr("MERGED"), self.pr("CLOSED")]))


class EmptyMilestone(unittest.TestCase):
    def test_00_range_never_closes(self):
        self.assertFalse(queue.closes_empty_milestone({"number": 1, "title": "00. Tech health"}))

    def test_result_milestone_closes(self):
        self.assertTrue(queue.closes_empty_milestone({"number": 2, "title": "09. Central switch"}))

    def test_no_milestone_does_not_close(self):
        self.assertFalse(queue.closes_empty_milestone(None))


class SessionAndPrompts(unittest.TestCase):
    def test_environment_without_aws_credentials(self):
        env = {
            "PATH": "/bin", "AWS_PROFILE": "p", "AWS_ACCESS_KEY_ID": "a", "AWS_SECRET_ACCESS_KEY": "s",
            "AWS_SESSION_TOKEN": "t", "AWS_PAGER": "",
        }
        new = queue.session_env(env)
        for var in queue.AWS_VARS_REMOVED:
            self.assertNotIn(var, new)
        self.assertEqual(new["AWS_CONFIG_FILE"], "/dev/null")
        self.assertEqual(new["AWS_SHARED_CREDENTIALS_FILE"], "/dev/null")
        self.assertEqual(new["PATH"], "/bin")
        self.assertIn("AWS_PROFILE", env)

    def test_duration(self):
        self.assertEqual(queue.seconds("90m"), 5400)
        self.assertEqual(queue.seconds("1h"), 3600)
        self.assertEqual(queue.seconds("600"), 600)

    def test_slug_of_remote(self):
        self.assertEqual(queue.slug_of_remote("git@github-raphael:TEAjudo/api.git\n"), "TEAjudo/api")
        self.assertEqual(queue.slug_of_remote("https://github.com/TEAjudo/frontend"), "TEAjudo/frontend")

    def test_prompts_fill_all_fields(self):
        itens = [("/w/api/queue-7", "TEAjudo/api", "dev"), ("/w/frontend/queue-7", "TEAjudo/frontend", "dev")]
        integ = {"api": "dev", "frontend": "dev"}
        run = queue.run_prompt("TEAjudo/teajudo", 7, itens, integ)
        resume = queue.resume_prompt("TEAjudo/teajudo", 7, itens, integ)
        fix = queue.FIX_PROMPT.format(repo="TEAjudo/api", pr=3, queue="TEAjudo/teajudo", n=7, file="/x/ci.txt")
        for texto in (run, resume, fix):
            self.assertNotRegex(texto, r"\{[a-z_]+\}")
        self.assertIn("gh issue view 7 -R TEAjudo/teajudo --comments", run)
        self.assertIn("/w/api/queue-7 (TEAjudo/api, base dev); /w/frontend/queue-7", run)
        self.assertIn("gh pr create --base dev --head queue/7", run)
        self.assertIn("git log origin/dev..HEAD", resume)
        self.assertIn("Do only what the issue asks", resume)
        self.assertTrue(resume.endswith("Finish."))
        self.assertIn("/x/ci.txt", fix)

    def test_integration_text_when_diverging(self):
        self.assertEqual(queue.integration_text({"a": "dev", "b": "dev"}), "dev")
        self.assertIn("a: dev", queue.integration_text({"a": "dev", "b": "main"}))

    def test_waiting_on(self):
        pr = lambda state: {"state": state}
        self.assertTrue(queue.waiting_on([], "me", [pr("MERGED")], []).startswith("close"))
        self.assertIn("reason", queue.waiting_on(["me"], "me", [], [{"body": "<!-- queue:owner -->\nreason"}]))
        self.assertIn("replied", queue.waiting_on(["me"], "me", [], [{"body": "go"}]))
        self.assertIn("CI", queue.waiting_on([], "me", [pr("OPEN")], []))

TABLE = "## Scenarios\n| id | given | when | then |\n|---|---|---|---|\n| A2.1 | lock on | clinic schedules | refused |\n"


class Scenarios(unittest.TestCase):
    def test_rows_from_table(self):
        rows, reason = queue.scenarios_of("## Problema\nx\n\n" + TABLE + "\n## Risco\nnenhum\n")
        self.assertIsNone(reason)
        self.assertEqual(rows, [queue.Row("A2.1", None, "lock on", "clinic schedules", "refused")])

    def test_crlf_body_gives_same_rows(self):
        self.assertEqual(queue.scenarios_of(TABLE.replace("\n", "\r\n")), queue.scenarios_of(TABLE))

    def test_escaped_pipe_alignment_and_missing_trailing_pipe(self):
        body = "## Scenarios\n| id | given | when | then\n|:---|---|---:|---|\n| A1.1 | a \\| b | x | y\n"
        rows, reason = queue.scenarios_of(body)
        self.assertIsNone(reason)
        self.assertEqual(rows[0].given, "a | b")
        self.assertEqual(rows[0].then, "y")

    def test_no_behaviour_change(self):
        self.assertEqual(queue.scenarios_of("## Scenarios\nNo behaviour change: copy rename\n"), ([], None))

    def test_reasons(self):
        for body, fragment in [
            ("## Problema\nx", "## Scenarios"),
            ("## Scenarios\nNo behaviour change:\n", "reason"),
            ("## Scenarios\n| id | given | when | then |\n|---|---|---|---|\n", "no rows"),
            ("## Scenarios\n| id | when | then |\n|---|---|---|\n| A1.1 | x | y |\n", "given"),
            ("## Scenarios\n| id | given | when | then |\n|---|---|---|---|\n| 1 | a | b | c |\n", "A<line>.<k>"),
            (TABLE + "| A2.1 | a | b | c |\n", "A2.1"),
        ]:
            self.assertIn(fragment, queue.scenarios_of(body)[1])

    def test_repo_column(self):
        body = "## Scenarios\n| id | repo | given | when | then |\n|---|---|---|---|---|\n| A1.1 | api | a | b | c |\n| A1.2 | frontend | a | b | c |\n"
        rows, _ = queue.scenarios_of(body)
        self.assertEqual([r.id for r in queue.repo_rows(rows, "api")], ["A1.1"])
        self.assertIsNone(queue.scenarios_repo_reason(rows, ["api", "frontend"]))
        self.assertIn("backend", queue.scenarios_repo_reason([queue.Row("A1.1", "backend", "a", "b", "c")], ["api"]))
        self.assertIn("repo", queue.scenarios_repo_reason(queue.scenarios_of(TABLE)[0], ["api", "frontend"]))


class Mutants(unittest.TestCase):
    def test_mutants(self):
        self.assertEqual(queue.mutants_of("## Semantic mutants\n- M1: counts one clinic\n- M2: x\n"), (["M1", "M2"], None))
        self.assertEqual(queue.mutants_of("no section"), ([], None))
        self.assertIn("M<k>", queue.mutants_of("## Semantic mutants\n\n")[1])
        self.assertIn("3", queue.mutants_of("## Semantic mutants\n" + "".join(f"- M{i}: x\n" for i in range(1, 5)))[1])

D = "src/test/java/br/teajudo/acceptance"


class FreezeCheck(unittest.TestCase):
    def test_changed_after_freeze(self):
        self.assertEqual(len(queue.frozen_violations(797, D, [f"{D}/797.md"], [f"{D}/Acceptance797Test.java"])), 1)

    def test_own_files_added_by_freeze_pass(self):
        self.assertEqual(queue.frozen_violations(797, D, [f"{D}/797.md", f"{D}/Acceptance797Test.java", "src/main/X.java"], []), [])

    def test_other_issue_file(self):
        self.assertIn(f"{D}/Acceptance79Test.java", queue.frozen_violations(797, D, [f"{D}/Acceptance79Test.java"], [])[0])

    def test_no_behaviour_issue_touching_frozen_dir(self):
        self.assertEqual(len(queue.frozen_violations(797, D, [f"{D}/79.md", f"{D}/797.md"], None)), 2)

    def test_directory_prefix_is_not_a_sibling(self):
        self.assertEqual(queue.frozen_violations(797, D, [f"{D}-old/Acceptance79Test.java"], None), [])

    def test_other_issue_file_merged_from_base_after_freeze_passes(self):
        self.assertEqual(queue.frozen_violations(797, D, [f"{D}/797.md"], [f"{D}/800.md", f"{D}/Acceptance800Test.java"]), [])

    def test_empty_row_is_not_a_separator(self):
        rows = queue.parse_table("| id | given | when | then |\n|---|---|---|---|\n| | | | |\n| A1.1 | a | b | c |\n")
        self.assertEqual([r.id for r in rows], ["", "A1.1"])

    def test_belongs_to_is_a_whole_number(self):
        self.assertTrue(queue.belongs_to("a/Acceptance797Test.java", 797))
        self.assertFalse(queue.belongs_to("a/Acceptance7970Test.java", 797))

    def test_copy_matches_whitespace_and_order_insensitively(self):
        rows = [queue.Row("A1.1", None, "a", "b", "c"), queue.Row("A1.2", None, "d", "e", "f")]
        text = "| id | given | when | then |\n|---|---|---|---|\n| A1.2 | d | e |  f |\n| A1.1 | a  | b | c |\n"
        self.assertIsNone(queue.copy_reason(797, rows, text))
        self.assertIn("A1.2", queue.copy_reason(797, rows, text.replace("|  f |", "| g |")))
        self.assertIn("797.md", queue.copy_reason(797, rows, None))

    def test_markers_by_kind_and_repo(self):
        c = [{"body": "<!-- queue:acceptance-frozen TEAjudo/api abc1234 -->\nfrozen", "createdAt": "1"},
             {"body": "<!-- queue:acceptance-frozen TEAjudo/frontend def5678 -->", "createdAt": "2"},
             {"body": "<!-- queue:mutants TEAjudo/api 1111111 -->", "createdAt": "3"},
             {"body": "<!-- queue:acceptance-frozen TEAjudo/api 9999999 -->", "createdAt": "4"}]
        self.assertEqual([m[0] for m in queue.markers(c, "acceptance-frozen", "TEAjudo/api")], ["abc1234", "9999999"])


class MutantResults(unittest.TestCase):
    def test_mutants(self):
        results = queue.mutant_results("<!-- queue:mutants TEAjudo/api abc1234 -->\nM1: killed\nM2: Survived\n")
        self.assertEqual(results, {"M1": "killed", "M2": "survived"})
        self.assertIn("M2", queue.mutants_reason(["M1", "M2"], results))
        self.assertIn("M3", queue.mutants_reason(["M3"], results))
        self.assertIsNone(queue.mutants_reason(["M1"], results))

    def test_survived_in_any_repo_wins(self):
        results = {}
        queue.merge_results(results, {"M1": "survived", "M2": "killed"})
        queue.merge_results(results, {"M1": "killed"})
        self.assertEqual(results, {"M1": "survived", "M2": "killed"})

    def test_not_applicable_needs_another_repo_to_apply_it(self):
        results = queue.mutant_results("<!-- queue:mutants TEAjudo/frontend abc1234 -->\nM1: n/a\nM3: killed\n")
        self.assertEqual(results, {"M1": "n/a", "M3": "killed"})
        self.assertIn("M1", queue.mutants_reason(["M1", "M3"], results))
        queue.merge_results(results, {"M1": "killed"})
        self.assertIsNone(queue.mutants_reason(["M1", "M3"], results))

    def test_not_applicable_never_hides_a_survivor(self):
        results = {}
        queue.merge_results(results, {"M1": "survived"})
        queue.merge_results(results, {"M1": "n/a"})
        self.assertEqual(results, {"M1": "survived"})

    def test_other_repos_fill_not_applicable(self):
        comments = [
            {"body": "<!-- queue:mutants TEAjudo/api 1111111 -->\nM1: survived", "createdAt": "1"},
            {"body": "<!-- queue:mutants TEAjudo/api 2222222 -->\nM1: killed\nM2: killed", "createdAt": "2"},
            {"body": "<!-- queue:mutants TEAjudo/frontend 3333333 -->\nM1: n/a\nM2: survived", "createdAt": "3"},
        ]
        results = {"M1": "n/a", "M2": "n/a"}
        queue.fill_not_applicable(results, comments, {"TEAjudo/frontend"})
        self.assertEqual(results, {"M1": "killed", "M2": "killed"})


class AcceptancePrompt(unittest.TestCase):
    def test_acceptance_prompt_names_instructions_dirs_and_trailer(self):
        p = queue.acceptance_prompt("TEAjudo/teajudo", 797, [("/w/api", "TEAjudo/api", "dev")], {"TEAjudo/api": "src/test/acc"})
        for fragment in [".omp/acceptance.md", "src/test/acc", "Acceptance-frozen: TEAjudo/teajudo#797", "/w/api", "queue/797"]:
            self.assertIn(fragment, p)
        self.assertNotRegex(p, r"\{[a-z_]+\}")

    def test_mutants_prompt_names_instructions_and_heads(self):
        p = queue.mutants_prompt("TEAjudo/teajudo", 797, [("/w/api", "TEAjudo/api", "abc1234")])
        for fragment in [".omp/mutants.md", "TEAjudo/api", "abc1234", "/w/api"]:
            self.assertIn(fragment, p)
        self.assertNotRegex(p, r"\{[a-z_]+\}")
        fix = queue.FIX_MUTANT_PROMPT.format(queue="TEAjudo/teajudo", n=797, ids="M1, M2")
        self.assertIn("M1, M2", fix)
        self.assertNotRegex(fix, r"\{[a-z_]+\}")



if __name__ == "__main__":
    unittest.main()
