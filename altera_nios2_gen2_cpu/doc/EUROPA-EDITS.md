# The five edits in the Europa Perl libraries

Besides `altera_nios2_unit_hw.tcl` (see [PATCHES.md](PATCHES.md)), five Perl files in
`tools/sopc_builder_bin/` differ from Quartus 18.1. They come from the first step of a port of the
generator to current Perl versions, which is a separate piece of work.

**They do not change what this core generates.** The generator always runs on the bundled Perl 5.8.9
(`tools/linux64/eperlcmd` on Linux, `tools/win64/eperlcmd.exe` on Windows), and on 5.8.9:

| File | Edit | On Perl 5.8.9 |
|---|---|---|
| `europa/e_fsm.pm` | `@{$ref}->[i]` written as `$ref->[i]` (9 places) | the same value |
| `europa/e_lpm_altsyncram.pm`, `europa/e_ptf_slave_arbitration_module.pm` | `foreach my $x qw(...)` written as `foreach my $x (qw(...))` | the same loop |
| `wiz_utils.pm` | `defined(@array)` written as `(@array)` | the same test: is the array non-empty |
| `europa/e_object.pm` | `set()` goes through its fields with `sort keys` instead of `keys` | a different order of setting the fields, but the same output |

The first three are forms that newer Perl versions reject (removed in 5.18 and 5.22). The last one is the only
change in behaviour. It was checked with the whole test matrix of [`../verification/`](../verification/README.md):
in all 236 runs, the files this core generates are identical to the ones Quartus 18.1 generates.

## The edits

```diff
--- tools/sopc_builder_bin/europa/e_fsm.pm
+++ tools/sopc_builder_bin/europa/e_fsm.pm
@@ -349,6 +349,6 @@ sub add_outputs
   {
     my $table_ref = $self->{TABLE};
-    my $stt_ref = @{$table_ref}->[$i];
-    my $curstate = @{$stt_ref}->[1];
+    my $stt_ref = $table_ref->[$i];
+    my $curstate = $stt_ref->[1];
     if (!defined($curstate))
     {
@@ -358,8 +358,8 @@ sub add_outputs
     if ($curstate eq $state)
     {
-      my $existing_output_ref = @{$stt_ref}->[3];
+      my $existing_output_ref = $stt_ref->[3];
       
 
-      my $stt_inputs_ref = @{$stt_ref}->[0];
+      my $stt_inputs_ref = $stt_ref->[0];
       my %stt_inputs = %{$stt_inputs_ref};
 
@@ -774,10 +774,10 @@ sub update
       {
 
-        my $state_name = $self->_create_flipflop_name(@$oa_ref->[0]);
-        my $state = @$oa_ref->[0];
+        my $state_name = $self->_create_flipflop_name($oa_ref->[0]);
+        my $state = $oa_ref->[0];
 
 
-        my %input_hash = %{@$oa_ref->[2]};
-        my $output_value = @$oa_ref->[1];
+        my %input_hash = %{$oa_ref->[2]};
+        my $output_value = $oa_ref->[1];
 
         if (!exists($transition{$state}))
@@ -795,5 +795,5 @@ sub update
       {
 
-        my @list = grep {$state eq @{$_}->[1]} @{$self->{TABLE}};
+        my @list = grep {$state eq $_->[1]} @{$self->{TABLE}};
         my $can_crush = 1;
 
--- tools/sopc_builder_bin/europa/e_lpm_altsyncram.pm
+++ tools/sopc_builder_bin/europa/e_lpm_altsyncram.pm
@@ -195,5 +195,5 @@ sub set_b_clock
       $val =~ s/^(\d)/clock$1/;
 
-      foreach my $parameter qw(
+      foreach my $parameter (qw(
                                rdcontrol_reg_b
                                address_reg_b
@@ -201,5 +201,5 @@ sub set_b_clock
                                wrcontrol_wraddress_reg_b
                                byteena_reg_b
-                               )
+                               ))
       {
          $this->parameter_map({rdcontrol_reg_b => $val});
--- tools/sopc_builder_bin/europa/e_object.pm
+++ tools/sopc_builder_bin/europa/e_object.pm
@@ -576,5 +576,5 @@ sub set
 
   my $function;
-  foreach $function (keys (%$p_hash))
+  foreach $function (sort keys (%$p_hash))
   {
      $this->$function($$p_hash{$function});
--- tools/sopc_builder_bin/europa/e_ptf_slave_arbitration_module.pm
+++ tools/sopc_builder_bin/europa/e_ptf_slave_arbitration_module.pm
@@ -13301,5 +13301,5 @@ sub _heed_wait_assertion
 
    my $waiting = $master->_get_exclusively_named_port_by_type('waitrequest');
-   foreach my $control_signal qw (address
+   foreach my $control_signal (qw (address
                                   chipselect
                                   burstcount
@@ -13308,5 +13308,5 @@ sub _heed_wait_assertion
                                   write
                                   writedata
-                                  )
+                                  ))
    {
       my $port_name = $master->_get_exclusively_named_port_or_its_complement
--- tools/sopc_builder_bin/wiz_utils.pm
+++ tools/sopc_builder_bin/wiz_utils.pm
@@ -578,5 +578,5 @@ sub Parse_Named_Arguments
 	# Some extra protection to make this code pass
 	# Perl -w test:
-	@buncha_extra_words = () if !defined (@buncha_extra_words);
+	@buncha_extra_words = () if !(@buncha_extra_words);
 
 	$required   {$arg_name} = "Yes"        if ($arg_name    =~ s/^\*//   );
```
