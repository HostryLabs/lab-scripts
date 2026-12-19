# Hostry Labs: lab scripts

Scripts and test-stand setups behind the guides in [Hostry Labs](https://hostry.com/blog/), the engineering blog of [Hostry](https://hostry.com/).

Every Hostry Labs guide starts with a lab run: the scenario is reproduced on clean systems before the article is written, the article's commands are later followed literally by a fresh run, and command output in the article comes only from those runs. This repository publishes the scripts from those runs so you can check the claims or repeat them.

## Layout

One folder per article, named after the article's URL slug:

```
<article-slug>/
  README.md        link to the article, tested versions, what each script does
  *.sh             scripts the article publishes (use these on your servers after reading them)
  tests/           scripts that exercise the published scripts, including failure cases
  lab/             how the test stand was built and the matrices the article's findings come from
```

## Before you run anything

- Read a script before running it. Scripts in `lab/` build or change test systems and are meant for disposable containers or VMs, not for production servers.
- The versions in each folder's README are the ones we tested. Other versions may behave differently; that is usually the point of the article.
- Lab stands are containers booted with systemd (podman) unless the README says otherwise. Test users, keys and passwords in `lab/` exist only inside those containers.

## Feedback

If a script stopped working on a newer release, or the article and the script disagree, please open an issue with the distribution, the package versions and the output.

## License

Scripts: [MIT](LICENSE), Copyright (c) 2026 Hostry Compute, LLC. Article texts stay on [hostry.com/blog](https://hostry.com/blog/) and are not part of this repository.
