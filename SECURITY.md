# Security policy

## Reporting a vulnerability

Report a vulnerability privately, never in a public issue, a pull request or a discussion: until a fix ships, every tree read by the package is exposed by what the report says.

Open the **Security** tab of this repository and choose **Report a vulnerability**. The report reaches the maintainers only, and the conversation, the fix and the advisory stay private until the advisory is published. If the button is missing, write to the maintainer who publishes the releases, `daf-ep` on GitHub, and ask for a private channel before sending any detail.

A useful report says:

- the version of `fiber_opaldb_dart`, or the commit;
- what an attacker writes into a tree, a journal, a tree file or a commit of git, and what they obtain;
- the smallest tree or call that shows it, ideally a failing test;
- whether the flaw needs a setting a project would not normally use.

## What happens next

| Step | Within |
| --- | --- |
| a first answer that the report was read | 3 working days |
| an assessment: accepted or declined, with the reason, and a severity | 10 working days |
| a fix on `main` for a high or critical severity | 30 days |

## Supported versions

Only the latest version on pub.dev and `main` receive security fixes.
