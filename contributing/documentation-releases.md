---
myst:
  html_meta:
    description: Release policy and runbook for publishing Charmed HPC documentation on Read the Docs, including release-branch metadata, version slugs, redirects, and GA promotion.
---

(contributing-documentation-releases)=
# Publish documentation releases

Use this runbook for release candidates, general availability (GA), and minor documentation updates on long-lived `v<N>` branches.

:::{important}
The Read the Docs settings below are the project release policy to confirm with the documentation maintainers. They do not describe verified current dashboard settings; the repository checkout cannot verify that state.
:::

## Update release-branch metadata

On each release branch, set `html_title` to display the release number:

```python
html_title = f"{project} v1.2 documentation"
```

Set `html_context['repo_default_branch']` to the long-lived major branch in the existing dictionary:

```python
"repo_default_branch": "v1",
```

Replace `v1.2` with the release being published and `v1` with its major branch. The title controls the sidebar heading and browser title. The branch setting controls the source links displayed on each page.

Do not repurpose `version` for the human-readable release number, and do not independently rewrite `html_baseurl` or `ogp_site_url`. The `version` value comes from `READTHEDOCS_VERSION`, and both URL settings derive from it. Overriding these assignments on a release branch can produce incorrect canonical URLs, sitemap entries, and social preview URLs. Leave `version`, `html_baseurl`, and `ogp_site_url` unchanged.

## Keep default URLs on latest

After maintainer confirmation, apply this release policy in Read the Docs:

* Keep **Default version** set to `latest`, not to a `v<N>` version.
* Keep the `main` and `stable` versions inactive.
* Advance **Default Branch** manually at GA, from the previous major branch to the new `v<N>` branch.

The `latest` version is separate from the `v<N>` version and has its own build directory. It tracks the Git branch selected by **Default Branch**, independently of the minor-version slug. When **Default version** is `latest`, both `https://ubuntu.com/hpc/docs/` and `/latest/` use that build rather than the build for a `v<N>.<Y>` slug.

## Publish a minor documentation update

A Read the Docs version has one slug for both its URL path and its flyout label. Changing the slug of an active version immediately removes the built HTML for the old slug. The old versioned path can return 404 responses until the new build finishes and redirects are in place.

Keeping **Default version** set to `latest` keeps the bare documentation URL and `/latest/` outside this versioned-slug rebuild window. The **Default Branch** still names the unchanged major Git branch, such as `v1`, while the slug changes from `v1.1` to `v1.2`. This does not prevent 404 responses on the old versioned path.

For a minor update on the same major branch:

1. Update `html_title` and `repo_default_branch` on the release branch as described above.
2. Change the active Read the Docs version slug from the previous minor version to the new minor version, such as `v1.1` to `v1.2`.
3. Build the new slug and wait for the build to complete.
4. Update every earlier `v<N>.*` redirect to point directly to the newest minor slug. For example:

   | Old path | Destination |
   |----------|-------------|
   | `/v1.0/*` | `/v1.2/*` |
   | `/v1.1/*` | `/v1.2/*` |

   Do not chain `/v1.0/*` through `/v1.1/*`; point both old paths directly to `/v1.2/*`.

5. Verify the new versioned URL, every old-version redirect, `/latest/`, and the bare documentation URL. Check that canonical URLs and sitemap entries use the intended slug.

## Promote a release candidate at GA

Cutting a new major branch for a release candidate must not change the default documentation. Leave **Default Branch** on the current GA major branch until the new release reaches GA.

Keep `stable` inactive even when the repository does not use release tags. Read the Docs applies PEP 440 parsing to branch names, so a branch such as `v2` can be treated as stable version `2`. If `stable` is active, cutting `v2` for a release candidate can promote the release candidate before GA. Removing Git tags does not prevent this branch-based promotion.

At GA, manually advance **Default Branch** to the new major branch and rebuild `latest`. Keep **Default version** set to `latest`, and keep `main` and `stable` inactive. Verify that `/latest/` and the bare documentation URL serve the new GA documentation.
