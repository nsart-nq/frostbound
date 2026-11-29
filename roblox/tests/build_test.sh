#!/bin/bash
# Build a test copy of Island.luau whose require points at the local Noise copy,
# with Roblox datatypes provided by shim.luau.
cd "$(dirname "$0")"
S=../src/ReplicatedStorage/Shared
cp $S/Noise.luau _noise_build.luau
{ echo 'local Vector2 = require("./shim").Vector2; local Vector3 = require("./shim").Vector3'; sed -e 's#require(script.Parent.Noise)#require("./_noise_build")#' -e 's#^--!strict##' $S/Island.luau; } > _island_build.luau
/opt/luau/luau test_island.luau
