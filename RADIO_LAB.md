# Android Auto+ Radio Lab — experimental IHU 3.2 app

This untested experiment, based on upstream commit `3da3109`, uses category 3
and declines music focus instead of requesting the entertainment output.
Guidance and voice requests try the infotainment output. The original code mixes
both voice streams there. It is not yet known whether the phone sends calls and
guidance with compatible focus requests, or whether the unit grants the output
and preserves the radio, built-in navigation and HUD. Calls are not verified.

The manifest declares audio priority at launch. Two builds of the same app test
priority 2 (navigation) and 3 (telephone):

```
python -m pip install ziglang
python build.py package
RADIO_LAB_AUDIO_PRIORITY=3 python build.py package
```

Each build writes to `build/pkg/` and replaces the previous package there.
These are mutually exclusive variants of the same package. Changing mode requires
installing the other variant; changing it live is not implemented. First check
how Homebrew replaces equal-version packages: do not assume it accepts them.

The experimental package ID `0x000000E9` and part number `99535056AA` are
provisional. Check both against the target unit before installation. They differ
from upstream's but are not guaranteed free. A collision could replace another
app. Original and lab must not run together: system objects are still shared.
Parallel installation has not been tested on a car.

Settings, USB imports and shared logs use `AAProdigyRadioLab`, distinct from
upstream's `AAProdigy`; settings and certificates are not automatically copied.
`guidance_over_radio = 1` is the upstream default and enables the infotainment
request. The shared log is `\HDD3\homebrew\logs\AAProdigyRadioLab\view.log`.

Test parked: first observe the original app, FM/DAB, Volvo navigation and HUD.
For each variant record whether the app stays visible, FM/DAB continues,
guidance is audible, the radio ducks and restores, navigation and HUD remain
active, and an actual call and microphone work. Check `[sound]` and `[mic]`
logs, especially priority, focus requests and output grant. A built package is
not evidence that the unit will accept it or any behavior works.
