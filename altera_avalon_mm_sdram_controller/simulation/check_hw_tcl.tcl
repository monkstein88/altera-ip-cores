# =============================================================================
# check_hw_tcl.tcl - hold what the Platform Designer component DECLARES against
#                    what the testbench MEASURED.
#
#   tclsh simulation/check_hw_tcl.tcl <measurements>
#
# <measurements> is a text file with one line per simulated configuration:
#
#   <FIFO_DEPTH> <CAS_LAT> <RD_EXTRA_LAT> <peak pending reads>
#
# simulation/verilator/run_sim.sh writes it from the "pending reads: peak" line
# each testbench run prints, and then calls this. Exit 0 if the component
# declares exactly what was measured in every configuration, 1 if it does not,
# or if there was nothing to compare.
#
# -----------------------------------------------------------------------------
# WHY
# -----------------------------------------------------------------------------
# maximumPendingReadTransactions is a promise the SLAVE makes. Avalon requires
# it to raise waitrequest before the number of reads it has accepted and not
# yet answered can pass that figure, and Platform Designer sizes the slave
# agent's response FIFO from it. The figure lives in the _hw.tcl, as a formula
# over FIFO_DEPTH, CAS_LAT and RD_EXTRA_LAT; the behaviour lives in the RTL.
# Nothing connected the two. The simulation never read the Tcl, the Tcl was
# never run outside Platform Designer, and so the component advertised
# FIFO_DEPTH + CAS_LAT + 1 for a core that holds FIFO_DEPTH + CAS_LAT +
# RD_EXTRA_LAT + 2: one short at the defaults, four short at RD_EXTRA_LAT = 3.
#
# The interconnect Quartus 18.1 generates absorbs it - its slave agent builds
# the response FIFO one slot deeper than declared and holds off further
# commands when that fills - so the cost was a stall and never a lost read. A
# declaration that only survives on somebody else's margin is still wrong.
#
# So this runs the real elaboration callback, with the Platform Designer
# commands replaced by stubs that record what it sets, once per configuration
# the testbench measured, and compares the two numbers. It does not restate the
# formula: a check that computed the expected value the same way the _hw.tcl
# does would agree with it however wrong they both were.
#
# Equality, not "at least". Declaring too little breaks the promise. Declaring
# too much makes the interconnect build response storage for reads that can
# never be pending, on every system that uses the core.
#
# This is NOT a substitute for generating a system in Platform Designer. It
# proves the callback sets the number the hardware needs; it cannot prove a
# given Quartus release still spells the property the same way.
# =============================================================================

set here  [file dirname [file normalize [info script]]]
set root  [file dirname $here]
set hwtcl [file join $root altera_avalon_mm_sdram_controller_hw.tcl]

if {$argc != 1} {
    puts stderr "usage: tclsh check_hw_tcl.tcl <measurements>"
    exit 1
}
set meas_file [lindex $argv 0]

set ::fail 0
proc ok  {what} { puts [format "  PASS  %s" $what] }
proc bad {what} { puts [format "  FAIL  %s" $what] ; set ::fail 1 }

# -----------------------------------------------------------------------------
# Stubbed Platform Designer API - only what this _hw.tcl calls. A command it
# starts calling later fails here as "invalid command name", which is the right
# outcome: the stub set is then out of date and somebody should look.
# -----------------------------------------------------------------------------
proc package              {args} {}
proc set_module_property  {args} {}
proc add_fileset          {args} {}
proc set_fileset_property {args} {}
proc add_fileset_file     {args} {}
proc add_interface_port   {args} {}
proc send_message         {args} {}
proc set_parameter_property {args} {}

array set ::params {}
proc add_parameter {name type default args} { set ::params($name) $default }
proc get_parameter_value {name} {
    if {![info exists ::params($name)]} {
        error "the _hw.tcl read parameter '$name', which it never declared"
    }
    return $::params($name)
}
proc set_parameter_value {name value} {
    if {![info exists ::params($name)]} {
        error "the _hw.tcl set parameter '$name', which it never declared"
    }
    set ::params($name) $value
}

array set ::ifaces {}
array set ::iprop  {}
proc add_interface {name args} { set ::ifaces($name) 1 }
proc set_interface_property {name prop args} {
    if {![info exists ::ifaces($name)]} {
        error "property '$prop' set on interface '$name', which was never added"
    }
    set ::iprop($name,$prop) [lindex $args 0]
}

# -----------------------------------------------------------------------------
puts ""
puts "=== altera_avalon_mm_sdram_controller_hw.tcl against the testbench ==="
puts ""

if {[catch {source $hwtcl} err]} {
    bad "the file executes: $err"
    exit 1
}

if {[catch {set fh [open $meas_file r]} err]} {
    bad "the measurements can be read: $err"
    exit 1
}
set lines [split [read $fh] "\n"]
close $fh

set n 0
foreach line $lines {
    set line [string trim $line]
    if {$line eq "" || [string index $line 0] eq "#"} continue
    if {[llength $line] != 4} {
        bad "malformed measurement line: '$line'"
        continue
    }
    lassign $line fifo cas rdx peak
    incr n

    set ::params(FIFO_DEPTH)   $fifo
    set ::params(CAS_LAT)      $cas
    set ::params(RD_EXTRA_LAT) $rdx
    array unset ::iprop s1,maximumPendingReadTransactions

    set what "FIFO_DEPTH=$fifo CAS_LAT=$cas RD_EXTRA_LAT=$rdx"
    if {[catch {elaborate} err]} {
        bad "$what: the elaboration callback failed: $err"
        continue
    }
    if {![info exists ::iprop(s1,maximumPendingReadTransactions)]} {
        bad "$what: the elaboration callback did not set maximumPendingReadTransactions on s1"
        continue
    }
    set declared $::iprop(s1,maximumPendingReadTransactions)

    if {$declared == $peak} {
        ok "$what: declares $declared, measured $peak"
    } elseif {$declared < $peak} {
        bad "$what: declares $declared pending reads but the controller was measured holding $peak"
    } else {
        bad "$what: declares $declared pending reads but the controller never holds more than $peak"
    }
}

if {$n == 0} {
    bad "no measurements in $meas_file - nothing was compared"
}

puts ""
if {$::fail} { puts "*** FAIL ***" ; puts "" ; exit 1 }
puts "_hw.tcl declares the pending reads measured in $n configurations"
puts ""
exit 0
