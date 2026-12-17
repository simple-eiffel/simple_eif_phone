#!/bin/bash
# Mac host probe: gec C + Apple clang + a shell that runs GE_main on its own thread.
set -e
cd "$(dirname "$0")"
. "$HOME/Eiffel/env/eiffel.sh"; export GOBO_EIFFEL=ise
mkdir -p gen && (cd gen && nice -n 10 gec --cc=no --finalize --target=probe ../probe.ecf > /dev/null)
G=gen/.gobo; B=$HOME/Eiffel/gobo/gobo-26.10/tool/gec/backend/c
INC="-I$B/runtime -I/opt/homebrew/opt/eiffelstudio/library/base/elks/encoding/implementation/include -I$B/boehm_gc/include"
FL="-pthread -O2 -DNDEBUG -fno-strict-aliasing -w"
mkdir -p obj
nice -n 10 clang $FL $INC -c $G/probe_1.c -o obj/p1.o
nice -n 10 clang $FL $INC -c $G/probe_2.c -o obj/p2.o

for v in plain register; do
  D=""; [ $v = register ] && D="-DREGISTER"
  nice -n 10 clang $FL $INC -Dmain=GE_c_main -c $G/probe_2.c -o obj/p2m.o
  nice -n 10 clang $FL $INC $D -c shell/host_main.c -o obj/host_$v.o
  clang -pthread -o obj/probe_$v obj/host_$v.o obj/p2m.o obj/p1.o -liconv -lm
  echo "== $v"; GC_PRINT_STATS=1 ./obj/probe_$v 2>&1 | grep -E 'probe:|host:|Collection|thread|abort|Abort' | sort | uniq -c | head -8; echo "exit ${PIPESTATUS[0]}"
done
