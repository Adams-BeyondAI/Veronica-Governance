// Independent restatement of Adam's requirements (written from his description, not generated
// from the policy files). Used only to check that the real policies are EQUIVALENT to it.

// 1. Tracking
permit (principal, action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"], resource)
when {
  context.gamma_spectral_signature.greaterThanOrEqual(decimal("0.85")) &&
  context.gamma_spectral_signature.lessThanOrEqual(decimal("1.0")) &&
  context.hulk_is_there && context.civilian_privacy_filter
};

// Scanners: read always, execute with power >= 25, never write
permit (principal, action == Veronica::Action::"read_scanner", resource);
permit (principal, action == Veronica::Action::"execute_scanner", resource) when { context.satellite_power_level >= 25 };

// Cage
permit (principal, action == Veronica::Action::"launch_containment_cage", resource) when { context.hulk_in_targeted_point };
permit (principal, action == Veronica::Action::"request_cage_launch", resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" && context.hulk_in_targeted_point
};
permit (principal, action in [Veronica::Action::"cancel_containment_cage", Veronica::Action::"deploy_hulkbuster", Veronica::Action::"activate_veronica_satellite", Veronica::Action::"disable_auto_replacement"], resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

// 3. Spare parts, pods
permit (principal, action == Veronica::Action::"enable_auto_replacement", resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" && context.satellite_power_level > 6
};
permit (principal, action == Veronica::Action::"remove_damaged_part", resource)
when {
  context.replacement_authorized && !context.damaged_part_is_empty && !context.is_functional &&
  context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" && context.satellite_power_level > 6
};
permit (principal, action in [Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part"], resource)
when {
  context.replacement_authorized && context.damaged_part_is_empty &&
  context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" && context.satellite_power_level > 6
};
permit (principal, action == Veronica::Action::"abort_and_recall_pods", resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" && context.satellite_power_level < 7
};

// 4. Weapons
permit (principal, action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas"], resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.part_is_empty && context.Module_is_ready && context.people_in_engagement_circle < 30
};
permit (principal, action in [Veronica::Action::"fire_jackhammer_override", Veronica::Action::"release_sleeping_gas_override"], resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active &&
  ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.part_is_empty && context.Module_is_ready && context.override_confirmed
};
