#!/usr/bin/env python3
"""Łatka components/lua/scriptscontainer.cpp (OpenMW, wersja przypięta w build_mw_lua.sh): ScriptsContainer::processTimers wchodzi do
środowiska Lua tylko wtedy, gdy któryś timer minął. W mieście jest ponad 200 kontenerów bez timerów, a samo wejście (protectedCall)
kosztowało je co klatkę; w OpenMW robi to osobny wątek. Zachowanie bez zmian: updateTimerQueue i tak nic by nie wykonało.

    python3 tools/patch_openmw_lua.py KATALOG_OPENMW      → 0: załatane (także wcześniej)
"""
import pathlib
import sys

p = pathlib.Path(sys.argv[1]) / "components/lua/scriptscontainer.cpp"
s = p.read_text(encoding="utf-8")
MARK = "// mwgodot: no timer is due"
if MARK in s:
    sys.exit(0)
head = "    void ScriptsContainer::processTimers(double simulationTime, double gameTime, double realTime, bool isPaused)\n    {\n"
if s.count(head) != 1 or "std::pop_heap(timerQueue.begin(), timerQueue.end());" not in s:
    sys.exit("scriptscontainer.cpp: nieznana postać processTimers – sprawdź wersję OpenMW")
s = s.replace(head, head + f"""        {MARK}
        if (const LoadedData* loaded = std::get_if<LoadedData>(&mData))
        {{
            const auto due = [](const std::vector<Timer>& q, double time) {{ return !q.empty() && q.front().mTime <= time; }};
            if ((isPaused || (!due(loaded->mSimulationTimersQueue, simulationTime) && !due(loaded->mGameTimersQueue, gameTime)))
                && !due(loaded->mRealTimeTimersQueue, realTime))
                return;
        }}
""")
p.write_text(s, encoding="utf-8")
print("scriptscontainer.cpp: processTimers załatane")
