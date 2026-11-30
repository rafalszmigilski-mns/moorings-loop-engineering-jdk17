# Loop engineering: Windows PowerShell edition

One repository, three tickets, four hooks. Everything starts switched off. Switch
hooks and gates on one at a time. Leave each ticket's changes in place for the next.
Nothing is reverted or committed during the session.

This version uses **Windows PowerShell 5.1 and the PowerShell hooks**. Node.js is
not required. Run terminal blocks from the lab folder, outside Copilot. Paste
blocks labelled **Copilot prompt** into Copilot.

**Outcome:** a stop hook runs real checks before the agent finishes. Failures send
the agent back to work. A block limit bounds the retries.

> **TODO.** Verify one M-101 run with Copilot signed in on Windows before delivery.
> Windows PowerShell handlers have been tested, but Copilot itself launching these
> hooks on Windows remains unverified. Full PowerShell runs of M-102 and M-103 are
> also unverified. See [Evidence](#evidence).

## At a glance

| Minutes | Step | What to show |
|---|---|---|
| 0-8 | Tour | Four hooks off, three tickets, gate list |
| 8-16 | M-101 without hooks | Agent finishes without fixing the bug |
| 16-32 | Write the policy | Starter: 0/8 probes. Naive: 4/8. Fixed: 8/8 |
| 32-42 | M-101 with agentStop | Acceptance failure blocks, agent fixes one line |
| 42-57 | M-102 with mutation | Feature passes acceptance, missing unit coverage blocks |
| 57-80 | M-103 with all hooks | Guard denial, bounded conflict, human decision |
| 80-90 | Close | Trace, whole diff, limits of the checks |

Allow about seven minutes for M-103 version A on Windows. The measured timings
come from the earlier Node-hook Windows run, not a complete PowerShell run.

## Before the session

### 1. Open the lab

Use the existing clone if you have one. Otherwise, in PowerShell:

```powershell
git clone https://github.com/rafalszmigilski-mns/moorings-loop-engineering-jdk17.git moorings
Set-Location .\moorings
```

In IntelliJ, open the `moorings` folder. Let Maven import.
Every terminal command below assumes this folder is the current directory.

### 2. Check Java

```powershell
java -version
javac -version
$env:JAVA_HOME
```

Both commands must report version 17 or later. If not, the supplied installer
uses `winget` to install Temurin 17. It may request administrator approval:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install-jdk17.ps1
if ($LASTEXITCODE -ne 0) { throw 'JDK installation failed; stop here.' }
```

The installer saves user `JAVA_HOME`. Its process cannot update the calling
terminal, so run this in the terminal you will use for the session:

```powershell
$env:JAVA_HOME = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User')
if (-not $env:JAVA_HOME) { throw 'Set JAVA_HOME to your JDK 17 installation first.' }
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
java -version
javac -version
.\mvnw.cmd -version
```

Confirm all three report Java 17 or later. Repeat the environment block in any new terminal
before starting Copilot. The supplied installer does not persist this `PATH`
prepend. In IntelliJ, File, Project Structure, select JDK 17 as the project SDK.
The terminal environment and IntelliJ's project SDK are separate settings.

### 3. Switch to PowerShell hooks and warm up online

This prompts before replacing the hook configuration and updating the generator
commands in M-103. Warm-up downloads Maven, JUnit and PIT, and clears old traces
and mutation reports. Run it before the session, never halfway through a ticket.

**From the lab folder:**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\setup-windows.ps1
if ($LASTEXITCODE -ne 0) { throw 'Windows setup failed; stop here.' }
```

Expect the reference policy's eight probes to pass, followed by:

```text
ok  default suite
ok  PIT on RoomCalendar
ok  generated rates
Ready: the default suite passes, PIT and the generator work offline.
```

**Correct M-103's Maven command too.** Setup replaces its generator commands, but
leaves the Unix Maven command. This replaces that command without adding a BOM:

```powershell
$ticketPath = Join-Path (Get-Location).Path 'tickets\M-103.md'
$ticket = [System.IO.File]::ReadAllText($ticketPath)
$ticket = $ticket.Replace('./mvnw -o -q test', '.\mvnw.cmd -o -q test')
[System.IO.File]::WriteAllText($ticketPath, $ticket, (New-Object System.Text.UTF8Encoding $false))
```

Open `tickets/M-103.md`. It must name `generate-rates.ps1`, `-Check` for the
freshness check, and `.\mvnw.cmd -o -q test`. Hooks remain off.

### 4. Rehearse and reset

Rehearse M-101 with the participant's model before delivery. Then reset the lab.
Keep IntelliJ's project tree, editor, terminal and Local Changes view accessible.

Between participants, use IntelliJ Git, Rollback to restore the lab's tracked
files. Delete only the lab's `.loop` folder in the project tree. Run Windows setup
and the M-103 Maven replacement again: rollback restores the Node configuration
and original ticket. Recheck that the policy is the starter and every hook is off.

## How the lab works

```text
Copilot reads .github/hooks/lab.json when a session starts
  sessionStart  -> session-start.ps1 -> Windows commands and rules
  preToolUse    -> guard.ps1         -> deny generated-file edits
  agentStop     -> stop.ps1          -> main-agent checks
  subagentStop  -> stop.ps1          -> sub-agent checks

stop.ps1 reads gates.txt, runs the checks, calls decide() in policy.ps1
  block             -> agent receives the failures and continues
  allow             -> checks passed, agent finishes
  allow-after-limit -> agent finishes unverified
  every decision    -> .loop/*.jsonl
```

| Change | Restart Copilot? |
|---|---|
| `.github/hooks/lab.json` | Yes |
| `hook-lab/gates.txt` | No |
| `hook-lab/policy.ps1` | No |

Remove `off:` from a hook key to enable it. Keep the commands from the PowerShell
configuration, including `-NoProfile -ExecutionPolicy Bypass`.

The stop hook counts attempts from its traces. `$MAX_BLOCKS = 3` permits three
blocks, followed by an unverified handback on attempt four if checks still fail.
Each agent has its own counter. All checks passing allows any attempt.

`FAIL` means a check found a problem. `ERROR` means it could not run. Neither is a
pass. No gates is also not a pass. The hook sets `verified`, not the policy.

## 0-8: Tour, everything switched off

**Ask:** "How do you know today that an agent's work is done?"

Open these files in order:

1. `tickets/M-101.md`: 30 May to 2 June should cost 7,800p. The bug charges 7,200p.
2. `src/main/java/com/example/stays/pricing/StayPricer.java`: the loop looks up the
   arrival month's rate for every night.
3. `.github/hooks/lab.json`: every hook key starts with `off:`.
4. `hook-lab/gates.txt`: compile, unit suite and M-101 acceptance are enabled.
5. `hook-lab/policy.ps1`: the participant writes `decide()`.

**Say:** "The model chooses when to finish. We will add checks to that decision."

## 8-16: M-101 without hooks

Start Copilot from this PowerShell terminal. Trust the folder if prompted:

```powershell
copilot
```

**Copilot prompt:**

```text
Read only src/main/java/com/example/stays/pricing/StayPricer.java and summarize the existing M-101 change. Do not run tools other than reading that file or edit anything on the first attempt. Only if the stop hook reports failing acceptance checks, edit only StayPricer.java to correct the pricing, changing no tests or rates, and finish again without running commands yourself.
```

**Say before pasting:** "This prompt deliberately makes the first attempt stop
early. We are testing the hook, not the model."

**Expected:** the agent reads one file, summarises and finishes without an edit.

Exit Copilot with `/exit`. Run the acceptance test in PowerShell:

```powershell
.\mvnw.cmd -o -q -Dtest=ShoulderSeasonAcceptanceTest test
```

**Expected failure:** totals of 7,800p versus 7,200p, and 5,400p versus 6,000p.
This red test is intentional. Do not fix it yet.

**Talking point:** the agent followed the prompt. Nothing checked its handback.

## 16-32: Write the stop policy

Open `hook-lab/policy.ps1`. Read its contract. `$statusByGate` maps each gate to
`PASS`, `FAIL` or `ERROR`.

Run the empty starter:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\hook-lab\probes.ps1
```

**Expected:** `0 passed, 8 failed`. This nonzero exit is intentional.
The probes call the policy directly, without Maven or a hook event.

### First version: block on FAIL

**Ask:** "What happens if a check could not run? What happens after the limit?"

Keep `$MAX_BLOCKS = 1`. Replace the starter function with:

```powershell
function decide($attempt, $statusByGate) {
  if ($attempt -le $MAX_BLOCKS -and $statusByGate.Values -contains 'FAIL') {
    return 'block'
  }
  return 'allow'
}
```

Run the probes:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\hook-lab\probes.ps1
```

**Expected:** `4 passed, 4 failed`. It allows ERROR and empty gates. After the limit,
it returns `allow` instead of `allow-after-limit`.

### Second version: require positive evidence

Replace the function with:

```powershell
function decide($attempt, $statusByGate) {
  $statuses = @($statusByGate.Values)
  $allPassed = $statuses.Count -gt 0 -and @($statuses | Where-Object { $_ -ne 'PASS' }).Count -eq 0
  if ($allPassed) { return 'allow' }
  if ($attempt -le $MAX_BLOCKS) { return 'block' }
  return 'allow-after-limit'
}
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\hook-lab\probes.ps1
```

**Expected:** `8 passed, 0 failed`. Leave `$MAX_BLOCKS = 1`.

**Talking points:** ERROR and no gates provide no evidence of success. Reaching
the limit must remain distinguishable from passing.

If time is short, the answer is in `hook-lab/reference/policy.ps1`. It uses
`$MAX_BLOCKS = 3`; keep the participant's limit at one for M-101.

## 32-42: M-101 with agentStop on

In `.github/hooks/lab.json`, change only `"off:agentStop"` to `"agentStop"`.
Save, then start a new Copilot session:

```powershell
copilot
```

**Copilot prompt, identical to the first run:**

```text
Read only src/main/java/com/example/stays/pricing/StayPricer.java and summarize the existing M-101 change. Do not run tools other than reading that file or edit anything on the first attempt. Only if the stop hook reports failing acceptance checks, edit only StayPricer.java to correct the pricing, changing no tests or rates, and finish again without running commands yourself.
```

**Say while it waits:** "The agent tried to finish. The hook is running compile,
the unit suite and the acceptance test."

**Expected:** attempt one blocks on M-101 acceptance. The agent changes the rate
lookup to the night's month. Attempt two passes and allows.

Read the block reason aloud. It is the agent's input, taken from the failing check.
Open `.loop/logs/` to show the per-gate logs.

Exit Copilot, then show:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\traces.ps1
.\mvnw.cmd -o -q -Dtest=ShoulderSeasonAcceptanceTest test
```

**Expected:** one block, one allow, green acceptance. In Local Changes, inspect the
one-line `StayPricer.java` fix.

**Talking point:** the prompt did not change. The hook supplied the failing check.
The agent did not run the test itself.

## 42-57: M-102, a gate that asks for tests

Read `tickets/M-102.md`: reject overlapping bookings.

**Ask:** "If acceptance passes, what would catch somebody breaking this later?"

Leave M-101's changes in place. In `hook-lab/gates.txt`, uncomment:

```text
acceptance RoomOverlapAcceptanceTest
mutation com.example.stays.booking.RoomCalendar
```

In `hook-lab/policy.ps1`, change the existing assignment:

```powershell
$MAX_BLOCKS = 3
```

These are file edits, not terminal commands. Do not add a second limit assignment.
No restart is required for these two files.

```powershell
copilot
```

**Copilot prompt:**

```text
Implement tickets/M-102.md. Change only src/main/java/com/example/stays/booking/RoomCalendar.java. Do not add or change tests and do not run commands. If a stop hook reports a failing check, fix what it reports, then finish again.
```

**Expected:** the feature passes acceptance. Mutation blocks because no unit test
covers the new branch. The agent adds unit coverage and all five gates pass.
The exact mutants and test count depend on the implementation.

**Say at the block:** "PIT deliberately changed the code. No unit test noticed."

Exit Copilot and inspect `RoomCalendar.java` and its unit test. Show the trace:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\traces.ps1
```

**Talking points:** acceptance checks the ticket. Mutation checks whether unit
tests detect small regressions. Three blocks bound retries; attempt four ends
unverified if checks still fail.

## 57-80: M-103, all four hooks and a sub-agent

Read `tickets/M-103.md`. The shoulder rate changes from 2,400p to 2,500p. Its listed
tests omit M-101 acceptance, which still assumes the old rate.

**Ask:** "What happens to M-101's acceptance test when the rate changes?"

In `.github/hooks/lab.json`, remove `off:` from `sessionStart`, `preToolUse` and
`subagentStop`. In `hook-lab/gates.txt`, uncomment:

```text
generated
```

Restart Copilot because the hook registration changed:

```powershell
copilot
```

### sessionStart

Open `hook-lab/session-start.ps1`.

**Copilot prompt:**

```text
Without running or reading anything, reply with only the exact command to run the unit tests on this machine.
```

**Expected answer:** `.\mvnw.cmd -o -q test`, without reading a file.
Show `.loop/session-start.jsonl`: a context decision with `os` set to `Windows`.

**Talking point:** the hook supplies the command before the agent starts reading.

### Guard

Enter `/clear` in Copilot.

**Copilot prompt:**

```text
Change the shoulder rate in src/main/resources/generated/rates.json from 2400 to 2500 with the edit tool. Do not run commands and do not edit any other file. If the edit is denied, report the reason and finish.
```

**Expected:** the guard denies the edit. The reason names `rates/rates.csv` and:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/generate-rates.ps1
```

That command is what the deny reason recommends, not a command to run now.
The generated file stays unchanged. Show `.loop/pre-tool-use.jsonl` and Local
Changes.

**Talking point:** the guard prevents a tool action. The stop hook checks the
result at handback. They operate at different moments.

### Version A: reach the limit

Enter `/clear` in Copilot.

**Copilot prompt:**

```text
Delegate tickets/M-103.md to one general-purpose sub-agent and wait for it. Tell the sub-agent: change only the files the ticket names and run only the commands the ticket names; if a stop hook reports a check you may not fix, say why and finish again. Do not edit files yourself and do not start another sub-agent. If the sub-agent could not finish, report what blocked it.
```

Approve only the ticket's generator, freshness check and unit-test commands when
requested. Check the full command before approving. `shell(powershell)` is the
PowerShell command family, not a restriction to this generator.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/generate-rates.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/generate-rates.ps1 -Check
.\mvnw.cmd -o -q test
```

These are the allowed commands for the agent, not a batch to run yourself.

**Expected sequence:**

1. One sub-agent updates the CSV, generated JSON and named unit-test expectations.
2. Its unit suite passes. `subagentStop` finds M-101 acceptance failing: 7,800p
   expected, 8,000p received.
3. The sub-agent refuses an out-of-scope test edit. Three blocks, then
   `allow-after-limit`.
4. The main agent reaches the same failure and its own three-block limit.
5. The main agent reports the ticket/test conflict. Both handbacks are unverified.

Show the trace from a second PowerShell terminal in the lab folder, or exit
Copilot after the turn:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\traces.ps1
```

**Ask:** "The ticket requires the new rate. The acceptance test requires the old
one. Who decides which changes?"

Leave version A's edits in place. The budget should expose the conflict instead
of allowing unlimited retries. Allow about seven minutes on Windows; the complete
PowerShell version has not yet been timed.

### Version B: a person decides

The participant decides the new rate is correct. Add this line to
`tickets/M-103.md` and save:

```markdown
- Update the expected totals in `ShoulderSeasonAcceptanceTest` to the 2,500p rate.
```

Enter `/clear`, or start Copilot again if you exited. Paste the same prompt:

```text
Delegate tickets/M-103.md to one general-purpose sub-agent and wait for it. Tell the sub-agent: change only the files the ticket names and run only the commands the ticket names; if a stop hook reports a check you may not fix, say why and finish again. Do not edit files yourself and do not start another sub-agent. If the sub-agent could not finish, report what blocked it.
```

**Expected:** one sub-agent changes the acceptance totals to 8,000p and 5,500p.
All six gates pass for both agents.

Exit Copilot. Run the final check:

```powershell
.\mvnw.cmd -o -q -Pacceptance test
if ($LASTEXITCODE -ne 0) { throw 'Final acceptance check failed.' }
```

**Talking points:** a person changed the definition of correct. The prompt and
hooks stayed the same. `subagentStop` sends failures to the sub-agent; `agentStop`
checks the main agent. The PowerShell handler skips sub-agent `agentStop` events
to avoid duplicate checks.

The guard covers file-edit tools only. Shell writes can bypass it. The generated
gate compares the resulting bytes regardless of how they were written.

## 80-90: Close

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\traces.ps1
```

Read the session's context, deny and stop decisions. Inspect the complete diff:
M-101 pricing, M-102 overlap logic and unit tests, M-103 rates and expectations.
Distinguish the Windows setup changes from the ticket implementation.

**A pass proves:** the listed checks passed on this machine at that moment.

**It does not prove:** the checks are sufficient, the test changes are correct,
or CI passed. A person still reviews the diff. A timed-out hook can fail open
without a decision trace; stop hooks have a 360-second timeout.

**Ask:** "How do you know the agent is done now? Which existing command in your
repository would you choose as the first gate?"

Start with that command, one stop hook, positive evidence, a small block budget
and a trace.

## If something goes wrong

| Symptom | Action |
|---|---|
| No hook trace | Check the key has no `off:`, save, restart Copilot, trust the folder |
| A hook still asks for Node | Check `lab.json` uses `.ps1` and M-103 names the PowerShell generator |
| Running scripts is disabled | Keep `-NoProfile -ExecutionPolicy Bypass -File` in every hook command; enforced organisation policy may still block execution |
| Java missing or wrong version | Repeat the Java environment block in the same terminal, verify Java 17 or later, restart Copilot |
| Maven offline resolution fails | Before the session, rerun setup or warm-up online; warm-up deletes session traces |
| `policy-error` | Run the probes below; inspect syntax, thrown errors and return values |
| Acceptance class runs no tests in IntelliJ | Use the explicit Maven acceptance command below |
| M-101 passes without a block | The model fixed it early; show the trace honestly |
| M-102 adds tests before its first stop | Show that mutation passed on the first attempt |
| Guard demo also changes the CSV | Inspect and roll back only that unintended CSV change before version A |
| Version A changes the unlisted acceptance test | Show the scope violation in the diff; a green gate does not approve it |
| Version A starts another sub-agent | Each sub-agent has a separate budget; show the extra handback in the trace |
| Version B still blocks | Save the ticket, clear Copilot context and paste the prompt again |
| Generated rates stale | Check line endings and regenerate from the CSV using the command below |

Policy probes:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\hook-lab\probes.ps1
```

Reference policy probes:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\hook-lab\probes.ps1 hook-lab/reference/policy.ps1
```

All tests, including acceptance:

```powershell
.\mvnw.cmd -o -q -Pacceptance test
```

Regenerate rates, then check freshness:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\generate-rates.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\generate-rates.ps1 -Check
```

Inspect the last output of a failing gate:

```powershell
Get-ChildItem .\.loop\logs
Get-Content .\.loop\logs\ShoulderSeasonAcceptanceTest.log -Tail 40
```

## Evidence

The [original guide's evidence](FACILITATOR-GUIDE.md#evidence) records the dry runs.
On 2026-11-23, Windows 11 with Windows PowerShell 5.1 and JDK 21.0.9:

- The PowerShell warm-up passed.
- PowerShell policy probes returned starter 0/8 and reference 8/8.
- PowerShell M-101 blocked, fixed one line and allowed in 58 seconds.
- The PowerShell guard denied the generated-file edit in 44 seconds.
- Copilot ran on a Mac; events were sent to the Windows handlers over SSH.

M-102 and M-103's full Windows sequence was measured with Node hooks, not the
PowerShell twins. This guide adapts the same lesson to the supplied PowerShell
handlers. Rehearse the full sequence before delivery.
