extends RefCounted
# The commit a beta build was made from, written in by the build itself
# (.github/workflows/beta.yml) just before it exports; empty in the source.
# The update check (updates.gd) compares it with the beta release's: a build
# whose commit is not the release's is out of date.
const COMMIT := ""
