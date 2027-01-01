#!/bin/bash
# Runs the Doxygen executables found in directory $1 once for each CPU
# architecture. On Apple Silicon the x86_64 slices run under Rosetta 2.
set -euo pipefail

bin="$(cd "$1" && pwd)"
tools="doxygen doxyindexer doxysearch.cgi doxywizard"

"$(dirname "$0")/verify-universal.sh" $(for tool in $tools; do echo "$bin/$tool"; done)

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

for cpu in x86_64 arm64; do
  echo "=== $cpu ==="
  for tool in doxygen doxyindexer doxysearch.cgi; do
    arch -$cpu "$bin/$tool" --version
  done

  # doxywizard is a GUI program, even --version opens a dialog. So only check
  # that it starts, i.e. that it is still running after a few seconds.
  arch -$cpu "$bin/doxywizard" --version &
  sleep 10
  kill $!          # fails if doxywizard has already exited
  wait $! || true
  echo "doxywizard started"

  # generate documentation (using libclang) and search it (using Xapian)
  mkdir "$work/$cpu"
  cd "$work/$cpu"
  printf '/** @file */\n/** Finds the zebra. */\nint zebra() { return 0; }\n' > input.cpp
  printf '%s\n' INPUT=input.cpp CLANG_ASSISTED_PARSING=YES GENERATE_LATEX=NO \
    SEARCHENGINE=YES SERVER_BASED_SEARCH=YES EXTERNAL_SEARCH=YES > Doxyfile
  arch -$cpu "$bin/doxygen" Doxyfile
  arch -$cpu "$bin/doxyindexer" -o . searchdata.xml
  arch -$cpu "$bin/doxysearch.cgi" "q=zebra&n=1&p=0" | tee result.js
  grep -q '"hits":[1-9]' result.js
done
