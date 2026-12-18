# Run one flight-test scenario in X-Plane through the Web API and record it.
# docs/overhaul/TESTING.md describes the kit.
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\flight\run_scenario.ps1 `
#       -Scenario tests\flight\scenarios\s00_baseline_start.json -Acf custom
#
# -Acf custom|stock picks the 747-400_custom.acf or 747-400.acf of the
# aircraft folder this kit is in, whatever its name (custom: its 747-400.acf
# where it has no 747-400_custom.acf, as in a release; or give a path
# relative to the X-Plane root). -NoFlight runs the steps on the flight that
# is already loaded. -Reload reloads the aircraft (without art) after the
# flight starts: X-Plane keeps the loaded aircraft, plugins and their state
# when a new flight uses the same aircraft, so use -Reload for a clean start.
# Output goes to tests\flight\runs\<time>_<scenario>_<acf>\.
#
# For the run the user's hardware is taken off (sim/joystick/has_joystick 0)
# and sim/operation/prefs/startup_running is 1; both are put back at the
# end, also when the run fails or is interrupted (xp.ps1; a run that was
# killed: "xp.ps1 restore"). X-Plane's memory and the system's commit charge
# go into the result; with less commit left than XP_MIN_COMMIT_FREE_GB (8;
# 0: no check; XP_FLIGHT_GB: xp.ps1) the scenario does not start (exit
# status 3). Each run adds its lines to tests\flight\runs\STATUS.md.
#
# (2026-11-13, the 2026-11-12 review 21) The scenario is checked first
# against the kit's keys, tests\flight\scenario_keys.json: a step key the
# kit does not read, a key missing, an op or a level it does not know, and
# it does not start (exit status 4). A flight without "weight" gets the
# kit's 270 t (below). The result has the start's weight, outside air
# temperature and engine type; with a recording, its long frames and the
# steps at them (tools\frame_jumps.lua with LuaJIT: a step within a long
# frame is a warn) and the load factor while an A/P flew in the air; the
# Log.txt lines about the aircraft are a warn (xp.ps1).
#
# Scenario file (JSON): { "name", "description", "flight": {init without
# "aircraft"}, ["reload": true], ["livery": "<folder>"], "steps": [ ... ] }.
# "reload" asks for -Reload (the scenario needs the aircraft's systems
# fresh); "livery" picks a livery, and with it the engine type. Step types ("do"):
#   record_start | record_stop | mark            the FlyWithLua recorder
#   traffic {targets: [...]} | traffic_stop      TCAS test traffic (FlyWithLua
#                                                B747_traffic.lua): each target a
#                                                "key=value" line of traffic.txt
#   route {entries: [...]} | route_clear        a flight plan in X-Plane's FMS
#                                                (FlyWithLua B747_route.lua): each
#                                                entry an "IDENT LAT LON ALT [ACTIVE]"
#                                                line of route.txt
#   cmd     {name, [duration], [async],          run a command; with a duration it is
#            [repeat]}                           held that long and the step waits,
#                                                unless async (then the next steps run
#                                                while it is held); "repeat": n runs
#                                                it n times (a knob turned n clicks)
#   set     {dref, value, [rel], [round]}        write a dataref (with "rel": "<as>",
#                                                the remembered value plus value;
#                                                "round": n, to a multiple of n)
#   switch  {dref, value, cmd, [cmd_down]}       press cmd (or cmd_down when the
#                                                value must go down) until dref
#                                                equals value (up to 6 presses)
#   wait    {dref, op, value, timeout}           wait for a condition
#   watch   {dref, [abs], [max], [min],          sample dref every 0.25 s until the
#            [spread],                           condition (else for the timeout);
#            [until: {dref, op, value}],         pass when the condition came and
#            timeout, [level]}                   the largest value (absolute with
#                                                abs) is at most max, the least at
#                                                least min, the largest less the
#                                                least at most spread (2026-11-13);
#                                                with "rel", min and max are added
#                                                to the value remembered so
#                                                (2026-11-13, case 23)
#   check   {dref, op, value, [cite], [level]}   record pass/fail (level fail|warn)
#   remember {dref, as}                          keep a value: a wait or check with
#                                                "rel": "<as>" adds it to its value(s)
#   sleep   {seconds}
#   copy    {from, to}                           copy a file, paths relative to the
#                                                aircraft folder (SimBrief's files for
#                                                the company datalink: simbrief\)
#   remove  {path}                               delete such a file (none: nothing)
#   remove  {path_dref}                          delete the file a string dataref
#                                                names (from X-Plane's folder): only
#                                                one in the aircraft's simbrief\,
#                                                written since the scenario began
#                                                (else warn, nothing deleted)
#   snapshot {drefs: [...]}                      log values
#   cas     {[has], [lacks], [level]}            log the EICAS message lines; with
#                                                "has" / "lacks" (a text or a list),
#                                                pass when each is on / none is on a
#                                                line (2026-11-13)
#   view    {name} | {the, psi, [fov]}           turn the pilot's head: a preset
#                                                (forward, panel, overhead, eicas, bleed, lights)
#                                                or pitch/heading, with a field of view
#                                                for a close look (bleed: the P5 bleed
#                                                panel at 25 deg; lights: the P5 exterior
#                                                light switches at 12 deg); the user's comes back
#                                                with the next view and at the end
#   shot    {name, [via]}                        screenshot; via: a command that takes
#                                                it (2026-12-19: FlyWithLua/
#                                                B747_lights_probe/shot_beacon or
#                                                shot_strobe, at the next flash)
#   cdu     {keys: [...], [cdu]}                 keys on a CDU (cdu "fms1", the
#                                                Captain's, unless given): a line
#                                                select key L1..R6; a key by its name
#                                                (RTE, LEGS, DEPARR, HOLD, MENU,
#                                                INITREF, PROG, NAVRAD, VNAV, PREV,
#                                                NEXT, EXEC, DEL, CLR, ATC,
#                                                FMCCOMM); ?SEL: on SELECT DESIRED WPT the
#                                                first (the nearest) candidate, else
#                                                nothing (the Captain's CDU); else text
#                                                typed on its keyboard (A-Z, 0-9,
#                                                / . - and space; "=" first types text
#                                                that reads as a key)
# Every step may carry "note" (shown in the report) and "cite" (source page),
# and "stop": true: the scenario ends when that step fails (the recorder
# stopped; the steps the rest of the scenario needs, such as a route or a
# mode the later waits and watches would only time out without).
param(
    [Parameter(Mandatory = $true)][string]$Scenario,
    [string]$Acf = 'custom',
    [switch]$NoFlight,
    [switch]$Reload,
    [string]$RunsDir
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'xp.ps1')

$spec = Get-Content -Raw -Encoding UTF8 $Scenario | ConvertFrom-Json
# (2026-11-12) the acf of the aircraft folder this kit is in (xp.ps1); before,
# Aircraft/747-400-master by name
$acfPath = Get-XPAircraftRel $Acf
$acfTag = [IO.Path]::GetFileNameWithoutExtension($acfPath)
if (-not $RunsDir) { $RunsDir = Join-Path $PSScriptRoot 'runs' }
$script:XPRunsDir = $RunsDir   # STATUS.md beside the runs (xp.ps1)
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$out = Join-Path $RunsDir "${stamp}_$($spec.name)_$acfTag"
New-Item -ItemType Directory -Force -Path $out | Out-Null
$recDir = Join-Path $script:XPRoot 'Output\B747_flighttest'
New-Item -ItemType Directory -Force -Path $recDir | Out-Null
$logPath = Join-Path $script:XPRoot 'Log.txt'
# XTLua's callouts' Lua errors: each plugin's init.lua appends them to
# Output/B747_xtlua_errors.txt (XTLua prints them to no log and stops all
# the plugin's modules: s150, 2026-11-02); a new one stops the scenario
$xtErrPath = Join-Path $script:XPRoot 'Output\B747_xtlua_errors.txt'
$xtErrSize0 = if (Test-Path $xtErrPath) { (Get-Item $xtErrPath).Length } else { 0 }
$script:xtluaError = $null
function Get-XTLuaErrors {
    if (-not (Test-Path $xtErrPath)) { return @() }
    $fs = [IO.File]::Open($xtErrPath, 'Open', 'Read', 'ReadWrite')
    try {
        if ($fs.Length -le $xtErrSize0) { return @() }
        [void]$fs.Seek($xtErrSize0, 'Begin')
        $text = (New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)).ReadToEnd()
    } finally { $fs.Dispose() }
    return @($text -split "`r?`n" | Where-Object { $_ -ne '' })
}

$results = New-Object System.Collections.ArrayList
$wall = [Diagnostics.Stopwatch]::StartNew()
function Add-Result($step, [string]$status, [string]$detail, $value = $null) {
    $simT = $null
    try { $simT = [math]::Round((Get-XPDataref 'sim/time/total_running_time_sec'), 2) } catch { }
    $r = [ordered]@{
        n = $results.Count + 1; do = $step.do; status = $status; detail = $detail
        value = $value; note = $step.note; cite = $step.cite
        wall_s = [math]::Round($wall.Elapsed.TotalSeconds, 1); sim_t = $simT
    }
    [void]$results.Add($r)
    $mark = switch ($status) { 'pass' { 'PASS' } 'fail' { 'FAIL' } 'warn' { 'WARN' } default { '----' } }
    Write-Host ("[{0,6:N1}s] {1} {2} {3}" -f $wall.Elapsed.TotalSeconds, $mark, $step.do, $detail)
}
function Test-Op($actual, [string]$op, $expected) {
    # (2026-11-05 review 4) an array dataref read without its index: the
    # comparisons below filter its elements, so one element passed them
    # all; the element to be named ([n]). "contains" and "matches" read it
    # as one text, its elements joined by spaces (s258's ND icons)
    if ($actual -is [array] -and $op -ne 'contains' -and $op -ne 'matches') {
        throw "an array value for '$op': name its element ([n])"
    }
    switch ($op) {
        '=='      { return $actual -eq $expected }
        '!='      { return $actual -ne $expected }
        '>'       { return $actual -gt $expected }
        '>='      { return $actual -ge $expected }
        '<'       { return $actual -lt $expected }
        '<='      { return $actual -le $expected }
        'between' { return ($actual -ge $expected[0]) -and ($actual -le $expected[1]) }
        'outside' { return ($actual -lt $expected[0]) -or ($actual -gt $expected[1]) }
        'contains' { return ([string]$actual).Contains([string]$expected) }
        'matches' { return ([string]$actual) -cmatch [string]$expected }
        'in'      { return @($expected) -contains $actual }
        default   { throw "unknown op $op" }
    }
}
# a step's expected value(s); with "rel", offsets from a remembered value
$script:mem = @{}
function Get-Expected($step) {
    if (-not $step.rel) { return $step.value }
    $base = $script:mem[$step.rel]
    if ($null -eq $base) { throw "nothing remembered as $($step.rel)" }
    if ($step.value -is [array]) { return @(($base + $step.value[0]), ($base + $step.value[1])) }
    return $base + $step.value
}
# X-Plane can hang with the Web API still answering: the sim clock stops.
# Test-XPStuck says so once the clock has not moved for 30 s of wall time,
# not while the sim is paused (2026-11-05 review 4: before, a pause, such as
# the sim option's before the T/D, was taken for a hang)
$script:clock = @{ sim = $null; wall = 0.0 }
function Test-XPStuck {
    if ($null -eq $script:xtluaError) {
        $e = @(Get-XTLuaErrors)
        if ($e.Count -gt 0) { $script:xtluaError = $e[0] }
    }
    if ($null -ne $script:xtluaError) { return $true }
    $t = Get-XPDataref 'sim/time/total_running_time_sec'
    $now = $wall.Elapsed.TotalSeconds
    $paused = $false
    try { $paused = (Get-XPDataref 'sim/time/paused') -eq 1 } catch { }
    if ($paused -or $null -eq $script:clock.sim -or $t -ne $script:clock.sim) {
        $script:clock.sim = $t
        $script:clock.wall = $now
        return $false
    }
    return ($now - $script:clock.wall) -gt 30
}
function Get-StuckMessage {
    if ($null -ne $script:xtluaError) { return "XTLua stopped the plugin's modules on a Lua error: $($script:xtluaError)" }
    $p = Get-Process -Name 'X-Plane' -ErrorAction SilentlyContinue | Select-Object -First 1
    return "X-Plane stopped: the sim clock has not moved for {0:N0} s (process responding: {1})" -f `
        ($wall.Elapsed.TotalSeconds - $script:clock.wall), $(if ($p) { $p.Responding } else { 'no process' })
}

