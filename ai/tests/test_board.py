import sys

sys.dont_write_bytecode = True

import importlib.machinery
import importlib.util
import unittest
from pathlib import Path

BIN_PATH = Path(__file__).resolve().parent.parent / ".local" / "bin" / "board"
loader = importlib.machinery.SourceFileLoader("board_cli", str(BIN_PATH))
spec = importlib.util.spec_from_loader("board_cli", loader)
board = importlib.util.module_from_spec(spec)
loader.exec_module(board)

OWNER = "owner"


def issue(state="OPEN", labels=(), assignees=()):
    return {"state": state, "labels": list(labels), "assignees": list(assignees)}


def pr(state):
    return {"state": state}


class ColumnRule(unittest.TestCase):
    def test_columns_in_board_order(self):
        self.assertEqual(
            board.COLUMNS,
            ("Backlog", "Investigating", "Ready", "Doing", "Waiting on you", "Review", "Done"),
        )

    def test_closed_goes_to_done_even_with_a_stale_label(self):
        self.assertEqual(board.column(issue("CLOSED", ["in-progress"], [OWNER]), OWNER, [pr("OPEN")]), "Done")

    def test_assigned_to_owner_beats_open_pr(self):
        self.assertEqual(board.column(issue(labels=["in-progress"], assignees=[OWNER]), OWNER, [pr("OPEN")]), "Waiting on you")

    def test_assigned_to_someone_else_is_not_waiting_on_you(self):
        self.assertEqual(board.column(issue(labels=["in-progress"], assignees=["other"]), OWNER, []), "Doing")

    def test_open_pr_is_review(self):
        self.assertEqual(board.column(issue(labels=["in-progress"]), OWNER, [pr("OPEN")]), "Review")

    def test_merged_pr_with_open_issue_is_review(self):
        self.assertEqual(board.column(issue(labels=["in-progress"]), OWNER, [pr("MERGED")]), "Review")

    def test_closed_pr_without_merge_does_not_count(self):
        self.assertEqual(board.column(issue(labels=["in-progress"]), OWNER, [pr("CLOSED")]), "Doing")

    def test_ready(self):
        self.assertEqual(board.column(issue(labels=["ready-for-agent"]), OWNER, []), "Ready")

    def test_in_progress_beats_ready(self):
        self.assertEqual(board.column(issue(labels=["ready-for-agent", "in-progress"]), OWNER, []), "Doing")

    def test_investigating(self):
        self.assertEqual(board.column(issue(labels=["investigating"]), OWNER, []), "Investigating")

    def test_ready_beats_investigating(self):
        self.assertEqual(board.column(issue(labels=["investigating", "ready-for-agent"]), OWNER, []), "Ready")

    def test_nothing_is_backlog(self):
        self.assertEqual(board.column(issue(labels=["bug"]), OWNER, []), "Backlog")


if __name__ == "__main__":
    unittest.main()
