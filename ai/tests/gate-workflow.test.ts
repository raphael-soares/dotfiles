import { test } from "node:test";
import assert from "node:assert/strict";
import { evaluate, type Context, decide, type Sh } from "../.omp/agent/extensions/gate-workflow.ts";

type Reply = { code: number; out: string };

function fake(replies: Record<string, Reply> = {}, calls: string[] = []): Sh {
  return (args) => {
    const key = args.join(" ");
    calls.push(key);
    for (const [prefix, r] of Object.entries(replies)) {
      if (key.startsWith(prefix)) return r;
    }
    return { code: 1, out: "" };
  };
}

const onBranch = (name: string): Record<string, Reply> => ({
  "git rev-parse --abbrev-ref HEAD": { code: 0, out: `${name}\n` },
});

const withGate: Record<string, Reply> = {
  "git rev-parse --show-toplevel": { code: 0, out: "/repo\n" },
  "test -f /repo/scripts/gate": { code: 0, out: "" },
};

const withoutGate: Record<string, Reply> = {
  "git rev-parse --show-toplevel": { code: 0, out: "/repo\n" },
};

function pr(base: string, checks: Record<string, string>[], extra: Record<string, unknown> = {}): Reply {
  return {
    code: 0,
    out: JSON.stringify({
      url: "https://github.com/TEAjudo/api/pull/7",
      baseRefName: base,
      ...extra,
      statusCheckRollup: checks,
    }),
  };
}

const green = [{ conclusion: "SUCCESS", status: "COMPLETED" }, { conclusion: "SKIPPED" }, { state: "SUCCESS" }];

function workflow(production: string): Reply {
  const content = Buffer.from(JSON.stringify({ production })).toString("base64");
  return { code: 0, out: JSON.stringify({ content }) };
}

const run = (command: string, replies: Record<string, Reply> = {}) =>
  decide(command, "/repo", fake(replies));

test("rule 1: --no-verify on commit, push and merge", () => {
  assert.match(run("git commit --allow-empty -m x --no-verify") ?? "", /--no-verify/);
  assert.match(run("git push --no-verify origin queue/1") ?? "", /--no-verify/);
  assert.match(run("git merge --no-verify dev") ?? "", /--no-verify/);
  assert.equal(run("git commit --allow-empty -m x"), undefined);
  assert.equal(run('git commit -m "explains the --no-verify"'), undefined);
});

test("rule 2: push to dev, main, master", () => {
  assert.match(run("git push origin main") ?? "", /PR/);
  assert.match(run("git push origin HEAD:main") ?? "", /PR/);
  assert.match(run("git push origin +dev") ?? "", /PR/);
  assert.match(run("git push --force origin master") ?? "", /PR/);
  assert.match(run("git push origin HEAD:refs/heads/dev") ?? "", /PR/);
  assert.match(run("git push", onBranch("main")) ?? "", /PR/);
  assert.match(run("git push -u origin HEAD", onBranch("dev")) ?? "", /PR/);
  assert.equal(run("git push origin queue/12"), undefined);
  assert.equal(run("git push --force-with-lease origin queue/12", onBranch("queue/12")), undefined);
  assert.equal(run("git push --force-with-lease", onBranch("queue/12")), undefined);
  assert.equal(run("git push origin HEAD", onBranch("queue/12")), undefined);
});

test("rule 3: gh pr merge --admin", () => {
  assert.match(run("gh pr merge 7 --admin --merge") ?? "", /CI/);
});

test("rule 4: gh pr merge checks the PR state", () => {
  const greenQuery = (base: string, checks = green) => ({
    "gh pr view 7 --json": pr(base, checks),
    "gh api repos/TEAjudo/api/contents/workflow.json": workflow("main"),
  });

  assert.equal(run("gh pr merge 7 --merge --delete-branch", greenQuery("dev")), undefined);
  assert.match(run("gh pr merge 7 --merge", greenQuery("main")) ?? "", /production/);
  assert.match(run("gh pr merge 7", greenQuery("dev", [{ conclusion: "FAILURE" }])) ?? "", /checks/);
  assert.match(
    run("gh pr merge 7", greenQuery("dev", [{ conclusion: "SUCCESS" }, { status: "IN_PROGRESS" }])) ?? "",
    /checks/,
  );
  assert.match(run("gh pr merge 7", greenQuery("dev", [])) ?? "", /no checks/);
});

test("rule 4: without workflow.json main and master are production; workflow.json wins when present", () => {
  const noWorkflow = (base: string) => ({ "gh pr view 7 --json": pr(base, green) });
  assert.match(run("gh pr merge 7", noWorkflow("master")) ?? "", /production/);
  assert.equal(run("gh pr merge 7", noWorkflow("dev")), undefined);
  const withProduction = (base: string) => ({
    "gh pr view 7 --json": pr(base, green),
    "gh api": workflow("release"),
  });
  assert.match(run("gh pr merge 7", withProduction("release")) ?? "", /production/);
  assert.equal(run("gh pr merge 7", withProduction("main")), undefined);
});

test("rule 4: a failing query blocks", () => {
  assert.match(run("gh pr merge 7 --merge") ?? "", /blocked/);
  assert.match(run("gh pr merge 7", { "gh pr view": { code: 0, out: "not json" } }) ?? "", /blocked/);
});

