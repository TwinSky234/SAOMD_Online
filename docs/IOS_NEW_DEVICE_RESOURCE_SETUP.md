# Existing thin client on a new iPad/iPhone

Install the current private startup3 thin IPA through iloader. The old `org.saomd.revival.hookprobe` diagnostic is a separate application; its bundled resources do not populate the thin app container.

For the current release, provision the pinned static cache once over USB using `tools/upload_ios_static_assets.py`. Select the exact observed device serial, ProductType, installed startup3 bundle ID (including its signing-team suffix), and installed build. The copier checks all four before opening its resource destination. It never falls back to a different attached device.

The pinned pack contains 41,905 files / 3,329,810,499 bytes. Require that amount plus 256 MiB free before creating resource directories. A successful completion records a read-back receipt; sources are hash-checked, selected transferred files are read back, and the app verifies content hashes on use. Copying never opens or writes account, formation, credential or database files. Keep the app installed for future thin updates to retain its cache.

This USB setup is the current operational path. It is not proof of a standalone fresh-device resource installer or full server-driven selective downloads. Never instruct a new player to install an old diagnostic and assume later thin updates inherit its files.
