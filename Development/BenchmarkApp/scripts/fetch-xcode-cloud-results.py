#!/usr/bin/env python3
"""Prints a build of Xcode Cloud, its actions and their artifacts, and downloads the result bundle of its tests.

    Development/BenchmarkApp/scripts/fetch-xcode-cloud-results.py <build ID> [--download <directory>]

The API key comes from the environment: ASC_ISSUER_ID, ASC_KEY_ID and ASC_PRIVATE_KEY, the contents of the .p8
file. The ID of a build is in the reply of /xcode-cloud, and in the link of the check of Xcode Cloud on a pull
request (.../builds/<ID>/action/...).

With --download, the script saves the result bundle that combines the tests of every destination, the artifact
named "XCResult for SwiftMsgpackBenchmarks test on N destinations", as a zip in the directory. The bundle has the
measurements of the benchmarks, which `xcrun xcresulttool get test-results metrics` reads.

The script exits with 2 if the build hasn't finished, and with 1 on an error.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import urllib.request

from app_store_connect import APIError, Client, client_from_environment

# The name of the artifact of the result bundle that combines the tests of every destination.
COMBINED_RESULT_BUNDLE = "XCResult for SwiftMsgpackBenchmarks test on "


class NotFinished(Exception):
    pass


def is_finished(resource: dict) -> bool:
    """Whether a build or an action of a build has finished, whatever its outcome."""
    return resource["attributes"].get("executionProgress") == "COMPLETE"


def describe(resource: dict) -> str:
    attributes = resource["attributes"]
    status = attributes.get("completionStatus") or attributes.get("executionProgress")
    return f"{attributes.get('name')} ({attributes.get('actionType')}): {status}"


def select_result_bundle(artifacts: list[dict]) -> dict:
    """The artifact of the combined result bundle. Raises APIError unless there is exactly one."""
    matches = [artifact for artifact in artifacts
               if COMBINED_RESULT_BUNDLE in (artifact["attributes"].get("fileName") or "")]
    if len(matches) != 1:
        names = ", ".join(artifact["attributes"].get("fileName") or "?" for artifact in artifacts) or "none"
        raise APIError(f"Found {len(matches)} artifacts named \"{COMBINED_RESULT_BUNDLE}N destinations\", not one. "
                       f"There are: {names}.")
    return matches[0]


def download(artifact: dict, directory: str) -> str:
    """Saves an artifact in a directory and returns its path. The URL of an artifact is signed, so the request has
    no token."""
    attributes = artifact["attributes"]
    os.makedirs(directory, exist_ok=True)
    path = os.path.join(directory, os.path.basename(attributes["fileName"]))
    with urllib.request.urlopen(attributes["downloadUrl"]) as response, open(path, "wb") as file:
        shutil.copyfileobj(response, file)
    return path


def fetch(client: Client, build_id: str, directory: str | None) -> None:
    build_run = client.request("GET", f"/v1/ciBuildRuns/{build_id}")["data"]
    attributes = build_run["attributes"]
    commit = (attributes.get("sourceCommit") or {}).get("commitSha")
    status = attributes.get("completionStatus") or attributes.get("executionProgress")
    print(f"Build {attributes.get('number')} ({build_run['id']}) of {commit}: {status}")

    artifacts = []
    for action in client.all(f"/v1/ciBuildRuns/{build_id}/actions"):
        print(f"  Action {describe(action)}")
        for artifact in client.all(f"/v1/ciBuildActions/{action['id']}/artifacts"):
            artifact_attributes = artifact["attributes"]
            print(f"    {artifact_attributes.get('fileType')}: {artifact_attributes.get('fileName')}"
                  f" ({artifact_attributes.get('fileSize')} bytes)")
            artifacts.append(artifact)

    if not is_finished(build_run):
        raise NotFinished(f"Build {attributes.get('number')} hasn't finished yet.")
    if directory is not None:
        path = download(select_result_bundle(artifacts), directory)
        print(f"Downloaded {path}.")


def main() -> int:
    parser = argparse.ArgumentParser(description="Print a build of Xcode Cloud and download its result bundle.")
    parser.add_argument("build_id", metavar="build-ID", help="the ID of the build")
    parser.add_argument("--download", metavar="DIRECTORY", help="save the combined result bundle in the directory")
    arguments = parser.parse_args()

    try:
        client = client_from_environment()
    except KeyError as error:
        print(f"Set {error.args[0]}.", file=sys.stderr)
        return 1
    except (subprocess.CalledProcessError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1

    try:
        fetch(client, arguments.build_id, arguments.download)
    except NotFinished as error:
        print(error, file=sys.stderr)
        return 2
    except (APIError, OSError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
