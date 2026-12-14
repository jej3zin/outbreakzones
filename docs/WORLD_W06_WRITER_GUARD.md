# W06 R3 — Cooperative save writer guard

Base: 9949d1175afdb3411659dea1ef00888860fd7a78. Core push 48107535224 and PR 48107577637 passed; native export, Linux graphical/benchmark and native recovery, Windows native recovery run 48107535316 passed. New revision requires its own CI.

Risk: two cooperating World processes previously selected the same next generation; checking the destination before rename does not prevent a TOCTOU overwrite. Serialize each save using non-recursive exclusive directory creation of writer.pending inside the existing profile. Acquire before reading generations, hold through validation and publication, release after return from the write routine. Failed contenders never delete the guard or publish files. Readers continue to see committed immutable records. A failed release is separately reported; a committed save is still reported as committed. F5 shows a visible refusal if a guard exists. No format or calendar changes.

A crash can leave the empty guard directory. Never auto-break based on PID, timestamps or age. Only after closing ALL World processes (including previous builds), backing up the profile, and verifying the guard is empty, a human may remove the empty writer.pending directory and retry. This is conservative DEV recovery, not a lifetime instance lock, not protection against old builds, hostile filesystem manipulation or unsupported network filesystems. No guarantee of fsync durability. Native fixture validates a separately held guard, unchanged generations and recovery after guard release. This does not prove simultaneous scheduling or actual power-loss recovery. SQLite/chunk persistence remains an open architectural gate.

No merge, release or change to Foundation/Legacy/OzLauncher.