test("rule 4: passes -R and uses the current branch PR when there is no number", () => {
  const calls: string[] = [];
  const sh = fake({ "gh pr view": pr("dev", green) }, calls);
  assert.equal(decide("gh pr merge -R TEAjudo/api --merge", "/repo", sh), undefined);
  assert.ok(calls.includes("gh pr view -R TEAjudo/api --json url,baseRefName,statusCheckRollup,labels"));
});

test("rule 4: a PR labelled owner-review is blocked, other labels pass", () => {
  const labelled = (name: string) => ({
    "gh pr view 7 --json": pr("dev", green, { labels: [{ name }] }),
    "gh api repos/TEAjudo/api/contents/workflow.json": workflow("main"),
  });
  assert.match(run("gh pr merge 7 --merge", labelled("owner-review")) ?? "", /owner-review/);
  assert.equal(run("gh pr merge 7 --merge", labelled("revisar-dono")), undefined);
});

test("rule 6: gh run watch and gh pr checks --watch", () => {
  assert.match(run("gh run watch 123") ?? "", /pr-watch/);
  assert.match(run("gh pr checks 5 --watch") ?? "", /pr-watch/);
  assert.equal(run("gh pr checks 5"), undefined);
  assert.equal(run("gh run list"), undefined);
});

test("rule 7: loop with sleep and gh", () => {
  assert.match(run("while true; do gh pr view 5 --json state; sleep 30; done") ?? "", /pr-watch/);
  assert.match(run("until gh run view 9 --exit-status; do sleep 10; done") ?? "", /pr-watch/);
  assert.equal(run("for f in a b; do echo $f; done"), undefined);
  assert.equal(run("sleep 5 && gh pr view 5"), undefined);
});

test("rule 8: unfiltered Maven with scripts/gate at the root", () => {
  assert.match(run("./mvnw -B test", withGate) ?? "", /scripts\/gate --only test/);
  assert.match(run("mvn clean verify", withGate) ?? "", /scripts\/gate/);
  assert.match(run("./mvnw -B package -pl x", withGate) ?? "", /scripts\/gate/);
  assert.equal(run("./mvnw -B -q -DskipTests test-compile", withGate), undefined);
  assert.equal(run("./mvnw -B test -Dtest=FooTest", withGate), undefined);
  assert.equal(run("./mvnw -B verify -DskipTests", withGate), undefined);
  assert.equal(run("./mvnw -B test -Dmaven.test.skip=true", withGate), undefined);
  assert.equal(run("./mvnw -B test -Dgroups=fast", withGate), undefined);
  assert.equal(run("./mvnw -B test-compile", withGate), undefined);
  assert.equal(run("./mvnw -B org.pitest:pitest-maven:mutationCoverage test", withGate), undefined);
  assert.equal(run("./mvnw -B test", withoutGate), undefined);
  assert.equal(run("./mvnw -B test"), undefined);
});

test("the effective directory comes from the first cd", () => {
  const calls: string[] = [];
  const sh: Sh = (args, cwd) => {
    calls.push(`${cwd}|${args.join(" ")}`);
    return { code: 1, out: "" };
  };
  decide("cd /tmp/other && ./mvnw test", "/repo", sh);
  assert.ok(calls.some((c) => c.startsWith("/tmp/other|git rev-parse --show-toplevel")));
});

test("a command with the rtk prefix is also evaluated", () => {
  assert.match(run("rtk git commit -m x --no-verify") ?? "", /--no-verify/);
  assert.match(run("rtk gh run watch 1") ?? "", /pr-watch/);
  assert.match(run("rtk ./mvnw test", withGate) ?? "", /scripts\/gate/);
  assert.match(run("cd /repo && rtk git push origin main") ?? "", /PR/);
});

test("a command inside bash -c is also evaluated", () => {
  assert.match(run("bash -c 'git push origin main'") ?? "", /PR/);
});

test("an exception in the evaluation itself lets the command through", () => {
  const breaks: Sh = () => {
    throw new Error("sh broke");
  };
  assert.equal(decide("git push", "/repo", breaks), undefined);
  assert.equal(decide("./mvnw test", "/repo", breaks), undefined);
});

function context(hasUI: boolean, kind: string, answer: boolean) {
  const messages: string[] = [];
  const ctx: Context = {
    hasUI,
    agent: { kind },
    ui: {
      confirm: async (_title, message) => {
        messages.push(message);
        return answer;
      },
    },
  };
  return { ctx, messages };
}

test("evaluate asks the owner only in the main session with a UI", async () => {
  const allowed = context(true, "main", true);
  assert.equal(await evaluate("git push origin main", "/repo", fake(), allowed.ctx), undefined);
  assert.equal(allowed.messages.length, 1);
  assert.match(allowed.messages[0], /Direct push to `main`/);

  const refused = context(true, "main", false);
  assert.match((await evaluate("git push origin main", "/repo", fake(), refused.ctx)) ?? "", /refused to allow/);

  const noUI = context(false, "main", true);
  assert.match((await evaluate("git push origin main", "/repo", fake(), noUI.ctx)) ?? "", /PR/);
  assert.equal(noUI.messages.length, 0);

  const sub = context(true, "sub", true);
  assert.match((await evaluate("git push origin main", "/repo", fake(), sub.ctx)) ?? "", /PR/);
  assert.equal(sub.messages.length, 0);

  const free = context(true, "main", true);
  assert.equal(await evaluate("git status", "/repo", fake(), free.ctx), undefined);
  assert.equal(free.messages.length, 0);
});
