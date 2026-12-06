# Offline Mac build for SAOMD_Revive 61115

Extract this dependency ZIP and both original 61115 handoff ZIPs on your Mac. The source and build-inputs ZIPs merge into `SAOMD_Revive-61115`. Keep the dependency bundle in its own folder.

The Mac needs a selected Xcode installation with the iPhoneOS SDK and standard CPython 3.11 through 3.14. Both Apple Silicon and Intel Python are supported. This ZIP supplies the project's build dependencies. Xcode and Python are installed separately.

From the extracted dependency folder, run the following with the actual path to the merged handoff folder.

```bash
bash build-offline.sh "$HOME/Downloads/SAOMD_Revive-61115"
```

If `python3` points to a different version, select your installed interpreter with `SAOMD_PYTHON=/absolute/path/to/python3.11` before `bash`.

The script verifies the bundle and the pinned 61115 inputs, copies the build into a new scratch directory, installs hash-locked wheels from this folder, and compiles with the included Frida Gum archive. It packages the freshly compiled bridge and runs the existing IPA verification. The command prints the unsigned IPA path and the release manifest with its SHA-256. Keep the scratch directory until you have copied the IPA. The Apple host test suite and device installation are separate from this device-only build.

To check the downloaded files without compiling, run `bash build-offline.sh --verify-only`. `PROVENANCE.json` lists the official source URLs and SHA-256 values. `SHA256SUMS` covers the bundle payload and scripts.
