# Counterpoint Mac releases

When delivering a new app version on the owner's Mac, run the relevant tests
and then `./release.sh`. This builds, installs into the user's Applications
folder, opens the app in the background and checks the installed copy.
Use the command line for installation and launch. Do not use Computer Use
or interrupt an active DJ session.

If the build succeeded but permissions blocked installation, use the local
client's approval flow for `./install.sh` when available. Run
`./install.sh --check` after installation. Report any remaining blocker.
Keep local music, separated stems, crate data and built apps out of Git.
