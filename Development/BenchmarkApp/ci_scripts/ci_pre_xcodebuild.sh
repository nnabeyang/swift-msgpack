#!/bin/bash

# --- Stop script if any error occurs ---
set -e

# Xcode Cloud refuses a package's macros and plugins until they are trusted, and the benchmarks build
# swift-serialization's SerializationMacros (through Development/BenchmarkFixtures). Its machines are thrown away
# after each build, so skip the validation in Xcode's defaults. The plugin key's spelling is Xcode's own.
defaults write com.apple.dt.Xcode IDESkipPackagePluginFingerprintValidatation -bool YES
defaults write com.apple.dt.Xcode IDESkipMacroFingerprintValidation -bool YES
