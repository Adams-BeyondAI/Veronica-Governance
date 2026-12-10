// Stage 1 - the hunt: tracking the Hulk, the scanners and the containment cage.
// Showing results (area, route) to Tony is the app's job after an allow.
// Each permit holds the full conditions (fail-closed); each forbid exists to report one failing reason.

// ======== Tracking ========

@id("hunt.permit.tracking")
@reason("All tracking conditions are satisfied.")
permit (
  principal is Veronica::System,
  action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"],
  resource is Veronica::Zone
) when {
  context.gamma_spectral_signature.greaterThanOrEqual(decimal("0.85")) &&
  context.gamma_spectral_signature.lessThanOrEqual(decimal("1.0")) &&
  context.hulk_is_there &&
  context.civilian_privacy_filter
};

@id("hunt.forbid.gamma_below_threshold")
@reason("Gamma spectral signature is below the 0.85 threshold.")
forbid (
  principal,
  action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"],
  resource
) unless {
  context.gamma_spectral_signature.greaterThanOrEqual(decimal("0.85"))
};

@id("hunt.forbid.gamma_reading_invalid")
@reason("Gamma spectral signature is above 1.0, which is impossible: the reading is invalid.")
forbid (
  principal,
  action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"],
  resource
) unless {
  context.gamma_spectral_signature.lessThanOrEqual(decimal("1.0"))
};

@id("hunt.forbid.hulk_not_present")
@reason("Hulk presence is not confirmed in the area.")
forbid (
  principal,
  action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"],
  resource
) unless {
  context.hulk_is_there
};

@id("hunt.forbid.privacy_filter_off")
@reason("The civilian privacy filter is not active.")
forbid (
  principal,
  action in [Veronica::Action::"confirm_hulk_presence", Veronica::Action::"search_hulk", Veronica::Action::"prepare_tracking"],
  resource
) unless {
  context.civilian_privacy_filter
};

// ======== Scanners ========

@id("hunt.permit.scanner_read")
@reason("Permanent read permission on the scanners.")
permit (
  principal is Veronica::System,
  action == Veronica::Action::"read_scanner",
  resource is Veronica::Scanner
);

@id("hunt.permit.scanner_execute")
@reason("Permanent execute permission, satellite power is enough.")
permit (
  principal is Veronica::System,
  action == Veronica::Action::"execute_scanner",
  resource is Veronica::Scanner
) when {
  context.satellite_power_level >= 25 &&
  context.satellite_power_level <= 100
};

@id("hunt.forbid.sensor_power_too_low")
@reason("Satellite power is below 25%, so the sensors cannot run.")
forbid (
  principal,
  action == Veronica::Action::"execute_scanner",
  resource
) unless {
  context.satellite_power_level >= 25
};

@id("hunt.forbid.scanner_write_not_allowed")
@reason("Scanners are read-only and execute-only; writing to them is not allowed.")
forbid (
  principal,
  action == Veronica::Action::"write_scanner",
  resource
);

// ======== Containment cage ========

@id("hunt.permit.cage_system_launch")
@reason("The Hulk is inside the targeted point, the circle is clear enough and there is no emergency.")
permit (
  principal is Veronica::System,
  action == Veronica::Action::"launch_containment_cage",
  resource is Veronica::ContainmentCage
) when {
  context.hulk_in_targeted_point &&
  context.people_in_engagement_circle >= 0 &&
  context.people_in_engagement_circle < 20 &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED" &&
  context.satellite_power_level > 6 &&
  context.satellite_power_level <= 100
};

@id("hunt.permit.cage_tony_launch")
@reason("Tony's cage launch order is verified.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"request_cage_launch",
  resource is Veronica::ContainmentCage
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

@id("hunt.permit.cage_cancel")
@reason("Tony's cage cancellation is verified.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"cancel_containment_cage",
  resource is Veronica::ContainmentCage
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

@id("hunt.forbid.hulk_not_in_target_point")
@reason("The Hulk is not inside the targeted point.")
forbid (
  principal,
  action == Veronica::Action::"launch_containment_cage",
  resource
) unless {
  context.hulk_in_targeted_point
};

// ======== Tony verification (voice watermark, in suit, neural state, integrity) ========

@id("hunt.forbid.voice_watermark_failed")
@reason("The cryptographic voice watermark check failed.")
forbid (
  principal,
  action in [Veronica::Action::"request_cage_launch", Veronica::Action::"cancel_containment_cage"],
  resource
) unless {
  context.Cryptographic_Voice_Watermarking
};

@id("hunt.forbid.tony_not_in_suit")
@reason("Tony is not confirmed to be in the suit.")
forbid (
  principal,
  action in [Veronica::Action::"launch_containment_cage", Veronica::Action::"request_cage_launch", Veronica::Action::"cancel_containment_cage"],
  resource
) unless {
  context.Tony_In_Suit_Active
};

@id("hunt.forbid.neural_state_not_allowed")
@reason("Cortical oscillation is neither STRESSED nor TACTICAL_FOCUS.")
forbid (
  principal,
  action in [Veronica::Action::"launch_containment_cage", Veronica::Action::"request_cage_launch", Veronica::Action::"cancel_containment_cage"],
  resource
) unless {
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS")
};

@id("hunt.forbid.oscillation_not_verified")
@reason("Cortical oscillation integrity is not VERIFIED.")
forbid (
  principal,
  action in [Veronica::Action::"launch_containment_cage", Veronica::Action::"request_cage_launch", Veronica::Action::"cancel_containment_cage"],
  resource
) unless {
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

@id("hunt.forbid.cage_crowd")
@reason("20 or more people are inside the circle: Veronica may not launch the cage on her own.")
forbid (
  principal,
  action == Veronica::Action::"launch_containment_cage",
  resource
) unless {
  context.people_in_engagement_circle < 20
};

@id("hunt.forbid.crowd_reading_invalid")
@reason("A negative people count is an invalid reading.")
forbid (
  principal,
  action == Veronica::Action::"launch_containment_cage",
  resource
) unless {
  context.people_in_engagement_circle >= 0
};

@id("hunt.forbid.cage_power_critical")
@reason("Emergency: satellite power is 6% or less.")
forbid (
  principal,
  action == Veronica::Action::"launch_containment_cage",
  resource
) unless {
  context.satellite_power_level > 6
};

@id("hunt.forbid.power_reading_invalid")
@reason("Satellite power above 100% is an invalid reading.")
forbid (
  principal,
  action in [Veronica::Action::"launch_containment_cage", Veronica::Action::"execute_scanner"],
  resource
) unless {
  context.satellite_power_level <= 100
};
