# dep

<!-- rel 0.7.1 -->
## 0.7.1

### Fixes

- Stop logging an error, and stop slowing down an app's polls, when the background service finds you deploying that app by hand. ([#16](https://github.com/t128n/dep/pull/16))
- Wait as long as GitHub asks when it limits requests. dep remembers the wait and doesn't ask about that app again until it is over. ([#17](https://github.com/t128n/dep/pull/17))
- Keep the list of rejected versions short. `dep status` now shows each rejected version once, and forgets it when a newer version is live. ([#15](https://github.com/t128n/dep/pull/15))
- Find releases beyond the newest 100. Before, an app in a repository with many releases, or one that shares its repository with other packages, could miss its own. ([#18](https://github.com/t128n/dep/pull/18))
- Stop starting PowerShell at every poll. The polling service now opens a secret, such as an app's GitHub token, once, and again only after `dep secret set` changes it. ([#23](https://github.com/t128n/dep/pull/23))
- Deploy an app that needs no tools even when something in the `tools` folder can't be read. Before, one damaged tool stopped every app. ([#14](https://github.com/t128n/dep/pull/14))
- Name the right command, `dep volume import`, when a volume's folder already exists. ([#11](https://github.com/t128n/dep/pull/11))

[Compare with 0.7.0](https://github.com/t128n/dep/compare/v0.7.0...v0.7.1)

## 0.7.0

### Features

- Keep apps on a Windows server at their newest GitHub release, and bring the old version back when a new one fails. This is the first release. ([#6](https://github.com/t128n/dep/pull/6))

