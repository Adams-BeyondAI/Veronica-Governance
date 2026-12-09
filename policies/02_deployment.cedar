// Stage 2 - deployment: Tony orders the Hulkbuster and the satellite. Veronica_Core_OS has no independent authority here.
// Each permit holds the full conditions (fail-closed); each forbid exists to report one failing reason.

// ======== Tony's orders ========

@id("deploy.permit.deploy_hulkbuster")
@reason("Tony's deploy order is verified.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"deploy_hulkbuster",
  resource is Veronica::Hulkbuster
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

@id("deploy.permit.activate_satellite")
@reason("Tony's satellite activation order is verified.")
permit (
  principal is Veronica::Human,
  action == Veronica::Action::"activate_veronica_satellite",
  resource is Veronica::Satellite
) when {
  context.Cryptographic_Voice_Watermarking &&
  context.Tony_In_Suit_Active &&
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS") &&
  context.cortical_oscillation.integrity_status == "VERIFIED"
};

// ======== Tony verification (voice watermark, in suit, neural state, integrity) ========

@id("deploy.forbid.voice_watermark_failed")
@reason("The cryptographic voice watermark check failed.")
forbid (
  principal,
  action in [Veronica::Action::"deploy_hulkbuster", Veronica::Action::"activate_veronica_satellite"],
  resource
) unless {
  context.Cryptographic_Voice_Watermarking
};

@id("deploy.forbid.tony_not_in_suit")
@reason("Tony is not confirmed to be in the suit.")
forbid (
  principal,
  action in [Veronica::Action::"deploy_hulkbuster", Veronica::Action::"activate_veronica_satellite"],
  resource
) unless {
  context.Tony_In_Suit_Active
};

@id("deploy.forbid.neural_state_not_allowed")
@reason("Cortical oscillation is neither STRESSED nor TACTICAL_FOCUS.")
forbid (
  principal,
  action in [Veronica::Action::"deploy_hulkbuster", Veronica::Action::"activate_veronica_satellite"],
  resource
) unless {
  (context.Cortical_Neural_Oscillation == "STRESSED" || context.Cortical_Neural_Oscillation == "TACTICAL_FOCUS")
};

@id("deploy.forbid.oscillation_not_verified")
@reason("Cortical oscillation integrity is not VERIFIED.")
forbid (
  principal,
  action in [Veronica::Action::"deploy_hulkbuster", Veronica::Action::"activate_veronica_satellite"],
  resource
) unless {
  context.cortical_oscillation.integrity_status == "VERIFIED"
};
