// Independent restatement of Adam's requirements. Used only to check the real policies are EQUIVALENT to it.

permit (principal, action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"], resource)
when {
  context.gamma_spectral_signature.greaterThanOrEqual(decimal("0.85")) &&
  context.gamma_spectral_signature.lessThanOrEqual(decimal("1.0")) &&
  context.hulk_is_there && context.civilian_privacy_filter
};
permit (principal, action in [Veronica::Action::"read_scanner"], resource);
permit (principal, action in [Veronica::Action::"execute_scanner"], resource)
when {
  context.satellite_power_level > 24 && context.satellite_power_level < 101
};

// Veronica's cage: Hulk in point, 0..19 people, no emergency
permit (principal, action in [Veronica::Action::"launch_containment_cage"], resource)
when {
  context.hulk_in_targeted_point && context.people_in_engagement_circle > -1 && context.people_in_engagement_circle < 20 &&
  context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level > 6 && context.satellite_power_level < 101
};

// Tony: absolute once verified
permit (principal, action in [Veronica::Action::"request_cage_launch", Veronica::Action::"cancel_containment_cage", Veronica::Action::"deploy_hulkbuster", Veronica::Action::"activate_veronica_satellite", Veronica::Action::"enable_auto_replacement", Veronica::Action::"disable_auto_replacement", Veronica::Action::"abort_and_recall_pods"], resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};
permit (principal, action in [Veronica::Action::"fire_jackhammer", Veronica::Action::"release_sleeping_gas"], resource)
when {
  context.Cryptographic_Voice_Watermarking && context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.part_is_empty && context.Module_is_ready
};

// Veronica's spare parts
permit (principal, action in [Veronica::Action::"remove_damaged_part"], resource)
when {
  context.replacement_authorized && !context.damaged_part_is_empty && !context.is_functional &&
  context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level > 6 && context.satellite_power_level < 101
};
permit (principal, action in [Veronica::Action::"launch_spare_part", Veronica::Action::"install_spare_part"], resource)
when {
  context.replacement_authorized && context.damaged_part_is_empty &&
  context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level > 6 && context.satellite_power_level < 101
};

// Emergency = NOT (safe)
permit (principal, action in [Veronica::Action::"terminate_autonomy"], resource)
when {
  !(context.Tony_In_Suit_Active && ["STRESSED", "TACTICAL_FOCUS"].contains(context.Cortical_Neural_Oscillation) &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level > 6 && context.satellite_power_level < 101)
};
