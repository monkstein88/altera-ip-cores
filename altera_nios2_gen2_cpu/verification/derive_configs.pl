#!/usr/bin/perl
# Derive extra processor configuration files from the captured ones, without Qsys.
# usage: derive_configs.pl <spec-file> <base-config-dir> <out-dir>
#   e.g. ./derive_configs.pl variants_x.txt configs configs_x
# Each spec line: name|base|override;override;...
#   key=value                                  replace the one line "key => ...," in the base config
#   +master:type:access_type:base:top          add an avalon master (tightly coupled / high performance)
#   @ci:name:type:addr_base:addr_width         add a custom instruction
# The derived configs are only as valid as the generator's own checks: a few make the 18.1
# generator stop with an error, and they are kept because the port must stop the same way.
use strict; use warnings;
my ($spec, $cfgdir, $outdir) = @ARGV;
open(my $sf, '<', $spec) or die "$spec: $!";
while (my $line = <$sf>) {
  chomp $line; next if $line =~ /^\s*(#|$)/;
  my ($name, $base, $ovr) = split(/\|/, $line, 3);
  my $file = "$cfgdir/$base.pl";
  open(my $fh, '<', $file) or die "$file: $!"; local $/; my $t = <$fh>; close $fh;
  for my $o (split(/;/, $ovr)) {
    if ($o =~ /^\+(\w+):(\w+):(\w+):(\w+):(\w+)$/) {
      my $ins = "\t\t\t$1 => {\n\t\t\t\ttype => $2,\n\t\t\t\taccess_type => $3,\n\t\t\t\tpaddr_base => $4,\n\t\t\t\tpaddr_top => $5,\n\t\t\t},\n";
      $t =~ s/(\t\tavalon_masters => \{\n)/$1$ins/ or die "$name: no avalon_masters block\n";
      next;
    }
    if ($o =~ /^\@ci:(\w+):(\w+):(\w+):(\d+)$/) {
      my $ci = "\t\t\t\"$1\" => {\n\t\t\t\ttype => $2,\n\t\t\t\taddr_base => $3,\n\t\t\t\taddr_width => $4,\n\t\t\t},\n";
      if ($t =~ /\t\tcustom_instructions => \{\n/) { $t =~ s/(\t\tcustom_instructions => \{\n)/$1$ci/; }
      else { $t =~ s/\n\};\s*$/\n\tcustom_inst_info => {\n\t\tcustom_instructions => {\n$ci\t\t},\n\t},\n\n};\n/ or die "$name: no end of config\n"; }
      next;
    }
    my ($k, $v) = $o =~ /^(\w+)=(.*)$/ or die "$name: bad override '$o'\n";
    my $n = () = $t =~ /^(\s+)\Q$k\E\s*=>[^\n]*,[ \t]*$/mg;
    die "$name: key $k found $n times\n" unless $n == 1;
    $t =~ s/^(\s+)\Q$k\E\s*=>[^\n]*,[ \t]*$/$1$k => $v,/m;
  }
  open(my $oh, '>', "$outdir/$name.pl") or die; print $oh $t; close $oh;
  print "$name <- $base ($ovr)\n";
}
