# nios_sys_cpu_cpu Processor Configuration File
return {
	avalon_master_info => {
		avalon_masters => {
			instruction_master => {
				type => instruction,
				access_type => normal,
				paddr_base => 0x00010000,
				paddr_top => 0x0003ffff,
			},
			flash_instruction_master => {
				type => instruction,
				access_type => flash,
				paddr_base => 0,
				paddr_top => 0,
			},
			data_master => {
				type => data,
				access_type => normal,
				paddr_base => 0x00010000,
				paddr_top => 0x0003ffff,
			},
		},
	},


	misc_info => {
		big_endian => 0,
		export_pcb => 0,
		export_pcbdebuginfo => 0,
		shift_rot_impl => fast_le_shift,
		bmx_present => 0,
		cdx_present => 0,
		mpx_present => 0,
		num_shadow_reg_sets => 0,
		export_large_RAMs => 0,
		export_vectors => 0,
		use_designware => 0,
		core_type => fast,
		cpu_arch_rev => 1,
		CPU_Implementation =>fast ,
		cpuid_value => 0,
		dont_overwrite_cpuid => 1,
		cpu_reset => 0,
		register_file_ram_type => AUTO,
		register_file_por => 0,
	},

	ecc_info => {
		ecc_present => 0,
		rf_ecc_present   => 1,
		ic_ecc_present   => 1,
		dc_ecc_present   => 1,
		itcm_ecc_present => 0,
		dtcm_ecc_present => 0,
		mmu_ecc_present  => 0,
	},

	mpu_info => {
		mpu_present => 0,
		mpu_num_inst_regions => 8,
		mpu_num_data_regions => 8,
		mpu_min_inst_region_size_log2 => 12,
		mpu_min_data_region_size_log2 => 12,
		mpu_use_limit => 0,
	},

	mmu_info => {
		mmu_present => 0,
		process_id_num_bits => 0,
		tlb_ptr_sz => 7,
		tlb_num_ways => 16,
		udtlb_num_entries => 6,
		uitlb_num_entries => 4,
		mmu_ram_type => AUTO,
	},

	interrupt_info => {
		eic_present => 0,
		internal_irq_mask => 1,
	},

	vector_info => {
		reset_addr => 0x00010000,
		general_exception_addr => 0x00010020,
		fast_tlb_miss_exception_addr => 0x00000000,
		break_addr => 0x00020820,
	},

	project_info => {
		clock_frequency        => 50000000,
		device_family          => CYCLONEV,
		hw_tcl_core            => 1,
		is_hardcopy_compatible => 0,
		asic_enabled           => 0,
		asic_third_party_synthesis           => 0,
		translate_off          =>  "synthesis translate_off" ,
		translate_on           =>  "synthesis translate_on"  ,
		asic_add_scan_mode_input   => 0,
	},

	debug_info => {
		include_oci => 1,
		oci_num_xbrk => 0,
		oci_num_dbrk => 0,
		oci_dbrk_trace => 0,
		oci_data_trace => 0,
		oci_onchip_trace => 0,
		oci_offchip_trace => 0,
		oci_dbrk_pairs => 0,
		include_third_party_debug_port => 0,
		oci_trace_addr_width => 7,
		oci_export_jtag_signals => 0,
		oci_mem_ram_type => AUTO,
		oci_mem_ram_init => 0,
		avalon_debug_port_present => 0,
		oci_sync_depth => 2,
		oci_num_pm => 0,
		oci_pm_width => 32,
		oci_debugreq_signals => 0,
		oci_trigger_arming => 1,
		oci_virtual_jtag_instance_id => 0,
		oci_jtag_instance_id => 0,
		oci_assign_jtag_instance_id => 0,
		oci_version => 1,
		oci_fast_reg_rd => 0,
	},

	icache_info => {
		cache_has_icache => 1,
		cache_icache_size => 4096,
		cache_icache_line_size => 32,
		cache_icache_burst_type => none,
		cache_icache_bursts => 0,
		cache_icache_tag_ram_block_type => AUTO,
		cache_icache_ram_block_type => AUTO,
	},

	fa_info => {
		fa_present => 0,
		fa_cache_line => 0,
		fa_cache_line_size => 0,
	},

	dcache_info => {
		cache_has_dcache => 1,
		cache_dcache_size => 2048,
		cache_dcache_line_size => 32,
		cache_dcache_bursts => 0,
		cache_dcache_tag_ram_block_type => AUTO,
		cache_dcache_ram_block_type => AUTO,
		cache_dcache_victim_buf_impl => ram,
		ioregion_dcache => 0,
		ioregion_base_dcache => 0,
		ioregion_size_dcache => 0,
	},

	device_info => {
		address_stall_present => 1,
		mrams_present => 0,
	},

	multiply_info => {
		hardware_multiply_present => 1,
		hardware_multiply_omits_msw => 1,
		hardware_multiply_impl => mul_fast32,
	},

	divide_info => {
		hardware_divide_present => 0,
		hardware_divide_impl => no_div,
	},

	exception_info => {
		illegal_mem_exc => 0,
		extra_exc_info => 1,
	},

	brpred_info => {
		branch_prediction_type => Dynamic,
		bht_ptr_sz => 8,
		bht_index_pc_only => 0,
		bht_ram_type => AUTO,
	},

	test_info => {
		disableocitrace => 0,
		activate_monitors => 1,
		activate_trace_gui => 0,
		activate_test_end_checker_gui => 0,
		activate_ecc_sim_test_ports => 0,
		always_encrypt => 1,
		bit_31_bypass_dcache => 1,
		clear_x_bits_ld_non_bypass => 1,
		debug_simgen => 0,
		hbreak_test => 0,
		hdl_sim_caches_cleared => 1,
		performance_counters_present => 0,
		performance_counters_width => 0,
		allow_break_inst => 0,
		trace_file_name => "",
	},

	custom_inst_info => {
		custom_instructions => {
			"my_ext_ci" => {
				type => multi,
				addr_base => 0x00000004,
				addr_width => 2,
			},
			"my_multi_ci" => {
				type => multi,
				addr_base => 0x00000001,
				addr_width => 0,
			},
			"my_combo_ci" => {
				type => combo,
				addr_base => 0x00000000,
				addr_width => 0,
			},
		},
	},

};
