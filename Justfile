# SPDX-License-Identifier: MPL-2.0

import "./just/changelog.just"
import "./just/code_check.just"
import "./just/build.just"
import "./just/version.just"

# List every available command.
default:
    @just --list
