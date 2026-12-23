#!/usr/bin/env python3
"""Starts a build of an Xcode Cloud workflow for a branch, with the App Store Connect API.

    Development/BenchmarkApp/scripts/start-xcode-cloud-build.py <branch> [--dry-run]
    Development/BenchmarkApp/scripts/start-xcode-cloud-build.py --show-build-run <build ID>

The API key comes from the environment: ASC_ISSUER_ID, ASC_KEY_ID and ASC_PRIVATE_KEY, the contents of the .p8
file. XCODE_CLOUD_WORKFLOW_ID is the ID of the workflow. The workflow is given by its ID, because the list of
products of the API doesn't have a product that is only for Xcode Cloud, such as SwiftMsgpackBenchmarks.

The build is for a branch, so the workflow needs a start condition that lets a build of the branch be started by
hand. A check of the build shows on a pull request of the branch.

Xcode Cloud may not know a branch that was pushed just now, so the script looks for the branch for up to WAIT seconds.
It asks for the build once only, so that a failure never starts two.

With --dry-run, the script prints the workflow, its start conditions and the branch, without starting a build.
With --show-build-run and the ID of a build, which the link of a check of Xcode Cloud has, the script prints the
workflow and the product of the build.

The script uses only the standard library and openssl, so that a runner needs nothing installed. It is copied from
SVGUIView's scripts/start-xcode-cloud-build.py (752e4e0); its client of the API is now app_store_connect.py, which
the other scripts for Xcode Cloud share.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time

from app_store_connect import APIError, Client, client_from_environment, find

WAIT = 120
INTERVAL = 15


def find_branch(client: Client, repository_id: str, branch: str) -> dict:
    """The reference of a branch, once Xcode Cloud knows it. Raises APIError if it doesn't in WAIT seconds."""
    deadline = time.monotonic() + WAIT
    while True:
        try:
            return find(
                client.all(f"/v1/scmRepositories/{repository_id}/gitReferences"),
                f"branches named {branch}",
                lambda r: r["attributes"]["canonicalName"] == f"refs/heads/{branch}",
                name=lambda r: r["attributes"]["name"])
        except APIError:
            if time.monotonic() + INTERVAL > deadline:
                raise
        time.sleep(INTERVAL)


def main() -> int:
    parser = argparse.ArgumentParser(description="Start a build of an Xcode Cloud workflow for a branch.")
    parser.add_argument("branch", nargs="?", help="the branch to build")
    parser.add_argument("--dry-run", action="store_true", help="find the workflow and the branch only")
    parser.add_argument("--show-build-run", metavar="ID", help="print the workflow and the product of a build")
    arguments = parser.parse_args()
    if arguments.branch is None and arguments.show_build_run is None:
        parser.error("give a branch")

    try:
        client = client_from_environment()
        workflow_id = None if arguments.show_build_run else os.environ["XCODE_CLOUD_WORKFLOW_ID"]
    except KeyError as error:
        print(f"Set {error.args[0]}.", file=sys.stderr)
        return 1
    except (subprocess.CalledProcessError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1

    try:
        if arguments.show_build_run:
            build_run = client.request("GET", f"/v1/ciBuildRuns/{arguments.show_build_run}?include=workflow,product")
            for resource in build_run.get("included", []):
                print(f"{resource['type']}: {resource['attributes'].get('name')} ({resource['id']})")
            return 0

        workflow = client.request("GET", f"/v1/ciWorkflows/{workflow_id}?include=product")
        product_name = workflow["included"][0]["attributes"]["name"]
        workflow = workflow["data"]
        print(f"Workflow: {product_name} / {workflow['attributes']['name']}")
        if arguments.dry_run:
            for name in ("isEnabled", "manualBranchStartCondition", "branchStartCondition",
                         "manualPullRequestStartCondition", "pullRequestStartCondition"):
                print(f"  {name}: {json.dumps(workflow['attributes'].get(name))}")

        repository = client.request("GET", f"/v1/ciWorkflows/{workflow['id']}/repository")["data"]
        reference = find_branch(client, repository["id"], arguments.branch)
        print(f"Branch: {reference['attributes']['name']}")
        if arguments.dry_run:
            return 0

        build_run = client.request("POST", "/v1/ciBuildRuns", {
            "data": {
                "type": "ciBuildRuns",
                "relationships": {
                    "workflow": {"data": {"type": "ciWorkflows", "id": workflow["id"]}},
                    "sourceBranchOrTag": {"data": {"type": "scmGitReferences", "id": reference["id"]}},
                },
            },
        })["data"]
    except (APIError, subprocess.CalledProcessError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1

    print(f"Started build {build_run['attributes']['number']} ({build_run['id']}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
