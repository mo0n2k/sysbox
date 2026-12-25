# Private API code goes here, and nowhere else

Clock speeds, GPU usage, temperatures and the batteries of accessories need undocumented parts of macOS that any
update can change.

Rules:

- Keep every private symbol inside this folder, behind a plain Swift type.
- Return `nil` when a value can't be read or looks wrong. Never guess.
- Credit the source and its license in a comment and in the README.
