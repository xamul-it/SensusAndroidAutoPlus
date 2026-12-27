# Android Auto+ Radio Lab

Experimental IHU 3.2 build based on upstream commit `3da3109`. It tests whether
category 3 allows the app to remain visible alongside FM/DAB. The upstream
`guidance_over_radio` setting already defaults to 1; it can be set to 0 or 1
using `AAProdigyRadioLab/settings.txt` on USB. Audio focus handling is otherwise
unchanged: a music focus request can still take the radio's entertainment output.

The package ID `0x000000E9` and part number `99535056AA` are provisional.
Check for collisions with all packages on the target unit before installation;
do not install if either is already used. No on-car tests have been performed.
Only run one Android Auto+ variant at a time: process names and some system
resources are shared. This is not a guarantee of safe parallel installation.

Settings and logs use `AAProdigyRadioLab`, distinct from the original's
`AAProdigy`. Settings and certificates are not automatically copied. The log is
at `\\HDD3\\homebrew\\logs\\AAProdigyRadioLab\\view.log`.

Test parked: first record the original's behavior, then test this build with
FM and DAB, navigation prompts, music, calls and microphone. Compare the log's
focus requests and second-output grant/release messages. Test guidance with
the setting both enabled and disabled. A successful build alone does not prove
that the unit will accept the package or that the audio routing works.
