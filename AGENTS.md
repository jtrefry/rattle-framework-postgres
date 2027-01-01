# Agent notes

- **Before you change anything, read the [framework goals](https://github.com/jtrefry/rattle-framework/blob/main/docs/goals.md) and [how the libraries fit together](https://github.com/jtrefry/rattle-framework/blob/main/docs/dependencies.md).** If a change works against them, stop and raise it. The [rules for every library](https://github.com/jtrefry/rattle-framework/blob/main/AGENTS.md) are there too.
- Develop on the Linux VM. Build and run there.
- Work on a branch. Commit and push only when asked.
- One change at a time.
- Keep this library minimal. Leave names and layout ready to grow.
- Use the Rust dialect and Bazel. Start each file with `SPDX-License-Identifier: MIT`. Put no copyright notice of our own on anything, and keep every notice of an outside project.
- Return `Result` from connect, IO, and query.
- A host can have several addresses. Try each of them, all within one time limit. A test has a first address where nobody listens.
- `quote_literal` is proved to double every quote and to change nothing else. Anything else that puts text into SQL needs such a contract, or sends the text as a parameter.
- **Check a length before you write it into a message.** Never use `as` for it, because a length that does not fit becomes another number. `message_length` has a contract for this.
- `read_i32` and `read_cstr` are proved to return exactly what the message holds at that place, and an error only if it holds no number or text there. Read a message with these two.
- Write unit tests and IO tests. A change is done when `bazel test //...` passes.
- `scripts/mutate.sh` removes one protection of the login at a time, and expects a test to fail. CI runs it. If you change a line that it looks for, it says `NOT APPLIED`: change the script too.
- Point the README at [rattle-framework-api](https://github.com/jtrefry/rattle-framework-api).
- Local Bazel builds use sibling clones under the parent folder. Publish with a git tag.
