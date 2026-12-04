# cstack

Every change to the plugin (skills, agents, hooks, bin) bumps `version` in
`.claude-plugin/plugin.json` in the same pull request: patch for a fix or wording change, minor
for a new or changed rule or tool. Installs only update when the version changes.