function Get-CasLines {
    $lines = @()
    foreach ($level in 'warning', 'caution', 'advisory', 'memo') {
        for ($i = 0; $i -lt 22; $i++) {
            $name = 'laminar/B747/CAS/gen_{0}_msg_{1:D3}' -f $level, $i
            try { $t = Get-XPDataref $name } catch { break }
            if ($t -and $t.Trim()) { $lines += "${level}: $($t.Trim())" }
        }
    }
    return $lines
}

# An air start with the engines running leaves some of them unlit now and
# then (2026-11-01: s202's first four runs, s205 and s206, N2 1 %, no
# generators, no A/P; 2026-11-02: s111 twice and the s219 runs, engines 3
# and 4 windmilling while 1 and 2 ran, s111's 148 kt clean then stalled and
# flew into the ground: X-Plane's crash set every engine on fire and
# seized). An engine whose fuel was cut a few seconds after the start still
# turned above 40 % N2 at 8 s and seemed to stop 20-30 s on, so 8 s after
# it every engine burning fuel, else the air start again, twice at most
# (before, engine 1's N2 alone and only after a reload). With every engine
# burning, the air start once more, not checked: the 8 s on X-Plane's start
# throttle (about 0.8) left the scenario's start behind (2026-11-03, the
# full run: s112 at 223 kt and some 470 ft low at its first step, not 180
# kt true at 2,500 ft; s108's speed); no engine has stayed unlit since the
# fuel's fix of 2026-11-02 (X-Plane's own fuel system until the fuel module
# has settled: 25 runs with no warn)
function Confirm-AirStartEngines($init) {
    $run = $init.engine_status
    if (-not ($init.lle_air_start -and $run -and $run.all_engines -and $run.all_engines.running)) { return }
    $n = 4
    try { $n = [int](Get-XPDataref 'sim/aircraft/engine/acf_num_engines') } catch { $n = 4 }
    for ($try = 1; $try -le 2; $try++) {
        Start-Sleep -Seconds 8
        $burning = @(Get-XPDataref 'sim/flightmodel2/engines/engine_is_burning_fuel')
        $off = @(0..($n - 1) | Where-Object { [int]$burning[$_] -ne 1 } | ForEach-Object { $_ + 1 })
        if ($off.Count -eq 0) {
            $t = Start-XPFlight $init
            Add-Result @{ do = 'flight' } 'info' ("every engine burning fuel 8 s after the air start: the air start once more for the scenario's start (sim time {0} s)" -f [math]::Round($t, 1))
            return
        }
        $t = Start-XPFlight $init
        Add-Result @{ do = 'flight' } 'warn' ("engines {0} off after the air start: the air start again (sim time {1} s)" -f ($off -join ','), [math]::Round($t, 1))
    }
}

