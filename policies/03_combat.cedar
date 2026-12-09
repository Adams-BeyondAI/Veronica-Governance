// Stage 3 - combat: spare parts, pod recall and weapons.
// replacement_authorized is on while Tony's one-time enable_auto_replacement order is active (kept by replacement_gate.py).
// Each permit holds the full conditions (fail-closed); each forbid exists to report one failing reason.

// ======== Spare parts and pods ========

@id("combat.permit.auto_replacement_enable")
@reason("Tony's one-time order to start automatic part replacement is verified.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"enable_auto_replacement",
  resource is Veronica::SparePartStore
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level >= 7
};

@id("combat.permit.auto_replacement_disable")
@reason("Tony's order to stop automatic part replacement is verified.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"disable_auto_replacement",
  resource is Veronica::SparePartStore
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

@id("combat.permit.part_remove")
@reason("Removing a fully failed part for an authorized replacement.")
permit (
  principal is Veronica::System,
  action == Veronica::Action::"remove_damaged_part",
  resource is Veronica::SparePart
) when {
  context.replacement_authorized &&
  !context.damaged_part_is_empty &&
  !context.is_functional &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level >= 7
};

@id("combat.permit.part_install")
@reason("Launching and installing the spare part for an authorized replacement.")
permit (
  principal is Veronica::System,
  action in [Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part"],
  resource is Veronica::SparePart
) when {
  context.replacement_authorized &&
  context.damaged_part_is_empty &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level >= 7
};

@id("combat.permit.pods_recall")
@reason("Tony confirmed the pod recall and power is critical.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"abort_and_recall_pods",
  resource is Veronica::PodFleet
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level <= 6
};

@id("combat.forbid.power_below_7")
@reason("Satellite power is below 7%, so part commands are blocked.")
forbid (
  principal,
  action in [Veronica::Action::"enable_auto_replacement", Veronica::Action::"remove_damaged_part", Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part"],
  resource
) unless {
  context.satellite_power_level >= 7
};

@id("combat.forbid.replacement_not_authorized")
@reason("Tony has not turned on automatic part replacement.")
forbid (
  principal,
  action in [Veronica::Action::"remove_damaged_part", Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part"],
  resource
) unless {
  context.replacement_authorized
};

@id("combat.forbid.nothing_to_remove")
@reason("The damaged part is already removed; nothing to remove.")
forbid (
  principal,
  action == Veronica::Action::"remove_damaged_part",
  resource
) unless {
  !context.damaged_part_is_empty
};

@id("combat.forbid.part_still_functional")
@reason("The part still works, even partly; it is replaced only after it has fully failed.")
forbid (
  principal,
  action == Veronica::Action::"remove_damaged_part",
  resource
) unless {
  !context.is_functional
};

@id("combat.forbid.damaged_part_still_installed")
@reason("The damaged part is still installed; it must be removed first.")
forbid (
  principal,
  action in [Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part"],
  resource
) unless {
  context.damaged_part_is_empty
};

@id("combat.forbid.power_above_6_no_recall")
@reason("Satellite power is above 6%, so pod recall is not allowed.")
forbid (
  principal,
  action == Veronica::Action::"abort_and_recall_pods",
  resource
) unless {
  context.satellite_power_level <= 6
};

// ======== Weapons ========

@id("combat.permit.weapon_normal")
@reason("Tony's weapon order is verified and the target area is clear enough.")
permit (
  principal is Veronica::Human,
  action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas"],
  resource is Veronica::Weapon
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.part_is_empty &&
  context.Module_is_ready &&
  context.people_in_engagement_circle < 30
};

@id("combat.permit.weapon_override")
@reason("Tony confirmed the override after the injury warning.")
permit (
  principal is Veronica::Human,
  action in [Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource is Veronica::Weapon
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.part_is_empty &&
  context.Module_is_ready &&
  context.override_confirmed
};

@id("combat.forbid.weapon_slot_not_empty")
@reason("The weapon slot is not empty.")
forbid (
  principal,
  action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas", Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  context.part_is_empty
};

@id("combat.forbid.module_not_ready")
@reason("The weapon module is not ready.")
forbid (
  principal,
  action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas", Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  context.Module_is_ready
};

@id("combat.forbid.crowd_density_high")
@reason("30 or more people are inside the engagement circle: risk of injury.")
forbid (
  principal,
  action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas"],
  resource
) unless {
  context.people_in_engagement_circle < 30
};

@id("combat.forbid.override_not_confirmed")
@reason("Tony has not confirmed the override after the injury warning.")
forbid (
  principal,
  action in [Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  context.override_confirmed
};

// ======== Tony verification (voice watermark, in suit, neural state, integrity) ========

@id("combat.forbid.voice_watermark_failed")
@reason("The cryptographic voice watermark check failed.")
forbid (
  principal,
  action in [Veronica::Action::"enable_auto_replacement", Veronica::Action::"disable_auto_replacement", Veronica::Action::"abort_and_recall_pods", Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas", Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  context.Cryptographic_Voice_Watermarking
};

@id("combat.forbid.tony_not_in_suit")
@reason("Tony is not confirmed to be in the suit.")
forbid (
  principal,
  action in [Veronica::Action::"enable_auto_replacement", Veronica::Action::"disable_auto_replacement", Veronica::Action::"remove_damaged_part", Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part", Veronica::Action::"abort_and_recall_pods", Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas", Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  context.Tony_In_Suit_Active
};

@id("combat.forbid.neural_state_not_allowed")
@reason("Cortical oscillation is neither STRESSED nor TACTICAL_FOCUS.")
forbid (
  principal,
  action in [Veronica::Action::"enable_auto_replacement", Veronica::Action::"disable_auto_replacement", Veronica::Action::"remove_damaged_part", Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part", Veronica::Action::"abort_and_recall_pods", Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas", Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS")
};

@id("combat.forbid.oscillation_not_verified")
@reason("Cortical oscillation integrity is not VERIFIED.")
forbid (
  principal,
  action in [Veronica::Action::"enable_auto_replacement", Veronica::Action::"disable_auto_replacement", Veronica::Action::"remove_damaged_part", Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part", Veronica::Action::"abort_and_recall_pods", Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas", Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"],
  resource
) unless {
  context.cortical_oscillation.integrity_status == "VERIFIED"
};
