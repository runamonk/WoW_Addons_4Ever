# Tests

Offline checks that run the addons' Lua (Lua 5.1 via lupa) against mocked WoW APIs.
QuestieDB data comes from the game install at `C:\Games\World of Warcraft\_forever_\Interface\AddOns\QuestieDB`.

Setup, once:

    python -m pip install --target tests\quest-lua lupa cbor2

Run from this folder:

    python qa_run.py                 # Quest Assistant core checks
    python qa_run.py rules
    python qa_run.py zones
    python qa_run.py mini
    python qa_run.py clutter horde
    python qa_notable.py
    python qa_services.py            # mailboxes, auctioneers, trainers
    python qa_waypoint.py
    python qa_covered.py
    python qa_flight.py              # Misc: flight map badges
    python qa_compile.py             # every addon's Lua compiles

`qa_icons.py` draws the map icons (needs Pillow).
