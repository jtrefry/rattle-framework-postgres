#!/bin/bash
# SPDX-License-Identifier: MIT
#
# Remove one login protection at a time and require the tests to catch it. Run
# from the repo root, with the PostgreSQL server of the README. Mutants build
# without proofs, for speed; a test failure is what counts. Exits nonzero if
# any mutant survives or cannot be applied. JOBS mutants run at once, 4 by
# default, each in its own folder.
cd "$(dirname "$0")/.."
base="../.rattle-postgres-mutant"
JOBS="${JOBS:-4}"
DC="--disk_cache=$HOME/.cache/bazel-disk"

# Each mutant: file, exact text, replacement, name. Fields are separated by
# " @@ ". "\n" in the text means a newline. The text must occur exactly once.
mutants=(
  'client.rt @@ None => weak_sent || config.password.is_empty(), @@ None => true, @@ trust accepted with a password set'
  'client.rt @@ Some(client) => client.verified(), @@ Some(_client) => true, @@ SCRAM signature not required'
  'client.rt @@ 5 if !config.allow_md5 => return Err(Error::Auth("md5 password auth is disabled")),\n @@  @@ md5 gate removed'
  'client.rt @@ 3 if !config.allow_cleartext => { @@ 3 if false => { @@ cleartext gate removed'
  'client.rt @@ 3 | 5 if started => return Err(Error::Auth("auth method changed")), @@  @@ downgrade after SCRAM allowed'
  'client.rt @@ if !offers_scram_sha_256(message.payload.get(4..).unwrap_or(&[])) { @@ if false { @@ mechanism list not checked'
  'client.rt @@ b'"'"'Z'"'"' if authenticated => return Ok(()), @@ b'"'"'Z'"'"' => return Ok(()), @@ ready before login accepted'
  'client.rt @@ random_bytes::<18>() @@ random_bytes::<9>() @@ short nonce'
  'scram.rt @@ if rounds < MIN_ROUNDS || rounds > MAX_ROUNDS { @@ if rounds > MAX_ROUNDS { @@ low rounds accepted'
  'scram.rt @@ if rounds < MIN_ROUNDS || rounds > MAX_ROUNDS { @@ if rounds < MIN_ROUNDS { @@ high rounds accepted'
  'scram.rt @@ || nonce.len() <= self.client_nonce.len() @@  @@ unextended nonce accepted'
  'scram.rt @@ if !nonce.starts_with(&self.client_nonce) || @@ if @@ foreign nonce accepted'
  'scram.rt @@ if salt.is_empty() { @@ if false { @@ empty salt accepted'
  'scram.rt @@ if server_first.starts_with("m=") { @@ if false { @@ mandatory extension accepted'
  'scram.rt @@ if !mac.verify(&signature) { @@ if false { @@ server signature not checked'
  'scram.rt @@ if field(server_final, "e").is_ok() { @@ if false { @@ server error accepted'
  'scram.rt @@ if self.auth_message.is_empty() || self.verified { @@ if self.auth_message.is_empty() { @@ second verify accepted'
  'scram.rt @@ if !self.auth_message.is_empty() { @@ if false { @@ second client-final accepted'
  'scram.rt @@ .and_then(|rest| rest.strip_prefix('"'"'='"'"')) @@ .map(|rest| rest.strip_prefix('"'"'='"'"').unwrap_or(rest)) @@ loose field names'
)

# try_mutant FOLDER MUTANT: print one result line.
try_mutant() {
  local work="$1" m="$2" name
  name="${m##* @@ }"
  rm -rf "$work" && mkdir "$work"
  cp -r BUILD.bazel MODULE.bazel .bazelrc .bazelversion src "$work"/
  if ! python3 -I - "$work/src" "$m" <<'PY'
import sys
from pathlib import Path
file, old, new, _ = sys.argv[2].split(" @@ ")
old, new = old.replace("\\n", "\n"), new.replace("\\n", "\n")
p = Path(sys.argv[1]) / file
text = p.read_text()
if text.count(old) != 1:
    sys.exit("found %d times" % text.count(old))
p.write_text(text.replace(old, new))
PY
  then
    echo "NOT APPLIED  $name"
    return
  fi
  sed -i '/^ *proved = False,$/d; s/^\(rattle_library\|rattle_test\)(/\1(\n    proved = False,/' "$work/BUILD.bazel"
  if (cd "$work" && timeout 900 bazel test //:postgres_test $DC --test_output=errors > "$work.log" 2>&1); then
    echo "SURVIVED     $name"
  elif grep -q "FAILED in" "$work.log"; then
    echo "caught       $name"
  else
    echo "BUILD ERROR  $name"
    grep -m3 "^error" "$work.log"
  fi
}

results=$(mktemp)
for ((job = 0; job < JOBS; job++)); do
  (
    for ((at = job; at < ${#mutants[@]}; at += JOBS)); do
      try_mutant "$base-$job" "${mutants[$at]}" | tee -a "$results"
    done
    (cd "$base-$job" 2> /dev/null && bazel shutdown > /dev/null 2>&1)
    rm -rf "$base-$job" "$base-$job.log"
  ) &
done
wait
pass=$(grep -c "^caught " "$results")
rm -f "$results"
echo "caught $pass of ${#mutants[@]}"
[ "$pass" -eq "${#mutants[@]}" ]
