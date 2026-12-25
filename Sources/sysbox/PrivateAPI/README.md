# Private API code goes here, and nowhere else

Nothing in sysbox uses private or undocumented frameworks yet. Clock speeds,
temperatures and power (phases 2 and 3) will need them.

Rules:

- Keep every private symbol inside this folder, behind a plain Swift type.
- Return `nil` when a value can't be read or looks wrong. Never guess.
- Credit the source and its license in a comment and in the README.