# (2026-11-13, the 2026-11-12 review C-5) the scenario against the kit's
# keys (scenario_keys.json; tests/static/scenario_keys_test.lua checks
# every scenario with the same list): the problems, none for a good one.
# Before, a key the kit did not read was passed over: s256's and s257's
# CLR steps with "seconds": 1.5, for "duration", pressed the key once
function Test-ScenarioSpec($Spec, [string]$KeysFile = (Join-Path $PSScriptRoot 'scenario_keys.json')) {
    $def = Get-Content -Raw -Encoding UTF8 $KeysFile | ConvertFrom-Json
    $bad = New-Object System.Collections.ArrayList
    $topKeys = @($def.top.need) + @($def.top.may)
    $names = @($Spec.PSObject.Properties | ForEach-Object { $_.Name })
    foreach ($k in $names) { if ($topKeys -cnotcontains $k) { [void]$bad.Add("the scenario: unknown key '$k'") } }
    foreach ($k in @($def.top.need)) { if ($names -cnotcontains $k) { [void]$bad.Add("the scenario: no '$k'") } }
    $ops = @($def.ops); $levels = @($def.levels); $nums = @($def.numbers); $bools = @($def.booleans)
    $n = 0
    foreach ($step in @($Spec.steps)) {
        $n++
        $keys = @($step.PSObject.Properties | ForEach-Object { $_.Name })
        $kind = $step.do
        if (-not $kind) { [void]$bad.Add("step ${n}: no 'do'"); continue }
        $d = $def.steps.PSObject.Properties[[string]$kind]
        if (-not $d) { [void]$bad.Add("step ${n}: unknown step type '$kind'"); continue }
        $d = $d.Value
        $allowed = @($def.common) + @($d.need) + @($d.may)
        foreach ($k in $keys) { if ($allowed -cnotcontains $k) { [void]$bad.Add("step $n ($kind): unknown key '$k'") } }
        foreach ($k in @($d.need)) { if ($keys -cnotcontains $k) { [void]$bad.Add("step $n ($kind): no '$k'") } }
        if ($d.need_one_of) {
            $any = $false
            foreach ($group in @($d.need_one_of)) {
                $all = $true
                foreach ($k in @($group)) { if ($keys -cnotcontains $k) { $all = $false } }
                if ($all) { $any = $true }
            }
            if (-not $any) { [void]$bad.Add("step $n ($kind): needs " + ((@($d.need_one_of) | ForEach-Object { @($_) -join ' and ' }) -join ', or ')) }
        }
        foreach ($k in $keys) {
            $v = $step.$k
            if ($nums -ccontains $k -and -not ($v -is [int] -or $v -is [long] -or $v -is [double] -or $v -is [decimal])) { [void]$bad.Add("step $n ($kind): '$k' not a number") }
            if ($bools -ccontains $k -and -not ($v -is [bool])) { [void]$bad.Add("step $n ($kind): '$k' not true or false") }
        }
        if ($keys -ccontains 'op' -and $ops -cnotcontains [string]$step.op) { [void]$bad.Add("step $n ($kind): unknown op '$($step.op)'") }
        if ($keys -ccontains 'level' -and $levels -cnotcontains [string]$step.level) { [void]$bad.Add("step $n ($kind): unknown level '$($step.level)'") }
        if (($step.op -ceq 'between' -or $step.op -ceq 'outside') -and @($step.value).Count -ne 2) { [void]$bad.Add("step $n ($kind): '$($step.op)' needs two values") }
        if ($keys -ccontains 'until') {
            $u = $step.until
            $uKeys = @($u.PSObject.Properties | ForEach-Object { $_.Name })
            $uAllowed = @($def.until.need) + @($def.until.may)
            foreach ($k in $uKeys) { if ($uAllowed -cnotcontains $k) { [void]$bad.Add("step $n ($kind): unknown key '$k' in 'until'") } }
            foreach ($k in @($def.until.need)) { if ($uKeys -cnotcontains $k) { [void]$bad.Add("step $n ($kind): no '$k' in 'until'") } }
            if ($uKeys -ccontains 'op' -and $ops -cnotcontains [string]$u.op) { [void]$bad.Add("step $n ($kind): unknown op '$($u.op)' in 'until'") }
        }
    }
    return $bad.ToArray()
}

# (2026-11-13, the 2026-11-12 review T-5) a flight without "weight": the
# kit's 270 t (269,979 kg with the custom acf: no payload, 86,535 kg of fuel
# in the main tanks, as s108, s292 and six more), the weight nearly every
# scenario without one was written and passed at. Before, the weight the
# last flight left: s142 flew at 270, 274, 280, 310 and 340 t, s114 at 270,
# 280 and 310 t, and s157 failed at 310 t
$KitWeight = [ordered]@{
    payload_weight_in_kilograms  = @(0, 0, 0, 0, 0, 0, 0, 0, 0)
    fueltank_weight_in_kilograms = @(0, 13499.4, 29767.9, 29767.9, 13499.4, 0, 0, 0, 0)
}

# (2026-11-13, the 2026-11-12 review 21) LuaJIT for the recording's check
# (tools\frame_jumps.lua): LUAJIT, luajit on the PATH, or the development
# PC's %USERPROFILE%\tools\luajit\bin\luajit.exe; none: the check skipped
function Find-LuaJit {
    if ($env:LUAJIT -and (Test-Path -LiteralPath $env:LUAJIT)) { return $env:LUAJIT }
    $c = Get-Command luajit -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    if ($env:USERPROFILE) {
        $p = Join-Path $env:USERPROFILE 'tools\luajit\bin\luajit.exe'
        if (Test-Path -LiteralPath $p) { return $p }
    }
    return $null
}

# the first Log.txt line of this run, for the excerpt at the end
$logStart = if (Test-Path $logPath) { (Get-Content $logPath).Count } else { 0 }

