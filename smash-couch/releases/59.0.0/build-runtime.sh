#!/bin/bash
set -eu
export DOTNET_ROOT="$PWD/sdk" DOTNET_CLI_HOME="$PWD/devhome" NUGET_PACKAGES="$PWD/packages" PATH="$PWD/sdk:$PATH" DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_GENERATE_ASPNET_CERTIFICATE=false DOTNET_NOLOGO=1 UseSharedCompilation=false
export TMPDIR="$(mktemp -d /private/tmp/couch59.XXXXXX)"
cd public-source
dotnet publish src/Ryujinx/Ryujinx.csproj -c Release -r osx-arm64 --self-contained true --disable-build-servers -maxcpucount:2 -p:RuntimeIdentifiers=osx-arm64 -p:UseSharedCompilation=false -p:NodeReuse=false -p:Version=1.3.3-metal.59-portable -p:DebugType=None -p:DebugSymbols=false "-p:PathMap=$PWD=/_/runtime" -o ../published --verbosity minimal
