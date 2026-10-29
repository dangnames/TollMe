# Toll Tracker

iOS app that logs the tolls you pay while driving. The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `project.yml`; run `xcodegen generate` after changing it.

## CarPlay

The CarPlay dashboard (`TollTracker/CarPlay/`) is a **Driving Task** app: it shows today's and this week's toll totals in a `CPInformationTemplate`. It needs the `com.apple.developer.carplay-driving-task` entitlement, which is set in `project.yml` and `TollTracker.entitlements`.

Apple has to approve that entitlement before it can be used outside the simulator:

1. Request the Driving Task CarPlay entitlement at <https://developer.apple.com/contact/carplay/>.
2. Once approved, enable it on the `com.tollme.tolltracker` App ID and regenerate the provisioning profiles.

Until then, device, archive, and TestFlight builds fail signing with this entitlement present. Simulator builds work, and the CarPlay simulator (I/O → External Displays → CarPlay) can be used to test the scene.
