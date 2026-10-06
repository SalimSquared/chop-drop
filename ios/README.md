# Current iOS fork

Apply `ios/game/` over the pinned recovered baseline. The original release source, all 32 same-version compiler proofs, and all 278 original runtime resources remain preserved separately. This fork intentionally changes five baseline scripts for iOS adapters and visual polish, adds two shipping adapters, and keeps a separate non-shipping QA capture script. The 35 expected compiler outputs cover 34 shipping scripts and that QA fixture.

Power art, food sizes, balance/economy data, live tray bounds, and resource payloads are unchanged. UI work places legible power labels in backed pills, removes QA bootstrap copy, expands the collection card into available safe space, and adds a swipe cue. Built-in iOS motion/haptic adapters require physical-device QA.

The manual iOS visual-review workflow produces real full-device simulator screenshots with controlled fixture actions. Its guide pose is held for capture. Its lifecycle callbacks are simulated, so it does not establish physical-device background/resume behavior. `chop-drop-ios-shipping.pck` excludes the capture helper and autoload. TestFlight distribution signing is a separate approved step.
