set -euxo pipefail
cd "$(dirname "$0")"
run=$PWD/runs/target10/41-openroad-repairdesignpostgrt
export INPUT_DB=$run/ALU.odb ECO_DIR=$PWD/evidence/eco
mkdir -p "$ECO_DIR"
openroad -exit -no_splash eco.tcl > "$ECO_DIR/openroad.log" 2>&1
python3 - "$run/state_out.json" "$ECO_DIR" <<'PY'
from pathlib import Path
import json, sys
state = json.loads(Path(sys.argv[1]).read_text())
out = Path(sys.argv[2])
for key, suffix in {"odb":"odb","def":"def","nl":"nl.v","pnl":"pnl.v"}.items():
    state[key] = str(out / ("ALU." + suffix))
(out / "state.json").write_text(json.dumps(state, indent=2))
PY
/usr/bin/time -v -o evidence/eco10-resources.log librelane --run-tag eco10 --from OpenROAD.GlobalRouting --with-initial-state "$ECO_DIR/state.json" -c RUN_POST_GRT_DESIGN_REPAIR=false config.json > evidence/eco10-flow.log 2>&1
