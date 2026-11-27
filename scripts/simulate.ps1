param([string]$VivadoBin='D:/Profession/Vivado/2026.1/Vivado/bin')
$ErrorActionPreference = 'Stop'
$lab = Split-Path $PSScriptRoot -Parent
$build = Join-Path $lab 'build'
New-Item -ItemType Directory -Force -Path $build | Out-Null
Push-Location $build
try {
    & "$VivadoBin/vivado.bat" -mode batch -source "$PSScriptRoot/prepare_data.tcl" -nolog -nojournal
    if ($LASTEXITCODE -ne 0) { throw 'Lab 5 memory data preparation failed' }
    Copy-Item -Path "$lab/data/*.mem" -Destination $build
    & "$VivadoBin/xvlog.bat" --sv "$lab/rtl/fir_20x32.v" "$lab/rtl/fir_lab5_basys3.v" "$lab/sim/tb_fir_lab5.sv" -log compile.log
    if ($LASTEXITCODE -ne 0) { throw 'Lab 5 compilation failed' }
    & "$VivadoBin/xvlog.bat" "$VivadoBin/../data/verilog/src/glbl.v" -log compile_glbl.log
    if ($LASTEXITCODE -ne 0) { throw 'Lab 5 global model compilation failed' }
    & "$VivadoBin/xelab.bat" tb_fir_lab5 glbl -L unisims_ver -s fir_lab5_tb -debug typical -log elaborate.log
    if ($LASTEXITCODE -ne 0) { throw 'Lab 5 elaboration failed' }
    & "$VivadoBin/xsim.bat" fir_lab5_tb -tclbatch ../scripts/run_sim.tcl -wdb fir_lab5.wdb -log simulate.log
    if ($LASTEXITCODE -ne 0 -or !(Select-String -Path simulate.log -Pattern '^LAB5_XSIM_PASSED' -Quiet)) {
        throw 'Lab 5 simulation failed'
    }
} finally {
    Pop-Location
}