# the result files (result.json, result.md) from the results so far; also
# for a scenario that did not start and a run that ended on an error
$loaded = ''
# (2026-11-13) the start's weight (kg), outside air temperature (deg C) and
# engine type (laminar/B747/engines/type: 0 P&W, 1 GE, 2 RR), and the load
# factor while an A/P flew in the air (frame_jumps.lua): $null unknown
$script:startInfo = [ordered]@{ weight_kg = $null; oat_c = $null; engine_type = $null }
$script:apAirG = $null
function Complete-Run {
    $summary = [ordered]@{
        scenario = $spec.name; description = $spec.description; acf = $acfPath; loaded = $loaded
        started = $stamp; wall_s = [math]::Round($wall.Elapsed.TotalSeconds, 1)
        start_weight_kg = $script:startInfo.weight_kg; oat_c = $script:startInfo.oat_c; engine_type = $script:startInfo.engine_type
        ap_air_g = $script:apAirG
        pass = @($results | Where-Object { $_.status -eq 'pass' }).Count
        fail = @($results | Where-Object { $_.status -eq 'fail' }).Count
        warn = @($results | Where-Object { $_.status -eq 'warn' }).Count
        steps = $results
    }
    $summary | ConvertTo-Json -Depth 10 | Out-File -Encoding utf8 (Join-Path $out 'result.json')
    $startMd = ''
    if ($null -ne $script:startInfo.weight_kg) { $startMd += "、重さ {0:N1} t" -f ($script:startInfo.weight_kg / 1000) }
    if ($null -ne $script:startInfo.oat_c) { $startMd += "、外気温 {0:N0} °C" -f $script:startInfo.oat_c }
    if ($null -ne $script:startInfo.engine_type) { $startMd += "、エンジン " + (Format-EngineType $script:startInfo.engine_type) }
    if ($script:apAirG) { $startMd += "、A/P の空中の荷重倍数 {0:N3}〜{1:N3} g" -f $script:apAirG.lo, $script:apAirG.hi }
    $md = @("# $($spec.name) ($acfTag)", '', "$($spec.description)", '',
        "- 開始: $stamp、所要 $($summary.wall_s) s、PASS $($summary.pass) / FAIL $($summary.fail) / WARN $($summary.warn)$startMd", '',
        '| # | 種類 | 結果 | 内容 | メモ | 出典 | sim 時刻 |', '|---|---|---|---|---|---|---|')
    foreach ($r in $results) {
        $md += "| $($r.n) | $($r.do) | $($r.status) | $(($r.detail -replace '\|', '\|')) | $($r.note) | $($r.cite) | $($r.sim_t) |"
    }
    $md | Out-File -Encoding utf8 (Join-Path $out 'result.md')
    return $summary
}
function Format-EngineType($Type) {
    switch ([int]$Type) { 0 { 'P&W' } 1 { 'GE' } 2 { 'RR' } default { "type $Type" } }
}

# (2026-11-13, the 2026-11-12 review C-5) a scenario the kit cannot read
# as written does not start: its problems are the result (exit status 4)
$specBad = @(Test-ScenarioSpec $spec)
if ($specBad.Count -gt 0) {
    foreach ($b in $specBad) { Add-Result @{ do = 'scenario' } 'fail' $b }
    $summary = Complete-Run
    Add-XPStatus ("not started {0} ({1}): the scenario's steps: {2}" -f $spec.name, $acfTag, ($specBad -join '; '))
    Write-Host "result: $out  (pass $($summary.pass), fail $($summary.fail), warn $($summary.warn))"
    exit 4
}

# (2026-11-12, TESTING.md 4.6) X-Plane's memory and the system's commit
# charge: a flight's load that reaches the commit limit ends X-Plane (the
# user's PC with much scenery, twice). With too little left the scenario
# does not start
$mem0 = Get-XPMemory
Add-Result @{ do = 'memory' } 'info' (Format-XPMemory $mem0)
$memWhy = Test-XPMemory $mem0
if ($memWhy -and -not $NoFlight) {
    Add-Result @{ do = 'memory' } 'fail' "the scenario not started: $memWhy"
    $summary = Complete-Run
    Add-XPStatus ("not started {0} ({1}): {2}" -f $spec.name, $acfTag, $memWhy)
    Write-Host "result: $out  (pass $($summary.pass), fail $($summary.fail), warn $($summary.warn))"
    exit 3
}

# (2026-11-12, TESTING.md 4.6) the user's hardware off and X-Plane's "start
# with the engines running" on for the run; put back in the finally below
# (xp.ps1), also when the run fails or is interrupted
# a line that begins with "!" is a warning (X-Plane did not take a setting)
function Add-SettingNotes($Notes) {
    foreach ($n in @($Notes)) {
        if (-not $n) { continue }      # (no note: @($null) is one empty item)
        if ($n.StartsWith('!')) { Add-Result @{ do = 'settings' } 'warn' $n.Substring(1) } else { Add-Result @{ do = 'settings' } 'info' $n }
    }
}
$settingsNotes = @(Enter-XPTestSettings)
Add-SettingNotes $settingsNotes
$settingsLate = @($settingsNotes | Where-Object { $_ -match 'startup_running: not set' }).Count -gt 0
Add-XPStatus ("start {0} ({1}): {2}; {3}" -f $spec.name, $acfTag, (Format-XPMemory $mem0),
    (@($settingsNotes | Where-Object { $_ } | ForEach-Object { $_ -replace '^!', 'WARNING: ' }) -join '; '))
$fatal = $null
try {

$freshLoad = $false
if (-not $NoFlight) {
    $init = $spec.flight | ConvertTo-Json -Depth 30 | ConvertFrom-Json
    if ($null -eq $init.weight) {
        $init | Add-Member -NotePropertyName weight -NotePropertyValue $KitWeight -Force
        Add-Result @{ do = 'flight' } 'info' "no weight in the scenario: the kit's 270 t (no payload, 86,535 kg of fuel in the main tanks)"
    }
    $aircraft = @{ path = $acfPath }
    # a livery (its folder name under liveries/) picks the engine type: B747-400_simconfig.dat
    if ($spec.livery) { $aircraft.livery = $spec.livery }
    $init | Add-Member -NotePropertyName aircraft -NotePropertyValue $aircraft -Force
    Write-Host "starting flight: $acfPath"
    # A fresh load: the aircraft's native plugin's option (0 or 1, from its
    # preferences when it loads; a write does not save it) turned over
    # before the start stays turned over on an aircraft not loaded again.
    # Before, a load in Log.txt or a start slower than 45 s; 2026-11-02 a
    # start slow for its scenery (161 s) was taken for a load and s213 ran
    # the old code. Without the 747 loaded (no such dataref) the old rule.
    $markRef = 'laminar/B747/options/auto_step_climb'
    $markWas = $null
    $mark = $null
    try {
        $markWas = [int](Get-XPDataref $markRef)
        $mark = 1 - $markWas
        Set-XPDataref $markRef $mark
        if ([int](Get-XPDataref $markRef) -ne $mark) { $markWas = $null }
    } catch { $markWas = $null }
    $loadsBefore = Get-XPAircraftLoads
    $startWatch = [Diagnostics.Stopwatch]::StartNew()
    if ($settingsLate) {
        # X-Plane without a flight yet (no datarefs before): the settings
        # written while the flight loads (xp.ps1)
        $t = Start-XPFlightLate $init
        Add-SettingNotes $script:XPLateNotes
        $settingsLate = @($script:XPLateNotes).Count -eq 0
    } else {
        $t = Start-XPFlight $init
    }
    if ($null -ne $markWas) {
        $script:XPDrefs.Remove($markRef)
        $now = $null
        try { $now = [int](Get-XPDataref $markRef) } catch { $now = $null }
        $freshLoad = ($now -ne $mark) -or ((Get-XPAircraftLoads) -gt $loadsBefore)
        if (-not $freshLoad) { Set-XPDataref $markRef $markWas }
        if ($freshLoad) { $script:XPDrefs = @{}; $script:XPCmds = @{} }
    } else {
        # a load in Log.txt, or a start this slow: the 747's load takes
        # 60-120 s and a flight on the loaded aircraft 10-15 s (2026-11-01:
        # fresh loads with no new "Loading airplane" line)
        $freshLoad = ((Get-XPAircraftLoads) -gt $loadsBefore) -or ($startWatch.Elapsed.TotalSeconds -gt 45)
    }
    Add-Result @{ do = 'flight' } 'info' ("flight running (sim time {0} s){1}" -f [math]::Round($t, 1), $(if ($freshLoad) { ', aircraft loaded' } else { '' }))
    # the test's settings again where X-Plane changed them with the start;
    # those the Web API did not have before a first flight (no datarefs
    # until one is loaded) taken now
    Add-SettingNotes (Confirm-XPTestSettings)
    if ($settingsLate -and $freshLoad) {
        Add-Result @{ do = 'settings' } 'warn' 'sim/operation/prefs/startup_running could not be set before the aircraft loaded: at the user''s 0 the aircraft came up as on a cold airplane (run the scenario again)'
    }
}
if ($spec.reload -eq $true -and -not $NoFlight) { $Reload = $true }
# Reloading right after X-Plane has loaded the aircraft hung X-Plane twice
# (2026-10-23, docs/overhaul/TESTING.md §4.6); a freshly loaded aircraft
# needs no reload anyway.
if ($Reload -and $freshLoad) {
    Add-Result @{ do = 'reload' } 'info' 'no reload: the flight start loaded the aircraft'
    $Reload = $false
}
if ($Reload) {
    # let the aircraft's plugins settle before unloading them
    $since = Get-XPDataref 'sim/time/total_running_time_sec'
    Wait-XP { (Get-XPDataref 'sim/time/total_running_time_sec') -gt $since + 20 } 120 1000 | Out-Null
    # X-Plane drops the command while it is still settling after a flight
    # load, so wait for the new load in Log.txt and try again if none comes.
    $loads = Get-XPAircraftLoads
    $reloaded = $false
    for ($try = 1; $try -le 3 -and -not $reloaded; $try++) {
        # (2026-11-09) the command's request may time out (30 s) while X-Plane
        # reloads: the load is seen in Log.txt all the same. Before, the
        # timeout ended the scenario with no result (the v7 list's 353 t LRC
        # check twice; the perf session's auto flight three times)
        try { Invoke-XPCommand 'sim/operation/reload_aircraft_no_art' } catch {
            Add-Result @{ do = 'reload' } 'info' "the reload command's request: $($_.Exception.Message) (the load looked for in Log.txt)"
        }
        $reloaded = $null -ne (Wait-XP { (Get-XPAircraftLoads) -gt $loads } 60 1000)
    }
    if (-not $reloaded) { throw 'the aircraft did not reload' }
    $script:XPDrefs = @{}
    $script:XPCmds = @{}
    $t = Wait-XPSimRunning -TimeoutSec 600
    Add-Result @{ do = 'reload' } 'info' "aircraft reloaded (sim time $([math]::Round($t,1)) s)"
    # An air start flies on the scenario before's systems until the reload
    # and comes back from it where it got to (s15: 41,000 ft and 80 kt, not
    # FL350 and M0.85, then a stall with the custom acf's stall of
    # 2026-10-25), so the reloaded aircraft gets the air start again (the
    # same aircraft: X-Plane keeps it and its reloaded plugins).
    if ($init.lle_air_start) {
        $t = Start-XPFlight $init
        Add-Result @{ do = 'flight' } 'info' ("the air start again on the reloaded aircraft (sim time {0} s)" -f [math]::Round($t, 1))
        Confirm-AirStartEngines $init
    }
} elseif (-not $NoFlight) {
    Confirm-AirStartEngines $init
}
$loaded = Get-XPDataref 'sim/aircraft/view/acf_relative_path'
Add-Result @{ do = 'aircraft' } 'info' $loaded
# (2026-11-13, the 2026-11-12 review T-5) the start's weight, outside air
# temperature and engine type, into the result (result.json, result.md)
foreach ($p in @(@('weight_kg', 'sim/flightmodel/weight/m_total'), @('oat_c', 'sim/weather/aircraft/temperature_ambient_deg_c'),
        @('engine_type', 'laminar/B747/engines/type'))) {
    try { $script:startInfo[$p[0]] = [math]::Round([double](Get-XPDataref $p[1]), 1) } catch { $script:startInfo[$p[0]] = $null }
}
Add-Result @{ do = 'aircraft' } 'info' ("the start: {0} t, outside air {1} deg C, engines {2}" -f `
    $(if ($null -ne $script:startInfo.weight_kg) { [math]::Round($script:startInfo.weight_kg / 1000, 1) } else { '?' }),
    $(if ($null -ne $script:startInfo.oat_c) { [math]::Round($script:startInfo.oat_c) } else { '?' }),
    $(if ($null -ne $script:startInfo.engine_type) { Format-EngineType $script:startInfo.engine_type } else { '?' }))
# (after the reload and the air starts)
Add-SettingNotes (Confirm-XPTestSettings)
# The aircraft's native plugin's sim options (Plugins > 747-400), read from
# the user's preferences at each load: off for the scenario, not saved (a
# write does not save them). 2026-11-08: the user's "Auto step climb", on
# since 11-06, put the MCP at the step altitude and pushed the altitude
# selector in s264's cruise. A scenario that needs one turns it on in its
# steps (s204, s205, s252; the automatic fuel management, 2026-11-09: s274).
foreach ($opt in 'laminar/B747/options/auto_step_climb', 'laminar/B747/options/pause_at_td', 'laminar/B747/options/auto_fuel_mgmt') {
    try {
        if ([int](Get-XPDataref $opt) -ne 0) {
            Set-XPDataref $opt 0
            Add-Result @{ do = 'options' } 'info' "$opt was on: off for the scenario (not saved)"
        }
    } catch { }
}
$fov0 = Get-XPDataref 'sim/graphics/view/field_of_view_deg'

$stopped = $false
# (2026-11-09) a failed step with "stop": the scenario ends (s271's first
# run: its DIRECT TO not taken, the scenario flew level for 50 minutes
# through every later wait's timeout)
$failStop = $false
$recording = $false
foreach ($step in $spec.steps) {
    if ($stopped) { break }
    $before = $results.Count
    try {
        if (Test-XPStuck) { throw 'stuck' }
        switch ($step.do) {
            'record_start' { Invoke-XPCommand 'FlyWithLua/B747_flighttest/start'; $recording = $true; Add-Result $step 'info' 'recorder started' }
            'record_stop'  { Invoke-XPCommand 'FlyWithLua/B747_flighttest/stop'; $recording = $false; Start-Sleep -Seconds 2; Add-Result $step 'info' 'recorder stopped' }
            'mark'         { Invoke-XPCommand 'FlyWithLua/B747_flighttest/mark'; Add-Result $step 'info' 'mark' }
            'traffic' {
                @($step.targets) -join "`n" | Out-File -Encoding ascii (Join-Path $recDir 'traffic.txt')
                Invoke-XPCommand 'FlyWithLua/B747_traffic/start'
                Add-Result $step 'info' ("traffic: " + (@($step.targets) -join ' | '))
            }
            'traffic_stop' { Invoke-XPCommand 'FlyWithLua/B747_traffic/stop'; Add-Result $step 'info' 'traffic stopped' }
            'route' {
                @($step.entries) -join "`n" | Out-File -Encoding ascii (Join-Path $recDir 'route.txt')
                Invoke-XPCommand 'FlyWithLua/B747_route/load'
                Add-Result $step 'info' ("route: " + (@($step.entries) -join ' | '))
            }
            'route_clear' { Invoke-XPCommand 'FlyWithLua/B747_route/clear'; Add-Result $step 'info' 'route cleared' }
            'cmd' {
                $d = if ($step.duration) { [double]$step.duration } else { 0 }
                $reps = if ($step.repeat) { [int]$step.repeat } else { 1 }
                for ($k = 0; $k -lt $reps; $k++) {
                    Invoke-XPCommand $step.name $d
                    if ($d -gt 0 -and -not $step.async) { Start-Sleep -Milliseconds ([int]($d * 1000) + 200) }
                    elseif ($reps -gt 1) { Start-Sleep -Milliseconds 50 }
                }
                Add-Result $step 'info' $(if ($reps -gt 1) { "$($step.name) x $reps" } else { $step.name })
            }
            'set' {
                $v = Get-Expected $step
                if ($step.round) { $v = [math]::Round($v / [double]$step.round) * [double]$step.round }
                Set-XPDataref $step.dref $v; Add-Result $step 'info' "$($step.dref) = $v"
            }
            'switch' {
                $v = Get-XPDataref $step.dref
                $n = 0
                while ([math]::Abs($v - [double]$step.value) -gt 0.01 -and $n -lt 6) {
                    $c = if ($v -gt $step.value -and $step.cmd_down) { $step.cmd_down } else { $step.cmd }
                    Invoke-XPCommand $c
                    Start-Sleep -Milliseconds 600
                    $v = Get-XPDataref $step.dref
                    $n++
                }
                $ok = [math]::Abs($v - [double]$step.value) -le 0.01
                Add-Result $step $(if ($ok) { 'pass' } else { 'fail' }) "$($step.dref) -> $v after $n press(es)" $v
            }
            'wait' {
                $timeout = if ($step.timeout) { [double]$step.timeout } else { 60 }
                $want = Get-Expected $step
                $last = $null
                $script:stuck = $false
                $sec = Wait-XP {
                    if (Test-XPStuck) { $script:stuck = $true; return $true }
                    $script:lastValue = Get-XPDataref $step.dref; Test-Op $script:lastValue $step.op $want
                } $timeout 500
                if ($script:stuck) { throw 'stuck' }
                $last = $script:lastValue
                if ($null -ne $sec) { Add-Result $step 'pass' ("{0} {1} {2} after {3:N1} s" -f $step.dref, $step.op, ($want -join '..'), $sec) $last }
                else { Add-Result $step $(if ($step.level -eq 'warn') { 'warn' } else { 'fail' }) ("{0} {1} {2} not reached in {3} s (last {4})" -f $step.dref, $step.op, ($want -join '..'), $timeout, $last) $last }
            }
            'watch' {
                $timeout = if ($step.timeout) { [double]$step.timeout } else { 60 }
                $u = $step.until
                $uwant = if ($u) { Get-Expected $u } else { $null }
                $hi = $null; $lo = $null; $n = 0; $met = $false
                $t0 = Get-Date
                while (((Get-Date) - $t0).TotalSeconds -lt $timeout) {
                    if (Test-XPStuck) { throw 'stuck' }
                    $v = [double](Get-XPDataref $step.dref)
                    if ($step.abs) { $v = [math]::Abs($v) }
                    # the sample at which the until condition is seen is not
                    # the watched stretch's: the two reads are two requests
                    # and the value may be the next frame's (2026-11-04: s98
                    # took the next leg's cross-track error, 0.68 nm, read
                    # in the frame the procedure turn ended)
                    if ($u -and (Test-Op (Get-XPDataref $u.dref) $u.op $uwant)) { $met = $true; break }
                    if ($null -eq $hi -or $v -gt $hi) { $hi = $v }
                    if ($null -eq $lo -or $v -lt $lo) { $lo = $v }
                    $n++
                    Start-Sleep -Milliseconds 250
                }
                $ok = $met -or -not $u
                # (2026-11-13, case 23) "rel": min and max from a remembered
                # value (the altitude before a turn, for one)
                $base = 0.0
                if ($step.rel) {
                    $base = $script:mem[$step.rel]
                    if ($null -eq $base) { throw "nothing remembered as $($step.rel)" }
                }
                if ($null -ne $step.max -and $hi -gt [double]$step.max + $base) { $ok = $false }
                if ($null -ne $step.min -and $lo -lt [double]$step.min + $base) { $ok = $false }
                # (2026-11-13) the spread: a change within a stretch whatever
                # its level (the pitch's swing in the gusts, the review's B3)
                if ($null -ne $step.spread -and ($null -eq $hi -or ($hi - $lo) -gt [double]$step.spread)) { $ok = $false }
                $status = if ($ok) { 'pass' } elseif ($step.level -eq 'warn') { 'warn' } else { 'fail' }
                $why = if (-not $u) { '' } elseif ($met) { " until {0} {1} {2}" -f $u.dref, $u.op, ($uwant -join '..') } else { " ({0} {1} {2} not reached in {3} s)" -f $u.dref, $u.op, ($uwant -join '..'), $timeout }
                $sp = if ($null -ne $step.spread -and $null -ne $hi) { (" spread {0:N3} (at most {1})" -f ($hi - $lo), $step.spread) } else { '' }
                Add-Result $step $status ("{0}{1}: {2} samples, {3:N3} .. {4:N3} (max {5}, min {6}){7}{8}" -f $(if ($step.abs) { '|' + $step.dref + '|' } else { $step.dref }), '', $n, $lo, $hi, $step.max, $step.min, $sp, $why) $hi
            }
            'check' {
                $want = Get-Expected $step
                $v = Get-XPDataref $step.dref
                $ok = Test-Op $v $step.op $want
                $status = if ($ok) { 'pass' } elseif ($step.level -eq 'warn') { 'warn' } else { 'fail' }
                Add-Result $step $status ("{0} = {1} (want {2} {3})" -f $step.dref, $v, $step.op, ($want -join '..')) $v
            }
            'remember' {
                $v = Get-XPDataref $step.dref
                $script:mem[$step.as] = $v
                Add-Result $step 'info' ("{0} = {1} = {2}" -f $step.as, $step.dref, $v) $v
            }
            'sleep' { Start-Sleep -Milliseconds ([int]([double]$step.seconds * 1000)); Add-Result $step 'info' "slept $($step.seconds) s" }
            'copy' {
                $acfRoot = Join-Path $PSScriptRoot '..\..'
                $dst = Join-Path $acfRoot $step.to
                New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
                Copy-Item -Force (Join-Path $acfRoot $step.from) $dst
                # the copy is the newest file there (2026-11-03): the FMC takes
                # the simbrief folder's newest .fms and OFP, and the copy kept
                # its source's date (11-01) under the user's plan fetched at
                # 10:06 (s203: its OFP not used, no winds)
                (Get-Item $dst).LastWriteTime = Get-Date
                Add-Result $step 'info' "copied $($step.from) to $($step.to)"
            }
            'remove' {
                if ($step.path_dref) {
                    # (2026-11-22) the file a string dataref names from
                    # X-Plane's folder (the FMC's laminar/B747/fms/company/
                    # fms_file and ofp_file: the latest SimBrief OFP's name
                    # goes with the user's flight, s218), and only one in
                    # the aircraft's simbrief folder. (2026-11-24, the stage
                    # 4 review's NAV-2) Only one written since the scenario
                    # began: after a fetch that failed, those datarefs name
                    # the folder's newest older file, the user's own OFP.
                    $rel = ([string](Get-XPDataref $step.path_dref)).Trim([char]0).Trim()
                    $began = (Get-Date).AddSeconds(-$wall.Elapsed.TotalSeconds)
                    $rm = Get-XPRemovablePath $rel ([IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))) $began
                    if ($rm.path) {
                        Remove-Item -Force -LiteralPath $rm.path
                        Add-Result $step 'info' "removed $rel ($($step.path_dref))"
                    } elseif ($rm.why -eq 'older') {
                        Add-Result $step 'warn' "not removed: $($step.path_dref) = '$rel' was written before the scenario began (not this run's file)"
                    } elseif ($rm.why -eq 'missing') {
                        Add-Result $step 'info' "nothing to remove: $($step.path_dref) = '$rel' is no file"
                    } else {
                        Add-Result $step 'warn' "not removed: $($step.path_dref) = '$rel' is no file in the aircraft's simbrief folder"
                    }
                } else {
                    $p = Join-Path (Join-Path $PSScriptRoot '..\..') $step.path
                    if (Test-Path $p) { Remove-Item -Force $p }
                    Add-Result $step 'info' "removed $($step.path)"
                }
            }
            'snapshot' {
                $vals = [ordered]@{}
                foreach ($d in $step.drefs) { try { $vals[$d] = Get-XPDataref $d } catch { $vals[$d] = 'ERROR' } }
                Add-Result $step 'info' (($vals.Keys | ForEach-Object { "$_=$($vals[$_])" }) -join '; ') $vals
            }
            'cas' {
                $lines = @(Get-CasLines)
                $detail = "{0} line(s): {1}" -f $lines.Count, ($lines -join ' | ')
                if ($null -ne $step.has -or $null -ne $step.lacks) {
                    # (2026-11-13) a text each line is searched for (its
                    # level before it: "caution: >ENG 4 SHUTDOWN")
                    $miss = @(@($step.has) | Where-Object { $_ } | Where-Object { $h = [string]$_; -not ($lines | Where-Object { $_.Contains($h) }) })
                    $there = @(@($step.lacks) | Where-Object { $_ } | Where-Object { $h = [string]$_; [bool]($lines | Where-Object { $_.Contains($h) }) })
                    $ok = $miss.Count -eq 0 -and $there.Count -eq 0
                    $why = @()
                    if ($miss.Count) { $why += 'missing: ' + ($miss -join ', ') }
                    if ($there.Count) { $why += 'there: ' + ($there -join ', ') }
                    $status = if ($ok) { 'pass' } elseif ($step.level -eq 'warn') { 'warn' } else { 'fail' }
                    Add-Result $step $status ($(if ($why.Count) { ($why -join '; ') + '; ' } else { '' }) + $detail) $lines
                } else {
                    Add-Result $step 'info' $detail $lines
                }
            }
            'view' {
                # head pitch/heading in degrees from the captain's eye point, and
                # a field of view for a close look (back to the user's after)
                $presets = @{ forward = @(0, 0); panel = @(-28, 20); overhead = @(58, 48); eicas = @(-22, 29)
                    bleed = @(19, 70, 25); lights = @(17.3, 62.5, 12) }
                $v = if ($step.name) { $presets[$step.name] } else { @($step.the, $step.psi, $step.fov) }
                if (-not $v) { throw "unknown view preset $($step.name)" }
                $fov = if ($v.Count -gt 2 -and $v[2]) { $v[2] } else { $fov0 }
                Set-XPDataref 'sim/graphics/view/field_of_view_deg' $fov
                Set-XPDataref 'sim/graphics/view/pilots_head_the' $v[0]
                Set-XPDataref 'sim/graphics/view/pilots_head_psi' $v[1]
                Start-Sleep -Seconds 1
                Add-Result $step 'info' ("view pitch {0} heading {1} fov {2}" -f $v[0], $v[1], $fov)
            }
            'cdu' {
                # FCOM's key names to the CDU's commands (MENU is the FIX
                # command, DEP ARR the CLB one, HOLD the DEP_ARR one:
                # B744.createfms.lua); EXEC held 0.2 s like the scenarios' own
                # EXEC steps
                $id = if ($step.cdu) { $step.cdu } else { 'fms1' }
                $names = @{ RTE = 'func_key/fpln'; LEGS = 'func_key/legs'; DEPARR = 'func_key/clb'; HOLD = 'func_key/dep_arr'; MENU = 'func_key/fix'
                    INITREF = 'func_key/index'; PROG = 'func_key/prog'; NAVRAD = 'func_key/navrad'; VNAV = 'func_key/des'
                    PREV = 'func_key/prev_pg'; NEXT = 'func_key/next_pg'; EXEC = 'key/execute'; DEL = 'key/del'; CLR = 'key/clear'
                    ATC = 'func_key/crz'; FMCCOMM = 'func_key/hold' }
                $padNotes = New-Object System.Collections.ArrayList
                foreach ($k in @($step.keys)) {
                    $k = [string]$k
                    if ($k -cmatch '^[LR][1-6]$') {
                        Invoke-XPCommand "laminar/B747/$id/ls_key/$k"
                        Start-Sleep -Milliseconds 500
                    } elseif ($k -cmatch '^[A-Z]+$' -and $names.ContainsKey($k)) {
                        $d = if ($k -ceq 'EXEC') { 0.2 } else { 0 }
                        Invoke-XPCommand "laminar/B747/$id/$($names[$k])" $d
                        Start-Sleep -Milliseconds 500
                    } elseif ($k -ceq '?SEL') {
                        # the Captain's CDU shows its lines in fms3 (§4.6)
                        if ($id -ne 'fms1') { throw "cdu: ?SEL on the Captain's CDU (fms1) only" }
                        if ([string](Get-XPDataref 'laminar/B747/fms3/Line01_L') -match 'SELECT DESIRED WPT') {
                            Invoke-XPCommand "laminar/B747/$id/ls_key/L1"
                            Start-Sleep -Milliseconds 500
                        }
                    } else {
                        $text = if ($k.StartsWith('=')) { $k.Substring(1) } else { $k }
                        # the keys, the same key again a while later, and the
                        # Captain's scratchpad read back (xp.ps1's Send-XPCduText:
                        # s198's COST INDEX 100 came in as 10 on 2026-11-24)
                        $n = Send-XPCduText $id $text
                        if ($n) { [void]$padNotes.Add($n) }
                        Start-Sleep -Milliseconds 100
                    }
                }
                Add-Result $step 'info' ("cdu {0}: {1}" -f $id, (@($step.keys) -join ' '))
                if ($padNotes.Count -gt 0) { Add-Result $step 'warn' (@($padNotes) -join '; ') }
            }
            'shot' {
                $via = 'sim/operation/screenshot'
                if ($step.via) { $via = [string]$step.via }
                $f = Save-XPScreenshot (Join-Path $out ("shot_{0:D2}_{1}.png" -f ($results.Count + 1), $step.name)) 30 $via
                $text = Split-Path -Leaf $f
                if ($step.via) { $text += " (via $via)" }
                Add-Result $step 'info' $text
            }
            default { throw "unknown step type: $($step.do)" }
        }
    } catch {
        if ($_.Exception.Message -eq 'stuck') {
            Add-Result $step 'fail' (Get-StuckMessage)
            $stopped = $true
        } else {
            Add-Result $step 'fail' "error: $($_.Exception.Message)"
        }
    }
    if (-not $stopped -and $step.stop) {
        for ($i = $before; $i -lt $results.Count; $i++) {
            if ($results[$i].status -eq 'fail') { $failStop = $true }
        }
        if ($failStop) {
            Add-Result @{ do = 'stop' } 'info' 'a failed step with "stop": the scenario ends here'
            $stopped = $true
        }
    }
}
if (-not $stopped -or $failStop) { try { Set-XPDataref 'sim/graphics/view/field_of_view_deg' $fov0 } catch { } }
if ($failStop -and $recording) { try { Invoke-XPCommand 'FlyWithLua/B747_flighttest/stop'; Start-Sleep -Seconds 2 } catch { } }

# collect the recorder output and the Log.txt lines of this run: only what
# this run wrote (2026-11-03: a scenario without record_start got the
# recording of the last scenario that had one)
$runStart = (Get-Date).AddSeconds(-$wall.Elapsed.TotalSeconds)
foreach ($f in 'session.csv', 'events.csv', 'summary.txt') {
    $p = Join-Path $recDir $f
    if ((Test-Path $p) -and (Get-Item $p).LastWriteTime -ge $runStart) { Copy-Item $p (Join-Path $out $f) -Force }
}
if (Test-Path $logPath) {
    $log = Get-Content $logPath
    $log[$logStart..($log.Count - 1)] | Out-File -Encoding utf8 (Join-Path $out 'log_full.txt')
    $log[$logStart..($log.Count - 1)] | Where-Object { $_ -match '(?i)\bE/|error|LUA|xtlua|fail|missing|cannot|unable|replaced' } |
        Out-File -Encoding utf8 (Join-Path $out 'log_errors.txt')
    # (2026-11-13, the 2026-11-12 review C-3) those about the aircraft: a warn
    $acLines = @(Get-XPAircraftLogErrors @($log[$logStart..($log.Count - 1)]) ($acfPath -replace '[^/]+$', ''))
    if ($acLines.Count -gt 0) {
        $acLines | Out-File -Encoding utf8 (Join-Path $out 'log_aircraft.txt')
        $kinds = @($acLines | ForEach-Object { ($_ -replace '^\W*[\d:.]+\s+', '') } | Select-Object -Unique)
        Add-Result @{ do = 'log' } 'warn' ("{0} line(s) of Log.txt about the aircraft (log_aircraft.txt): {1}" -f $acLines.Count,
            (($kinds | Select-Object -First 3) -join ' | '))
    }
}
# (2026-11-13, the 2026-11-12 review 21) the recording's long frames and the
# steps at them (tools\frame_jumps.lua): a step of the AFDS's or the A/T's
# command, the controls or the trim within a long frame is a warn (the
# jumps after X-Plane stood still: REVIEW_2026-11-12.md D-1); the steps
# elsewhere (the modes' changes) in frame_jumps.txt only. And the load
# factor while an A/P flew in the air, into the result
$csv = Join-Path $out 'session.csv'
if (Test-Path -LiteralPath $csv) {
    $lj = Find-LuaJit
    if (-not $lj) {
        Add-Result @{ do = 'frames' } 'info' 'the recording not checked for long frames: no LuaJIT (LUAJIT)'
    } else {
        $eap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $fj = @(& $lj (Join-Path $PSScriptRoot 'tools\frame_jumps.lua') $csv -s)
        $fjCode = $LASTEXITCODE
        $ErrorActionPreference = $eap
        @($fj | Where-Object { -not ([string]$_).StartsWith('#') }) | Out-File -Encoding utf8 (Join-Path $out 'frame_jumps.txt')
        $sum = @($fj | Where-Object { ([string]$_).StartsWith('#summary ') }) | Select-Object -First 1
        if ($fjCode -ne 0 -or -not $sum) {
            Add-Result @{ do = 'frames' } 'info' "the recording's check did not run (frame_jumps.lua, exit status $fjCode)"
        } else {
            $kv = @{}
            foreach ($m in [regex]::Matches([string]$sum, '(\w+)=(\S+)')) { $kv[$m.Groups[1].Value] = $m.Groups[2].Value }
            $longSteps = @($fj | Where-Object { ([string]$_).StartsWith('#longstep ') } | ForEach-Object { ([string]$_).Substring(10) })
            if ($longSteps.Count -gt 0) {
                Add-Result @{ do = 'frames' } 'warn' ("{0} step(s) within long frames (frame_jumps.txt): {1}" -f $longSteps.Count,
                    (($longSteps | Select-Object -First 3) -join ' | '))
            } else {
                Add-Result @{ do = 'frames' } 'info' ("long frames: {0} stretch(es), no step at them; {1} step(s) elsewhere (frame_jumps.txt)" -f $kv['long'], $kv['away'])
            }
            if ([int]$kv['g_rows'] -gt 0) {
                $script:apAirG = [ordered]@{ lo = [double]$kv['g_lo']; hi = [double]$kv['g_hi']; rows = [int]$kv['g_rows'] }
                Add-Result @{ do = 'frames' } 'info' ("load factor while an A/P flew in the air: {0} .. {1} g ({2} rows)" -f $kv['g_lo'], $kv['g_hi'], $kv['g_rows'])
            }
        }
    }
}
$xtErrors = @(Get-XTLuaErrors)
if ($xtErrors.Count -gt 0) {
    $xtErrors | Out-File -Encoding utf8 (Join-Path $out 'xtlua_errors.txt')
    if ($null -eq $script:xtluaError) { Add-Result @{ do = 'xtlua' } 'fail' ("XTLua error: " + $xtErrors[0]) }
}

} catch {
    # (2026-11-12) an error outside the steps (the sim did not start, the
    # aircraft did not reload): the result files all the same; no "result:"
    # line, as before, so run_all.sh starts X-Plane again and runs it once more
    $fatal = $_.Exception.Message
    Add-Result @{ do = 'run' } 'fail' "the run ended on an error: $fatal"
} finally {
    $back = @(Exit-XPTestSettings)
    Add-SettingNotes $back
    $mem1 = Get-XPMemory
    Add-Result @{ do = 'memory' } 'info' (Format-XPMemory $mem1)
    $summary = Complete-Run
    Add-XPStatus ("end {0} ({1}): pass {2}, fail {3}, warn {4}, {5} s{6}{10}, {7}; {8}; {9}" -f $spec.name, $acfTag, $summary.pass,
        $summary.fail, $summary.warn, [math]::Round($wall.Elapsed.TotalSeconds), $(if ($fatal) { ", ended on an error: $fatal" } else { '' }),
        (Split-Path -Leaf $out), (Format-XPMemory $mem1),
        $(if ($back.Count) { @($back | Where-Object { $_ } | ForEach-Object { $_ -replace '^!', 'WARNING: ' }) -join '; ' } else { 'no setting to put back' }),
        $(if ($null -ne $script:startInfo.weight_kg) { ", {0:N1} t" -f ($script:startInfo.weight_kg / 1000) } else { '' }))
}
if ($fatal) {
    Write-Host "error: $fatal  (the result files: $out)"
    exit 1
}
Write-Host "result: $out  (pass $($summary.pass), fail $($summary.fail), warn $($summary.warn))"
